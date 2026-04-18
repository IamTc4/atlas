import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

// ─────────────────────────────────────────────────────────────
//  MODELS
// ─────────────────────────────────────────────────────────────

class CropListing {
  final String id;
  final String cropName;
  final String description;
  final double basePrice;
  final String unit;
  final double quantity;
  final String imagePath;
  final DateTime listedAt;
  final DateTime biddingEndsAt;
  List<Bid> bids;
  String status; // 'active' | 'sold' | 'ended'

  CropListing({
    required this.id,
    required this.cropName,
    required this.description,
    required this.basePrice,
    required this.unit,
    required this.quantity,
    required this.imagePath,
    required this.listedAt,
    required this.biddingEndsAt,
    this.bids = const [],
    this.status = 'active',
  });

  double get highestBid =>
      bids.isEmpty ? basePrice : bids.map((b) => b.amount).reduce((a, b) => a > b ? a : b);

  Bid? get winningBid =>
      bids.isEmpty ? null : bids.reduce((a, b) => a.amount > b.amount ? a : b);
}

class Bid {
  final String id;
  final String buyerName;
  final double amount;
  final DateTime placedAt;

  Bid({
    required this.id,
    required this.buyerName,
    required this.amount,
    required this.placedAt,
  });
}

class WalletTransaction {
  final String id;
  final String description;
  final double tokenAmount;
  final bool isCredit;
  final DateTime date;

  WalletTransaction({
    required this.id,
    required this.description,
    required this.tokenAmount,
    required this.isCredit,
    required this.date,
  });
}

// ─────────────────────────────────────────────────────────────
//  MOCK DATA / STATE
// ─────────────────────────────────────────────────────────────

class AppState {
  static double farmerWalletTokens = 150.0;
  static List<WalletTransaction> transactions = [
    WalletTransaction(
      id: 't1',
      description: 'Tomatoes sold to Rahul Buyer',
      tokenAmount: 80.0,
      isCredit: true,
      date: DateTime.now().subtract(const Duration(days: 2)),
    ),
    WalletTransaction(
      id: 't2',
      description: 'Platform fee',
      tokenAmount: 5.0,
      isCredit: false,
      date: DateTime.now().subtract(const Duration(days: 2)),
    ),
  ];

  static List<CropListing> listings = [
    CropListing(
      id: 'l1',
      cropName: 'Tomatoes',
      description: 'Fresh red tomatoes, pesticide-free, grade A quality',
      basePrice: 20.0,
      unit: 'kg',
      quantity: 50,
      imagePath: '',
      listedAt: DateTime.now().subtract(const Duration(hours: 2)),
      biddingEndsAt: DateTime.now().add(const Duration(hours: 22)),
      bids: [
        Bid(id: 'b1', buyerName: 'Rahul Traders', amount: 25.0, placedAt: DateTime.now().subtract(const Duration(minutes: 30))),
        Bid(id: 'b2', buyerName: 'Fresh Mart', amount: 28.0, placedAt: DateTime.now().subtract(const Duration(minutes: 10))),
      ],
      status: 'active',
    ),
    CropListing(
      id: 'l2',
      cropName: 'Onions',
      description: 'Medium-sized onions, dry and ready to ship',
      basePrice: 15.0,
      unit: 'kg',
      quantity: 100,
      imagePath: '',
      listedAt: DateTime.now().subtract(const Duration(hours: 5)),
      biddingEndsAt: DateTime.now().add(const Duration(hours: 43)),
      bids: [
        Bid(id: 'b3', buyerName: 'City Veggies', amount: 18.0, placedAt: DateTime.now().subtract(const Duration(hours: 1))),
      ],
      status: 'active',
    ),
  ];
}

// ─────────────────────────────────────────────────────────────
//  ENTRY PAGE — FARMER VIEW
// ─────────────────────────────────────────────────────────────

class CropSellingPage extends StatefulWidget {
  const CropSellingPage({super.key});

  @override
  State<CropSellingPage> createState() => _CropSellingPageState();
}

class _CropSellingPageState extends State<CropSellingPage> with TickerProviderStateMixin {
  int _selectedIndex = 0; // 0=Listings, 1=Sell, 2=Wallet
  late TabController _tabController;

  static const Color primary = Color(0xFFE67E22);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() => _selectedIndex = _tabController.index);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _triggerHaptic() => HapticFeedback.lightImpact();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      _triggerHaptic();
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: Colors.black,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
                    ),
                  ),
                  Text(
                    'Crop Market',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  // Wallet Token Badge
                  GestureDetector(
                    onTap: () {
                      _triggerHaptic();
                      _tabController.animateTo(2);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: primary.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.token, color: primary, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            '${AppState.farmerWalletTokens.toStringAsFixed(0)} T',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Tab Bar ──────────────────────────────────────
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: UnderlineTabIndicator(
                  borderRadius:BorderRadius.circular(15),
                  borderSide: BorderSide(color: Colors.deepOrangeAccent,width:2.5),
                ),
                // BoxDecoration(
                //   color: primary,
                //   borderRadius: BorderRadius.circular(12),
                // ),
                labelColor: Colors.green,
                unselectedLabelColor: Colors.black54,
                labelStyle: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'My Listings'),
                  Tab(text: 'Sell Crop'),
                  Tab(text: 'Wallet'),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── Tab Views ──────────────────────────────────────
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _ListingsTab(onRefresh: () => setState(() {})),
                  _SellCropTab(onListed: () {
                    setState(() {});
                    _tabController.animateTo(0);
                  }),
                  _WalletTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      // ── Bottom Nav ──────────────────────────────────────
      bottomNavigationBar: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
          border: Border.all(color: Colors.black.withOpacity(0.1)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(Icons.explore, 'Explore', 0),
            _buildNavItem(Icons.chat_bubble_outline, 'Chat', 1),
            _buildNavItem(Icons.storefront_outlined, 'Market', 2, isActive: true),
            _buildNavItem(Icons.person_outline, 'Profile', 3),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index, {bool isActive = false}) {
    return GestureDetector(
      onTap: _triggerHaptic,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isActive ? primary : Colors.black54, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isActive ? primary : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  TAB 1 — MY LISTINGS
// ─────────────────────────────────────────────────────────────

class _ListingsTab extends StatelessWidget {
  final VoidCallback onRefresh;
  const _ListingsTab({required this.onRefresh});

  static const Color primary = Color(0xFFE67E22);

  @override
  Widget build(BuildContext context) {
    final listings = AppState.listings;

    if (listings.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.storefront, color: primary, size: 40),
            ),
            const SizedBox(height: 16),
            Text('No listings yet', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Go to Sell Crop to list your produce',
                style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: listings.length,
      itemBuilder: (context, i) {
        final listing = listings[i];
        return _ListingCard(listing: listing, onRefresh: onRefresh);
      },
    );
  }
}

class _ListingCard extends StatelessWidget {
  final CropListing listing;
  final VoidCallback onRefresh;
  const _ListingCard({required this.listing, required this.onRefresh});

  static const Color primary = Color(0xFFE67E22);

  String _timeLeft() {
    final diff = listing.biddingEndsAt.difference(DateTime.now());
    if (diff.isNegative) return 'Ended';
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes.remainder(60)}m left';
    return '${diff.inMinutes}m left';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _BidsDetailPage(listing: listing, onRefresh: onRefresh)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.agriculture, color: primary, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(listing.cropName,
                          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(
                        '${listing.quantity} ${listing.unit} • Base: ₹${listing.basePrice.toStringAsFixed(0)}/${listing.unit}',
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: listing.status == 'active' ? Colors.green.withOpacity(0.1) : Colors.grey[100],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    listing.status == 'active' ? 'Live' : listing.status,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: listing.status == 'active' ? Colors.green[700] : Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Stats Row
            Row(
              children: [
                _statChip(Icons.gavel, '${listing.bids.length} Bids', primary),
                const SizedBox(width: 10),
                _statChip(Icons.trending_up,
                    '₹${listing.highestBid.toStringAsFixed(0)} Highest', Colors.green),
                const SizedBox(width: 10),
                _statChip(Icons.timer_outlined, _timeLeft(), Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  BIDS DETAIL PAGE
// ─────────────────────────────────────────────────────────────

class _BidsDetailPage extends StatefulWidget {
  final CropListing listing;
  final VoidCallback onRefresh;
  const _BidsDetailPage({required this.listing, required this.onRefresh});

  @override
  State<_BidsDetailPage> createState() => _BidsDetailPageState();
}

class _BidsDetailPageState extends State<_BidsDetailPage> {
  static const Color primary = Color(0xFFE67E22);

  void _acceptBid(Bid bid) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle, color: Colors.green, size: 36),
              ),
              const SizedBox(height: 16),
              Text('Accept Bid?', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                '${bid.buyerName} wins at ₹${bid.amount.toStringAsFixed(0)}/${widget.listing.unit}\n'
                '${widget.listing.quantity} ${widget.listing.unit} × ₹${bid.amount.toStringAsFixed(0)} = '
                '₹${(widget.listing.quantity * bid.amount).toStringAsFixed(0)}',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54, height: 1.5),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.token, color: primary, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      '+${(widget.listing.quantity * bid.amount).toStringAsFixed(0)} Tokens → Your Wallet',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text('Cancel',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: primary)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        // Credit tokens to farmer wallet
                        final tokens = widget.listing.quantity * bid.amount;
                        AppState.farmerWalletTokens += tokens;
                        AppState.transactions.insert(
                          0,
                          WalletTransaction(
                            id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
                            description: '${widget.listing.cropName} sold to ${bid.buyerName}',
                            tokenAmount: tokens,
                            isCredit: true,
                            date: DateTime.now(),
                          ),
                        );
                        widget.listing.status = 'sold';
                        Navigator.pop(ctx);
                        Navigator.pop(context);
                        widget.onRefresh();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '🎉 Sale complete! ${tokens.toStringAsFixed(0)} tokens added to wallet',
                              style: GoogleFonts.poppins(),
                            ),
                            backgroundColor: Colors.green,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text('Accept & Get Tokens',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final sortedBids = [...listing.bids]..sort((a, b) => b.amount.compareTo(a.amount));

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      listing.cropName,
                      style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: listing.status == 'active'
                          ? Colors.green.withOpacity(0.1)
                          : Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      listing.status == 'active' ? '🟢 Live' : listing.status,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: listing.status == 'active' ? Colors.green[700] : Colors.orange[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Crop Info Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: primary.withOpacity(0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: primary.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.agriculture, color: primary, size: 28),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(listing.description,
                                      style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54)),
                                  Text(
                                    '${listing.quantity} ${listing.unit} available',
                                    style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              _infoBox('Base Price', '₹${listing.basePrice.toStringAsFixed(0)}/${listing.unit}'),
                              const SizedBox(width: 12),
                              _infoBox('Highest Bid', '₹${listing.highestBid.toStringAsFixed(0)}/${listing.unit}',
                                  highlight: true),
                              const SizedBox(width: 12),
                              _infoBox('Total Bids', listing.bids.length.toString()),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text('All Bids',
                        style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),

                    if (sortedBids.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text('No bids yet. Buyers will bid soon!',
                              style: GoogleFonts.poppins(color: Colors.black45)),
                        ),
                      )
                    else
                      ...sortedBids.asMap().entries.map((entry) {
                        final index = entry.key;
                        final bid = entry.value;
                        final isTop = index == 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isTop ? primary.withOpacity(0.05) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isTop ? primary.withOpacity(0.3) : Colors.black.withOpacity(0.08),
                              width: isTop ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isTop ? primary : Colors.grey[200],
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: isTop
                                      ? const Icon(Icons.emoji_events, color: Colors.white, size: 20)
                                      : Text(
                                          '#${index + 1}',
                                          style: GoogleFonts.poppins(
                                              fontSize: 13, fontWeight: FontWeight.w700),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bid.buyerName,
                                      style: GoogleFonts.poppins(
                                          fontSize: 15, fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      'Total: ₹${(bid.amount * listing.quantity).toStringAsFixed(0)}',
                                      style: GoogleFonts.poppins(
                                          fontSize: 12, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${bid.amount.toStringAsFixed(0)}/${listing.unit}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: isTop ? primary : Colors.black,
                                    ),
                                  ),
                                  if (listing.status == 'active' && isTop)
                                    GestureDetector(
                                      onTap: () => _acceptBid(bid),
                                      child: Container(
                                        margin: const EdgeInsets.only(top: 6),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: primary,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'Accept',
                                          style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoBox(String label, String value, {bool highlight = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: highlight ? primary.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlight ? primary.withOpacity(0.3) : Colors.black.withOpacity(0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GoogleFonts.poppins(fontSize: 10, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: highlight ? primary : Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  TAB 2 — SELL CROP
// ─────────────────────────────────────────────────────────────

class _SellCropTab extends StatefulWidget {
  final VoidCallback onListed;
  const _SellCropTab({required this.onListed});

  @override
  State<_SellCropTab> createState() => _SellCropTabState();
}

class _SellCropTabState extends State<_SellCropTab> {
  static const Color primary = Color(0xFFE67E22);
  static const String baseUrl = 'https://maha-krushi-backend.onrender.com';

  File? _selectedImage;
  bool _isAnalyzing = false;
  Map<String, dynamic>? _aiResult;

  final _cropNameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  String _unit = 'kg';
  int _biddingHours = 24;

  bool _isListing = false;

  Future<void> _pickImage(ImageSource source) async {
    HapticFeedback.lightImpact();
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, maxWidth: 1920, imageQuality: 85);
    if (file == null) return;

    setState(() {
      _selectedImage = File(file.path);
      _isAnalyzing = true;
      _aiResult = null;
    });

    await _analyzeWithAI();
  }

  Future<void> _analyzeWithAI() async {
    if (_selectedImage == null) return;
    try {
      final bytes = await _selectedImage!.readAsBytes();
      final base64Image = base64Encode(bytes);

      final response = await http.post(
        Uri.parse('$baseUrl/api/crop-analysis'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'image': 'data:image/jpeg;base64,$base64Image',
          'language': 'en',
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _aiResult = data;
          // Pre-fill fields from AI response
          if (data['crop_name'] != null) _cropNameCtrl.text = data['crop_name'];
          if (data['description'] != null) _descCtrl.text = data['description'];
          if (data['suggested_price'] != null) {
            _priceCtrl.text = data['suggested_price'].toString();
          }
          _isAnalyzing = false;
        });
      } else {
        setState(() => _isAnalyzing = false);
        _showError('AI analysis failed. Please fill details manually.');
      }
    } catch (e) {
      setState(() => _isAnalyzing = false);
      // Don't block listing — just let user fill manually
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins()),
      backgroundColor: Colors.red,
      behavior: SnackBarBehavior.floating,
    ));
  }

  void _listCrop() {
    if (_cropNameCtrl.text.isEmpty || _priceCtrl.text.isEmpty || _qtyCtrl.text.isEmpty) {
      _showError('Please fill all required fields');
      return;
    }

    setState(() => _isListing = true);

    // Simulate network delay
    Future.delayed(const Duration(milliseconds: 800), () {
      final newListing = CropListing(
        id: 'l_${DateTime.now().millisecondsSinceEpoch}',
        cropName: _cropNameCtrl.text,
        description: _descCtrl.text,
        basePrice: double.tryParse(_priceCtrl.text) ?? 0,
        unit: _unit,
        quantity: double.tryParse(_qtyCtrl.text) ?? 0,
        imagePath: _selectedImage?.path ?? '',
        listedAt: DateTime.now(),
        biddingEndsAt: DateTime.now().add(Duration(hours: _biddingHours)),
        bids: [],
        status: 'active',
      );

      AppState.listings.insert(0, newListing);

      setState(() {
        _isListing = false;
        _selectedImage = null;
        _aiResult = null;
        _cropNameCtrl.clear();
        _descCtrl.clear();
        _priceCtrl.clear();
        _qtyCtrl.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('✅ Crop listed! Buyers can now bid.', style: GoogleFonts.poppins()),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ));

      widget.onListed();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image Upload ──────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.black.withOpacity(0.1), width: 2),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              children: [
                if (_selectedImage != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(_selectedImage!, height: 180, width: double.infinity, fit: BoxFit.cover),
                  )
                else
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.add_a_photo, color: primary, size: 36),
                  ),

                const SizedBox(height: 14),

                Text(
                  _isAnalyzing
                      ? 'AI is identifying your crop...'
                      : _selectedImage != null
                          ? 'Photo uploaded ✓'
                          : 'Upload Crop Photo',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _selectedImage != null ? Colors.green : Colors.black,
                  ),
                ),

                if (!_isAnalyzing) ...[
                  const SizedBox(height: 6),
                  Text(
                    'AI will auto-detect crop name & suggest price',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.black45),
                  ),
                ],

                const SizedBox(height: 18),

                if (_isAnalyzing)
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt),
                          label: Text('Camera', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library),
                          label: Text('Gallery', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primary,
                            side: const BorderSide(color: primary),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // AI Result Banner
          if (_aiResult != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.green.withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.green, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI detected: ${_aiResult!['crop_name'] ?? 'crop'}. Fields pre-filled — please verify.',
                      style: GoogleFonts.poppins(fontSize: 12, color: Colors.green[800]),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // ── Form Fields ──────────────────────────────────
          Text('Crop Details', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),

          _buildField('Crop Name *', _cropNameCtrl, 'e.g. Tomatoes, Onions, Wheat', Icons.eco),
          const SizedBox(height: 14),
          _buildField('Description', _descCtrl, 'Quality, grade, storage info...', Icons.description, maxLines: 3),
          const SizedBox(height: 14),

          // Price + Unit row
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _buildField('Base Price (₹) *', _priceCtrl, '0.00', Icons.currency_rupee,
                    inputType: TextInputType.number),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Unit', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black54)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.black.withOpacity(0.12)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _unit,
                          isExpanded: true,
                          style: GoogleFonts.poppins(fontSize: 14, color: Colors.black),
                          items: ['kg', 'quintal', 'ton', 'dozen', 'piece']
                              .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                              .toList(),
                          onChanged: (v) => setState(() => _unit = v ?? 'kg'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildField('Quantity *', _qtyCtrl, 'e.g. 50', Icons.scale, inputType: TextInputType.number),

          const SizedBox(height: 20),

          // Bidding Duration
          Text('Bidding Duration', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            children: [12, 24, 48, 72].map((h) {
              final isSelected = _biddingHours == h;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _biddingHours = h),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? primary : Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        '${h}h',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : Colors.black54,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 28),

          // Submit Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isListing ? null : _listCrop,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                disabledBackgroundColor: primary.withOpacity(0.5),
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: _isListing
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.gavel, color: Colors.white),
                        const SizedBox(width: 10),
                        Text(
                          'List for Bidding',
                          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    TextInputType inputType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black54)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: inputType,
          maxLines: maxLines,
          style: GoogleFonts.poppins(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.poppins(color: Colors.black26, fontSize: 14),
            prefixIcon: Icon(icon, color: primary, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.black.withOpacity(0.12)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.black.withOpacity(0.12)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  TAB 3 — WALLET
// ─────────────────────────────────────────────────────────────

class _WalletTab extends StatelessWidget {
  static const Color primary = Color(0xFFE67E22);

  const _WalletTab();

  @override
  Widget build(BuildContext context) {
    final txns = AppState.transactions;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Wallet Card ──────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE67E22), Color(0xFFD35400)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: primary.withOpacity(0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance_wallet, color: Colors.white70, size: 22),
                    const SizedBox(width: 8),
                    Text('Farmer Wallet',
                        style: GoogleFonts.poppins(fontSize: 14, color: Colors.white70, fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Icon(Icons.token, color: Colors.white, size: 36),
                    const SizedBox(width: 10),
                    Text(
                      AppState.farmerWalletTokens.toStringAsFixed(0),
                      style: GoogleFonts.poppins(
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('Tokens',
                          style: GoogleFonts.poppins(fontSize: 18, color: Colors.white70, fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '1 Token = ₹1 (redeemable when app goes live)',
                  style: GoogleFonts.poppins(fontSize: 11, color: Colors.white54),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.white, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Tokens are credited instantly when a buyer pays. Withdraw to bank once the app launches.',
                          style: GoogleFonts.poppins(fontSize: 11, color: Colors.white, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── Stats Row ──────────────────────────────────
          Row(
            children: [
              _walletStat(
                label: 'Total Earned',
                value: '${txns.where((t) => t.isCredit).fold<double>(0, (s, t) => s + t.tokenAmount).toStringAsFixed(0)} T',
                icon: Icons.trending_up,
                color: Colors.green,
              ),
              const SizedBox(width: 12),
              _walletStat(
                label: 'Transactions',
                value: txns.length.toString(),
                icon: Icons.receipt_long,
                color: primary,
              ),
              const SizedBox(width: 12),
              _walletStat(
                label: 'Crops Sold',
                value: AppState.listings.where((l) => l.status == 'sold').length.toString(),
                icon: Icons.check_circle_outline,
                color: Colors.blue,
              ),
            ],
          ),

          const SizedBox(height: 24),

          Text('Transaction History',
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),

          if (txns.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Text('No transactions yet',
                    style: GoogleFonts.poppins(color: Colors.black38, fontSize: 14)),
              ),
            )
          else
            ...txns.map((txn) => _TxnTile(txn: txn)),

          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _walletStat({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value,
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
            Text(label,
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.black45, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  final WalletTransaction txn;
  const _TxnTile({required this.txn});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: txn.isCredit ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              txn.isCredit ? Icons.arrow_downward : Icons.arrow_upward,
              color: txn.isCredit ? Colors.green : Colors.red,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(txn.description,
                    style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  '${txn.date.day}/${txn.date.month}/${txn.date.year}',
                  style: GoogleFonts.poppins(fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
          ),
          Text(
            '${txn.isCredit ? '+' : '-'}${txn.tokenAmount.toStringAsFixed(0)} T',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: txn.isCredit ? Colors.green : Colors.red,
            ),
          ),
        ],
      ),
    );
  }
}
