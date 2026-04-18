import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'crop_selling.dart';

// ─────────────────────────────────────────────────────────────
//  BUYER MODELS
// ─────────────────────────────────────────────────────────────

class BuyerProfile {
  final String id;
  final String businessName;
  final String gstNumber;
  final String ownerName;
  final String phone;
  bool isGstVerified;

  BuyerProfile({
    required this.id,
    required this.businessName,
    required this.gstNumber,
    required this.ownerName,
    required this.phone,
    this.isGstVerified = false,
  });
}

// ─────────────────────────────────────────────────────────────
//  BUYER STATE (shared with AppState from main file)
// ─────────────────────────────────────────────────────────────

class BuyerAppState {
  static BuyerProfile? currentBuyer;
  static List<Bid> myBids = [];

  static bool get isVerified => currentBuyer?.isGstVerified ?? false;
}

// ─────────────────────────────────────────────────────────────
//  GST VERIFICATION SERVICE
// ─────────────────────────────────────────────────────────────

class GSTVerificationService {
  // GST format: 2-digit state code + 10-char PAN + 1-digit entity + 1 'Z' + 1 checksum
  static final RegExp _gstRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$',
  );

  static bool isValidFormat(String gst) {
    return _gstRegex.hasMatch(gst.toUpperCase());
  }

  // Simulated API verification — replace with real GST API
  // e.g., https://apisetu.gov.in/api-detail/gst
  static Future<Map<String, dynamic>> verifyGST(String gstNumber) async {
    // Simulate network delay
    await Future.delayed(const Duration(seconds: 2));

    // In production, call GST verification API:
    // final response = await http.get(
    //   Uri.parse('https://your-gst-api.com/verify/$gstNumber'),
    //   headers: {'Authorization': 'Bearer YOUR_API_KEY'},
    // );

    // For now — mock successful verification for valid format
    if (isValidFormat(gstNumber)) {
      return {
        'success': true,
        'businessName': 'Verified Business Pvt Ltd',
        'state': _getStateName(gstNumber.substring(0, 2)),
        'status': 'Active',
        'type': 'Regular',
      };
    }

    return {'success': false, 'error': 'GST number not found in registry'};
  }

  static String _getStateName(String code) {
    const states = {
      '27': 'Maharashtra', '07': 'Delhi', '33': 'Tamil Nadu',
      '29': 'Karnataka', '09': 'Uttar Pradesh', '24': 'Gujarat',
      '06': 'Haryana', '19': 'West Bengal', '36': 'Telangana',
      '32': 'Kerala',
    };
    return states[code] ?? 'India';
  }
}

// ─────────────────────────────────────────────────────────────
//  BUYER ENTRY POINT — GST Registration / Login
// ─────────────────────────────────────────────────────────────

class BuyerEntryPage extends StatefulWidget {
  const BuyerEntryPage({super.key});

  @override
  State<BuyerEntryPage> createState() => _BuyerEntryPageState();
}

class _BuyerEntryPageState extends State<BuyerEntryPage>
    with TickerProviderStateMixin {
  static const Color primary = Color(0xFF2563EB); // Blue theme for buyers
  static const Color accent = Color(0xFF059669);  // Green for verified

  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  final _businessNameCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _isVerifyingGST = false;
  bool _gstVerified = false;
  bool _isRegistering = false;
  Map<String, dynamic>? _gstData;
  String? _gstError;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyGST() async {
    final gst = _gstCtrl.text.trim().toUpperCase();
    if (gst.isEmpty) return;

    if (!GSTVerificationService.isValidFormat(gst)) {
      setState(() {
        _gstError = 'Invalid GST format. Example: 27AAPFU0939F1ZV';
        _gstVerified = false;
        _gstData = null;
      });
      return;
    }

    setState(() {
      _isVerifyingGST = true;
      _gstError = null;
      _gstVerified = false;
      _gstData = null;
    });

    HapticFeedback.lightImpact();

    final result = await GSTVerificationService.verifyGST(gst);

    setState(() {
      _isVerifyingGST = false;
      if (result['success'] == true) {
        _gstVerified = true;
        _gstData = result;
        // Pre-fill business name from GST data
        if (_businessNameCtrl.text.isEmpty) {
          _businessNameCtrl.text = result['businessName'] ?? '';
        }
        HapticFeedback.mediumImpact();
      } else {
        _gstError = result['error'] ?? 'Verification failed';
        HapticFeedback.heavyImpact();
      }
    });
  }

  void _register() async {
    if (!_gstVerified) {
      _showError('Please verify your GST number first');
      return;
    }
    if (_businessNameCtrl.text.isEmpty || _ownerCtrl.text.isEmpty || _phoneCtrl.text.isEmpty) {
      _showError('Please fill all required fields');
      return;
    }
    if (_phoneCtrl.text.length != 10) {
      _showError('Enter a valid 10-digit phone number');
      return;
    }

    setState(() => _isRegistering = true);

    await Future.delayed(const Duration(milliseconds: 700));

    BuyerAppState.currentBuyer = BuyerProfile(
      id: 'buyer_${DateTime.now().millisecondsSinceEpoch}',
      businessName: _businessNameCtrl.text,
      gstNumber: _gstCtrl.text.toUpperCase(),
      ownerName: _ownerCtrl.text,
      phone: _phoneCtrl.text,
      isGstVerified: true,
    );

    setState(() => _isRegistering = false);

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const BuyerMarketPage()),
      );
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.poppins()),
      backgroundColor: Colors.red,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4FF),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──────────────────────────────────
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8)
                          ],
                        ),
                        child: const Icon(Icons.arrow_back, size: 20),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // ── Hero Section ──────────────────────────────
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.storefront_rounded, color: primary, size: 38),
                ),

                const SizedBox(height: 16),

                Text(
                  'Buyer Registration',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'GST verification required to place bids on crops',
                  style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54),
                ),

                const SizedBox(height: 28),

                // ── GST Verification Section ──────────────────
                _SectionHeader(
                  icon: Icons.verified_user_rounded,
                  label: 'GST Verification',
                  color: primary,
                  badge: _gstVerified ? '✓ Verified' : 'Required',
                  badgeColor: _gstVerified ? accent : Colors.orange,
                ),

                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _gstVerified
                          ? accent.withOpacity(0.4)
                          : _gstError != null
                              ? Colors.red.withOpacity(0.3)
                              : Colors.black.withOpacity(0.08),
                      width: _gstVerified ? 1.5 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // GST Input Row
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _gstCtrl,
                              textCapitalization: TextCapitalization.characters,
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                              ),
                              maxLength: 15,
                              enabled: !_gstVerified,
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: '27AAPFU0939F1ZV',
                                hintStyle: GoogleFonts.poppins(
                                  color: Colors.black26,
                                  fontSize: 14,
                                  letterSpacing: 0.5,
                                ),
                                prefixIcon: Icon(
                                  Icons.badge_rounded,
                                  color: _gstVerified ? accent : primary,
                                  size: 20,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.black.withOpacity(0.1)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.black.withOpacity(0.1)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: primary, width: 1.5),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: accent.withOpacity(0.3)),
                                ),
                                filled: true,
                                fillColor: _gstVerified
                                    ? accent.withOpacity(0.04)
                                    : Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (!_gstVerified)
                            SizedBox(
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _isVerifyingGST ? null : _verifyGST,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  disabledBackgroundColor: primary.withOpacity(0.4),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  elevation: 0,
                                ),
                                child: _isVerifyingGST
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        'Verify',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                              ),
                            )
                          else
                            Container(
                              height: 52,
                              width: 52,
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.check_circle_rounded,
                                  color: accent, size: 28),
                            ),
                        ],
                      ),

                      // Error message
                      if (_gstError != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red, size: 15),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _gstError!,
                                style: GoogleFonts.poppins(
                                    fontSize: 12, color: Colors.red[700]),
                              ),
                            ),
                          ],
                        ),
                      ],

                      // GST Verified Info
                      if (_gstVerified && _gstData != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: accent.withOpacity(0.2)),
                          ),
                          child: Column(
                            children: [
                              _gstInfoRow(Icons.business, 'Business', _gstData!['businessName']),
                              const SizedBox(height: 6),
                              _gstInfoRow(Icons.location_on, 'State', _gstData!['state']),
                              const SizedBox(height: 6),
                              _gstInfoRow(Icons.verified, 'Status', _gstData!['status'],
                                  valueColor: accent),
                              const SizedBox(height: 6),
                              _gstInfoRow(Icons.category, 'Type', _gstData!['type']),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.lock_outline, size: 13, color: Colors.black38),
                          const SizedBox(width: 6),
                          Text(
                            'GST verified via government registry. Data is secure.',
                            style: GoogleFonts.poppins(fontSize: 11, color: Colors.black38),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── Business Details Section ──────────────────
                _SectionHeader(
                  icon: Icons.person_outline,
                  label: 'Business Details',
                  color: primary,
                ),

                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.black.withOpacity(0.08)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildField(
                        'Business Name *',
                        _businessNameCtrl,
                        'e.g. Fresh Mart Pvt Ltd',
                        Icons.business_rounded,
                        primary,
                      ),
                      const SizedBox(height: 14),
                      _buildField(
                        'Owner / Contact Name *',
                        _ownerCtrl,
                        'e.g. Rahul Sharma',
                        Icons.person_rounded,
                        primary,
                      ),
                      const SizedBox(height: 14),
                      _buildField(
                        'Phone Number *',
                        _phoneCtrl,
                        '10-digit mobile number',
                        Icons.phone_rounded,
                        primary,
                        inputType: TextInputType.phone,
                        maxLen: 10,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Why GST banner ──────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primary.withOpacity(0.15)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.shield_rounded, color: primary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Why GST verification?',
                              style: GoogleFonts.poppins(
                                  fontSize: 13, fontWeight: FontWeight.w700, color: primary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'GST verification ensures only legitimate businesses can bid on crops, protecting farmers from fraudulent buyers and ensuring smooth payment.',
                              style: GoogleFonts.poppins(
                                  fontSize: 12, color: Colors.black54, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ── Register Button ──────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (!_gstVerified || _isRegistering) ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      disabledBackgroundColor: Colors.grey[300],
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _isRegistering
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.5),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.storefront_rounded,
                                  color: Colors.white),
                              const SizedBox(width: 10),
                              Text(
                                _gstVerified
                                    ? 'Enter Crop Market'
                                    : 'Verify GST to Continue',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _gstInfoRow(IconData icon, String label, String value,
      {Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.black45),
        const SizedBox(width: 8),
        Text(label,
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.black45)),
        const Spacer(),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: valueColor ?? Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildField(
    String label,
    TextEditingController ctrl,
    String hint,
    IconData icon,
    Color primary, {
    TextInputType inputType = TextInputType.text,
    int? maxLen,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: inputType,
          maxLength: maxLen,
          style: GoogleFonts.poppins(fontSize: 14),
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: GoogleFonts.poppins(color: Colors.black26, fontSize: 13),
            prefixIcon: Icon(icon, color: primary, size: 20),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
              borderSide: BorderSide(color: primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  SECTION HEADER WIDGET
// ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final String? badge;
  final Color? badgeColor;

  const _SectionHeader({
    required this.icon,
    required this.label,
    required this.color,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.poppins(
              fontSize: 16, fontWeight: FontWeight.w700, color: Colors.black),
        ),
        if (badge != null) ...[
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: (badgeColor ?? color).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badge!,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: badgeColor ?? color,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  BUYER MARKET PAGE
// ─────────────────────────────────────────────────────────────

class BuyerMarketPage extends StatefulWidget {
  const BuyerMarketPage({super.key});

  @override
  State<BuyerMarketPage> createState() => _BuyerMarketPageState();
}

class _BuyerMarketPageState extends State<BuyerMarketPage>
    with TickerProviderStateMixin {
  static const Color primary = Color(0xFF2563EB);
  static const Color accent = Color(0xFF059669);

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buyer = BuyerAppState.currentBuyer!;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                          color: Colors.black, shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back,
                          color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          buyer.businessName,
                          style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded,
                                color: accent, size: 13),
                            const SizedBox(width: 4),
                            Text(
                              'GST Verified Buyer',
                              style: GoogleFonts.poppins(
                                  fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Verified Badge Bar ──────────────────────────
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_rounded, color: accent, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'GST: ${buyer.gstNumber} — Verified & trusted to bid',
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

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
                 indicator: UnderlineTabIndicator(borderRadius:BorderRadius.circular(20),
                   borderSide: BorderSide(color: Colors.deepOrangeAccent,width:2.5 )

                 ),
                // BoxDecoration(
                //   color: primary,
                //   borderRadius: BorderRadius.circular(12),
                // ),
                labelColor: Colors.green,
                unselectedLabelColor: Colors.black54,
                labelStyle: GoogleFonts.poppins(
                    fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: GoogleFonts.poppins(
                    fontSize: 13, fontWeight: FontWeight.w500),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: '🌾 Live Auctions'),
                  Tab(text: '📋 My Bids'),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _BuyerListingsTab(onBidPlaced: () => setState(() {})),
                  _MyBidsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  BUYER — LIVE AUCTIONS TAB
// ─────────────────────────────────────────────────────────────

class _BuyerListingsTab extends StatelessWidget {
  final VoidCallback onBidPlaced;
  const _BuyerListingsTab({required this.onBidPlaced});

  static const Color primary = Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    // Import AppState from the main file to get listings
    // Using AppState.listings (from the farmer file)
    final listings = AppState.listings.where((l) => l.status == 'active').toList();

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
              child: const Icon(Icons.hourglass_empty, color: primary, size: 40),
            ),
            const SizedBox(height: 16),
            Text('No active auctions',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Check back soon — farmers are listing crops',
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: listings.length,
      itemBuilder: (context, i) {
        return _BuyerCropCard(
          listing: listings[i],
          onBidPlaced: onBidPlaced,
        );
      },
    );
  }
}

class _BuyerCropCard extends StatelessWidget {
  final CropListing listing;
  final VoidCallback onBidPlaced;

  const _BuyerCropCard({required this.listing, required this.onBidPlaced});

  static const Color primary = Color(0xFF2563EB);

  String _timeLeft() {
    final diff = listing.biddingEndsAt.difference(DateTime.now());
    if (diff.isNegative) return 'Ended';
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes.remainder(60)}m';
    return '${diff.inMinutes}m left';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BidPlacingPage(listing: listing, onBidPlaced: onBidPlaced),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 4)),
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
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.agriculture_rounded,
                      color: Colors.green, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(listing.cropName,
                          style: GoogleFonts.poppins(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(
                        '${listing.quantity} ${listing.unit} • ${listing.description}',
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.black54),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '⏱ ${_timeLeft()}',
                    style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[800]),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            const Divider(height: 1, color: Color(0xFFF0F0F0)),
            const SizedBox(height: 14),

            Row(
              children: [
                _priceBox('Base Price', '₹${listing.basePrice.toStringAsFixed(0)}', Colors.black54),
                const SizedBox(width: 8),
                _priceBox(
                    'Highest Bid',
                    '₹${listing.highestBid.toStringAsFixed(0)}',
                    listing.bids.isNotEmpty ? Colors.green : Colors.black45,
                    highlight: listing.bids.isNotEmpty),
                const SizedBox(width: 8),
                _priceBox('Bids', '${listing.bids.length}', primary),
              ],
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        BidPlacingPage(listing: listing, onBidPlaced: onBidPlaced),
                  ),
                ),
                icon: const Icon(Icons.gavel_rounded, size: 18),
                label: Text('Place Bid',
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceBox(String label, String value, Color color,
      {bool highlight = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: highlight ? color.withOpacity(0.07) : Colors.grey[50],
          borderRadius: BorderRadius.circular(10),
          border: highlight
              ? Border.all(color: color.withOpacity(0.2))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.black45)),
            const SizedBox(height: 2),
            Text(value,
                style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  BID PLACING PAGE
// ─────────────────────────────────────────────────────────────

class BidPlacingPage extends StatefulWidget {
  final CropListing listing;
  final VoidCallback onBidPlaced;

  const BidPlacingPage(
      {super.key, required this.listing, required this.onBidPlaced});

  @override
  State<BidPlacingPage> createState() => _BidPlacingPageState();
}

class _BidPlacingPageState extends State<BidPlacingPage> {
  static const Color primary = Color(0xFF2563EB);

  final _bidCtrl = TextEditingController();
  bool _isPlacing = false;
  double? _bidAmount;

  double get _minBid =>
      widget.listing.highestBid + 1; // Must beat current highest

  void _updateBidAmount(String val) {
    setState(() => _bidAmount = double.tryParse(val));
  }

  bool get _isValidBid => _bidAmount != null && _bidAmount! >= _minBid;

  void _placeBid() async {
    if (!_isValidBid) return;

    HapticFeedback.mediumImpact();
    setState(() => _isPlacing = true);

    await Future.delayed(const Duration(milliseconds: 600));

    final buyer = BuyerAppState.currentBuyer!;
    final newBid = Bid(
      id: 'bid_${DateTime.now().millisecondsSinceEpoch}',
      buyerName: buyer.businessName,
      amount: _bidAmount!,
      placedAt: DateTime.now(),
    );

    // Add to listing
    (widget.listing.bids as List<Bid>).add(newBid);
    // Track in buyer's bids
    BuyerAppState.myBids.insert(0, newBid);

    setState(() => _isPlacing = false);

    if (mounted) {
      Navigator.pop(context);
      widget.onBidPlaced();

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          '🎉 Bid placed! ₹${_bidAmount!.toStringAsFixed(0)}/${widget.listing.unit} on ${widget.listing.cropName}',
          style: GoogleFonts.poppins(),
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final sortedBids = [...listing.bids]
      ..sort((a, b) => b.amount.compareTo(a.amount));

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
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                          color: Colors.black, shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back,
                          color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(listing.cropName,
                        style: GoogleFonts.poppins(
                            fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('🟢 Live',
                        style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[700])),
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
                    // Crop Overview
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4FF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: primary.withOpacity(0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(listing.description,
                              style: GoogleFonts.poppins(
                                  fontSize: 13, color: Colors.black54)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _cropStat('Quantity',
                                  '${listing.quantity} ${listing.unit}'),
                              _cropStat('Base Price',
                                  '₹${listing.basePrice.toStringAsFixed(0)}/${listing.unit}'),
                              _cropStat('Total Bids', '${listing.bids.length}'),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Highest Bid Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.green.withOpacity(0.08),
                            Colors.green.withOpacity(0.03)
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.green.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.trending_up_rounded,
                              color: Colors.green, size: 24),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Current Highest Bid',
                                  style: GoogleFonts.poppins(
                                      fontSize: 12, color: Colors.black54)),
                              Text(
                                '₹${listing.highestBid.toStringAsFixed(0)} / ${listing.unit}',
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.green[700],
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Total Value',
                                  style: GoogleFonts.poppins(
                                      fontSize: 11, color: Colors.black45)),
                              Text(
                                '₹${(listing.highestBid * listing.quantity).toStringAsFixed(0)}',
                                style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.green),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Place Bid Input
                    Text('Your Bid',
                        style: GoogleFonts.poppins(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Minimum bid: ₹${_minBid.toStringAsFixed(0)}/${listing.unit}',
                      style: GoogleFonts.poppins(fontSize: 12, color: Colors.black45),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _bidCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: _updateBidAmount,
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                            decoration: InputDecoration(
                              hintText: '₹0',
                              hintStyle: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black45),
                              prefixIcon: const Icon(Icons.currency_rupee,
                                  color: primary, size: 22),
                              suffixText: '/ ${listing.unit}',
                              suffixStyle: GoogleFonts.poppins(
                                  fontSize: 14, color: Colors.black45),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 16),
                              filled: true,
                              fillColor: const Color(0xFFF0F4FF),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: primary.withOpacity(0.2)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: primary.withOpacity(0.2)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    const BorderSide(color: primary, width: 2),
                              ),
                              errorText: _bidAmount != null && !_isValidBid
                                  ? 'Must be ≥ ₹${_minBid.toStringAsFixed(0)}'
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Total value preview
                    if (_isValidBid) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calculate_rounded,
                                color: primary, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              '${listing.quantity} ${listing.unit} × ₹${_bidAmount!.toStringAsFixed(0)} = ',
                              style: GoogleFonts.poppins(
                                  fontSize: 13, color: Colors.black54),
                            ),
                            Text(
                              '₹${(_bidAmount! * listing.quantity).toStringAsFixed(0)} total',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // GST badge for buyer identity
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user_rounded,
                              color: Color(0xFF059669), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Bidding as: ${BuyerAppState.currentBuyer!.businessName} · ${BuyerAppState.currentBuyer!.gstNumber}',
                              style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Place Bid Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: (_isValidBid && !_isPlacing) ? _placeBid : null,
                        icon: _isPlacing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.gavel_rounded),
                        label: Text(
                          _isPlacing ? 'Placing bid...' : 'Place Bid',
                          style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          disabledBackgroundColor: Colors.grey[300],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Bid History
                    Text('Bid History',
                        style: GoogleFonts.poppins(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),

                    if (sortedBids.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text('Be the first to bid!',
                              style:
                                  GoogleFonts.poppins(color: Colors.black38)),
                        ),
                      )
                    else
                      ...sortedBids.asMap().entries.map((e) {
                        final i = e.key;
                        final bid = e.value;
                        final isTop = i == 0;
                        final isMe = bid.buyerName ==
                            BuyerAppState.currentBuyer!.businessName;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isTop
                                ? primary.withOpacity(0.04)
                                : isMe
                                    ? Colors.blue.withOpacity(0.03)
                                    : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isTop
                                  ? primary.withOpacity(0.2)
                                  : Colors.black.withOpacity(0.07),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: isTop ? primary : Colors.grey[100],
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: isTop
                                      ? const Icon(Icons.emoji_events_rounded,
                                          color: Colors.white, size: 18)
                                      : Text('#${i + 1}',
                                          style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(bid.buyerName,
                                            style: GoogleFonts.poppins(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600)),
                                        if (isMe) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: primary.withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text('You',
                                                style: GoogleFonts.poppins(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w700,
                                                    color: primary)),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '${bid.placedAt.hour}:${bid.placedAt.minute.toString().padLeft(2, '0')}',
                                      style: GoogleFonts.poppins(
                                          fontSize: 11, color: Colors.black38),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '₹${bid.amount.toStringAsFixed(0)}/${listing.unit}',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isTop ? primary : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cropStat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.poppins(fontSize: 10, color: Colors.black45)),
          Text(value,
              style: GoogleFonts.poppins(
                  fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  MY BIDS TAB
// ─────────────────────────────────────────────────────────────

class _MyBidsTab extends StatelessWidget {
  static const Color primary = Color(0xFF2563EB);

  const _MyBidsTab();

  @override
  Widget build(BuildContext context) {
    final bids = BuyerAppState.myBids;

    if (bids.isEmpty) {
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
              child: const Icon(Icons.gavel_rounded, color: primary, size: 40),
            ),
            const SizedBox(height: 16),
            Text("No bids yet",
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text("Go to Live Auctions to start bidding",
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: bids.length,
      itemBuilder: (ctx, i) {
        final bid = bids[i];
        // Find the listing this bid belongs to
        final listing = AppState.listings.firstWhere(
          (l) => l.bids.any((b) => b.id == bid.id),
          orElse: () => AppState.listings.first,
        );
        final isWinning = listing.bids.isNotEmpty &&
            listing.bids.reduce((a, b) => a.amount > b.amount ? a : b).id ==
                bid.id;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isWinning
                  ? Colors.green.withOpacity(0.3)
                  : Colors.black.withOpacity(0.07),
              width: isWinning ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isWinning
                      ? Colors.green.withOpacity(0.1)
                      : primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isWinning ? Icons.emoji_events_rounded : Icons.gavel_rounded,
                  color: isWinning ? Colors.green : primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing.cropName,
                        style: GoogleFonts.poppins(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                      '${listing.quantity} ${listing.unit} · ${bid.placedAt.day}/${bid.placedAt.month}',
                      style:
                          GoogleFonts.poppins(fontSize: 11, color: Colors.black45),
                    ),
                    if (isWinning)
                      Text('🏆 Currently Winning!',
                          style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.green)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹${bid.amount.toStringAsFixed(0)}',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isWinning ? Colors.green : primary,
                    ),
                  ),
                  Text('/ ${listing.unit}',
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: Colors.black38)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
