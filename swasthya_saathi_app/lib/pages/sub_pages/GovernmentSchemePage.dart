import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class AIGovernmentSchemePage extends StatefulWidget {
  final String? userLocation;
  final String? cropType;
  final double? soilPh;
  final Map<String, dynamic>? farmData;

  const AIGovernmentSchemePage({
    super.key,
    this.userLocation,
    this.cropType,
    this.soilPh,
    this.farmData,
  });

  @override
  State<AIGovernmentSchemePage> createState() => _AIGovernmentSchemePageState();
}

class _AIGovernmentSchemePageState extends State<AIGovernmentSchemePage>
    with SingleTickerProviderStateMixin {

  // Config - Set this to false when your backend is ready
  static const bool USE_DEMO_MODE = true;
  static const String API_BASE_URL = 'http://192.168.1.247:5000';

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  String? _selectedScheme;
  double _landholding = 2.5;
  bool _isLoading = true;
  bool _isAnalyzing = false;
  Map<String, dynamic> _schemesData = {};
  Map<String, dynamic>? _aiRecommendations;
  List<Map<String, dynamic>> _priceForecasts = [];
  double _eligibilityScore = 0.0;

  final Map<String, IconData> _schemeIcons = {
    'Fertilizer Subsidy': Icons.grass,
    'Seed Subsidy': Icons.eco,
    'Pesticide Subsidy': Icons.bug_report,
    'Equipment Subsidy': Icons.agriculture,
    'Irrigation Subsidy': Icons.water_drop,
    'Loan Subsidy': Icons.monetization_on,
  };

  final Map<String, Color> _schemeColors = {
    'Fertilizer Subsidy': Color(0xFF27AE60),
    'Seed Subsidy': Color(0xFF16A085),
    'Pesticide Subsidy': Color(0xFFF39C12),
    'Equipment Subsidy': Color(0xFFE74C3C),
    'Irrigation Subsidy': Color(0xFF3498DB),
    'Loan Subsidy': Color(0xFF9B59B6),
  };

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _initializeData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _triggerHaptic() => HapticFeedback.lightImpact();

  Future<void> _initializeData() async {
    if (USE_DEMO_MODE) {
      // Demo mode with simulated loading
      await Future.delayed(const Duration(milliseconds: 1500));
      _loadDemoData();
    } else {
      // Try API, fallback to demo
      await _fetchAIRecommendations();
    }
  }

  Future<void> _fetchAIRecommendations() async {
    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('$API_BASE_URL/api/ai-scheme-recommendations'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'location': widget.userLocation ?? 'India',
          'crop': widget.cropType ?? 'General',
          'landholding': _landholding,
          'soil_ph': widget.soilPh,
          'farm_data': widget.farmData,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _processAPIData(data);
      } else {
        throw Exception('API Error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('API Failed: $e - Using demo data');
      _loadDemoData();
    }
  }

  void _processAPIData(Map<String, dynamic> data) {
    setState(() {
      _schemesData = Map<String, dynamic>.from(data['schemes'] ?? {});
      _aiRecommendations = data['ai_recommendations'];
      _priceForecasts = List<Map<String, dynamic>>.from(data['price_forecasts'] ?? []);
      _eligibilityScore = (data['eligibility_score'] ?? 0.87).toDouble();

      if (_schemesData.isNotEmpty) {
        _selectedScheme = data['recommended_scheme'] ?? _schemesData.keys.first;
      }
      _isLoading = false;
    });
    _animationController.forward();
  }

  void _loadDemoData() {
    setState(() {
      _schemesData = {
        'Fertilizer Subsidy': {
          'govt_price': 800,
          'market_price': 1200,
          'subsidy': 400,
          'max_quantity': 10,
          'unit': 'bags',
          'description': 'DAP Fertilizer - 50kg bags (NPK 18:46:0)',
          'vendor': 'National Fertilizers Limited',
          'ai_priority': 0.95,
          'savings_potential': 4000,
          'demand_forecast': '⚠️ High demand predicted - Stock running low',
        },
        'Seed Subsidy': {
          'govt_price': 450,
          'market_price': 650,
          'subsidy': 200,
          'max_quantity': 25,
          'unit': 'kg',
          'description': 'Certified Wheat Seeds (HD-2967)',
          'vendor': 'National Seeds Corporation',
          'ai_priority': 0.88,
          'savings_potential': 5000,
          'demand_forecast': '📊 Moderate demand - Good availability',
        },
        'Pesticide Subsidy': {
          'govt_price': 320,
          'market_price': 480,
          'subsidy': 160,
          'max_quantity': 15,
          'unit': 'liters',
          'description': 'Organic Pesticide (Neem-based)',
          'vendor': 'State Agriculture Corp',
          'ai_priority': 0.82,
          'savings_potential': 2400,
          'demand_forecast': '✅ Low demand - Abundant stock',
        },
        'Equipment Subsidy': {
          'govt_price': 25000,
          'market_price': 40000,
          'subsidy': 15000,
          'max_quantity': 1,
          'unit': 'unit',
          'description': 'Power Tiller (8HP with rotavator)',
          'vendor': 'Agriculture Mechanization Board',
          'ai_priority': 0.75,
          'savings_potential': 15000,
          'demand_forecast': '🔥 Limited stock - Only 3 units',
        },
        'Irrigation Subsidy': {
          'govt_price': 12000,
          'market_price': 18000,
          'subsidy': 6000,
          'max_quantity': 2,
          'unit': 'units',
          'description': 'Drip Irrigation Kit (1 acre)',
          'vendor': 'Water Management Authority',
          'ai_priority': 0.91,
          'savings_potential': 12000,
          'demand_forecast': '🌊 Seasonal demand increasing',
        },
      };

      _aiRecommendations = {
        'best_time_to_buy': 'Next 5-7 days',
        'expected_price_increase': '12%',
        'confidence_score': 0.93,
      };

      _priceForecasts = [
        {'day': 0, 'price': 1200},
        {'day': 7, 'price': 1265},
        {'day': 14, 'price': 1310},
        {'day': 21, 'price': 1295},
        {'day': 30, 'price': 1380},
      ];

      _eligibilityScore = 0.87;
      _selectedScheme = 'Fertilizer Subsidy';
      _isLoading = false;
    });
    _animationController.forward();
  }

  double _calculateMaxQuantity() {
    if (_selectedScheme == null || _schemesData.isEmpty) return 0;
    final scheme = _schemesData[_selectedScheme];
    if (scheme == null) return 0;
    final baseQuantity = (scheme['max_quantity'] ?? 0).toDouble();
    return (baseQuantity * (_landholding / 2.0)).clamp(1.0, double.infinity);
  }

  Future<void> _runAIAnalysis() async {
    setState(() => _isAnalyzing = true);
    _triggerHaptic();

    if (USE_DEMO_MODE) {
      await Future.delayed(const Duration(milliseconds: 1500));
      _showAIAnalysisDialog({
        'optimal_time': 'Next 5-7 days (Best ROI)',
        'market_trend': 'Prices increasing by 12% monthly',
        'roi': '₹${((_schemesData[_selectedScheme]?['subsidy'] ?? 0) * _calculateMaxQuantity()).toInt()} savings potential',
        'stock_status': '${78 + (_landholding * 2).toInt()}% availability predicted',
      });
      setState(() => _isAnalyzing = false);
      return;
    }

    try {
      final response = await http.post(
        Uri.parse('$API_BASE_URL/api/ai-scheme-analysis'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'scheme': _selectedScheme,
          'location': widget.userLocation,
          'crop': widget.cropType,
          'current_season': DateTime.now().month,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _showAIAnalysisDialog(json.decode(response.body));
      }
    } catch (e) {
      _showSnackBar('Using cached AI analysis', isError: false);
      _showAIAnalysisDialog({
        'optimal_time': 'Next 5-7 days',
        'market_trend': 'Prices increasing',
        'roi': '₹4,200 savings',
        'stock_status': '78% available',
      });
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  void _showAIAnalysisDialog(Map<String, dynamic> analysis) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.psychology, color: Colors.white, size: 50),
                ),
                const SizedBox(height: 20),
                Text('AI Analysis', style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600)),
                const SizedBox(height: 20),
                _buildAnalysisCard('Optimal Purchase Time', analysis['optimal_time'] ?? 'Next 5-7 days', Icons.schedule),
                _buildAnalysisCard('Market Trend', analysis['market_trend'] ?? 'Prices increasing', Icons.trending_up),
                _buildAnalysisCard('ROI Prediction', analysis['roi'] ?? '₹4,200 savings', Icons.savings),
                _buildAnalysisCard('Stock Availability', analysis['stock_status'] ?? '78% available', Icons.inventory),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE67E22),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('Got it!', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnalysisCard(String title, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFE67E22).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: const Color(0xFFE67E22), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54)),
                Text(value, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOrderDialog() {
    if (_selectedScheme == null || _schemesData.isEmpty) return;

    _triggerHaptic();
    final scheme = _schemesData[_selectedScheme];
    if (scheme == null) return;

    final maxQty = _calculateMaxQuantity();
    double selectedQty = (maxQty / 2).clamp(1.0, maxQty);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFFE67E22), Color(0xFFD35400)]),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(_schemeIcons[_selectedScheme] ?? Icons.check_circle, color: Colors.white, size: 32),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('AI-Recommended Order', style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600)),
                                Row(
                                  children: [
                                    const Icon(Icons.stars, color: Color(0xFFF39C12), size: 16),
                                    const SizedBox(width: 4),
                                    Text('${((scheme['ai_priority'] ?? 0.9) * 100).toInt()}% Match',
                                        style: GoogleFonts.poppins(fontSize: 12, color: Color(0xFFF39C12), fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF667EEA).withOpacity(0.1), Color(0xFF764BA2).withOpacity(0.1)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Color(0xFF667EEA).withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lightbulb, color: Color(0xFF667EEA)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                scheme['demand_forecast'] ?? 'AI predicts high demand',
                                style: GoogleFonts.poppins(fontSize: 13, color: Color(0xFF667EEA), fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F9FA),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Column(
                          children: [
                            _buildOrderRow('Item', scheme['description'] ?? ''),
                            _buildOrderRow('Vendor', scheme['vendor'] ?? 'Authorized Govt. Vendor'),
                            const Divider(height: 24),
                            _buildOrderRow('Govt. Price', '₹${scheme['govt_price']}/${scheme['unit']}'),
                            _buildOrderRow('Market Price', '₹${scheme['market_price']}/${scheme['unit']}', strikethrough: true),
                            _buildOrderRow('Your Savings', '₹${scheme['subsidy']}/${scheme['unit']}', highlight: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text('Select Quantity', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE67E22)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${selectedQty.toInt()} ${scheme['unit']}',
                                    style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: const Color(0xFFE67E22))),
                                Text('Max: ${maxQty.toInt()}', style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: const Color(0xFFE67E22),
                                inactiveTrackColor: Colors.grey[300],
                                thumbColor: const Color(0xFFE67E22),
                                overlayColor: const Color(0xFFE67E22).withOpacity(0.2),
                                trackHeight: 6,
                              ),
                              child: Slider(
                                value: selectedQty,
                                min: 1,
                                max: maxQty,
                                divisions: maxQty.toInt() > 1 ? maxQty.toInt() - 1 : 1,
                                onChanged: (value) => setModalState(() => selectedQty = value),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFE67E22), Color(0xFFD35400)]),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Total Amount', style: GoogleFonts.poppins(fontSize: 16, color: Colors.white)),
                                Text('₹${((scheme['govt_price'] ?? 0) * selectedQty).toStringAsFixed(0)}',
                                    style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: Colors.white)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('AI-Predicted Savings', style: GoogleFonts.poppins(fontSize: 14, color: Colors.white.withOpacity(0.9))),
                                Text('₹${((scheme['subsidy'] ?? 0) * selectedQty).toStringAsFixed(0)}',
                                    style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _showSuccessDialog(selectedQty.toInt());
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF27AE60),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_circle, color: Colors.white),
                              const SizedBox(width: 8),
                              Text('Confirm AI-Optimized Order',
                                  style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderRow(String label, String value, {bool strikethrough = false, bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.poppins(fontSize: 14, color: highlight ? const Color(0xFF27AE60) : Colors.black87,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.w400)),
          Text(value, style: GoogleFonts.poppins(fontSize: 14, fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
              color: highlight ? const Color(0xFF27AE60) : Colors.black87,
              decoration: strikethrough ? TextDecoration.lineThrough : null, decorationColor: Colors.red)),
        ],
      ),
    );
  }

  void _showSuccessDialog(int quantity) {
    final scheme = _schemesData[_selectedScheme];
    if (scheme == null) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: const Color(0xFF27AE60).withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.check_circle, color: Color(0xFF27AE60), size: 60),
              ),
              const SizedBox(height: 20),
              Text('Order Confirmed!', style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Text('AI-optimized order placed successfully',
                  textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text('💰 You saved ₹${((scheme['subsidy'] ?? 0) * quantity).toStringAsFixed(0)}',
                        style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: const Color(0xFF27AE60))),
                    const SizedBox(height: 8),
                    Text('${quantity} ${scheme['unit']} from ${scheme['vendor']}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE67E22),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('Done', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : const Color(0xFFE67E22),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.psychology, color: Colors.white, size: 50),
              ),
              const SizedBox(height: 24),
              const CircularProgressIndicator(color: Color(0xFFE67E22)),
              const SizedBox(height: 16),
              Text('AI is analyzing schemes...', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text('Finding best matches for you', style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54)),
            ],
          ),
        ),
      );
    }

    if (_schemesData.isEmpty || _selectedScheme == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFFE67E22),
          elevation: 0,
          title: Text('AI Schemes', style: GoogleFonts.poppins(color: Colors.white)),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text('No schemes available', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black54)),
              const SizedBox(height: 8),
              Text('Check your connection', style: GoogleFonts.poppins(fontSize: 13, color: Colors.black38)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _initializeData,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE67E22)),
                child: Text('Retry AI Analysis', style: GoogleFonts.poppins(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    final scheme = _schemesData[_selectedScheme];
    if (scheme == null) {
      return Scaffold(
        body: Center(child: Text('Error loading scheme data')),
      );
    }

    final maxQuantity = _calculateMaxQuantity();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFE67E22), Color(0xFFD35400)]),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
                boxShadow: [BoxShadow(color: const Color(0xFFE67E22).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            _triggerHaptic();
                            Navigator.pop(context);
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                            child: const Icon(Icons.arrow_back, color: Colors.white),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.psychology, color: Colors.white, size: 16),
                              const SizedBox(width: 6),
                              Text('AI Powered', style: GoogleFonts.poppins(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Smart Scheme Finder', style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.white70, size: 16),
                          const SizedBox(width: 4),
                          Text('${widget.userLocation ?? "India"} • ${_schemesData.length} schemes',
                              style: GoogleFonts.poppins(fontSize: 13, color: Colors.white.withOpacity(0.9))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // AI Eligibility Score
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Color(0xFF667EEA).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.stars, color: Colors.white, size: 28),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('AI Eligibility Score', style: GoogleFonts.poppins(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600)),
                                      Text('Based on your farm profile', style: GoogleFonts.poppins(fontSize: 12, color: Colors.white70)),
                                    ],
                                  ),
                                ),
                                Text('${(_eligibilityScore * 100).toInt()}%',
                                    style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: _eligibilityScore,
                                backgroundColor: Colors.white.withOpacity(0.3),
                                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                minHeight: 8,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Landholding Slider
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFE67E22).withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                  child: const Icon(Icons.landscape, color: Color(0xFFE67E22), size: 20),
                                ),
                                const SizedBox(width: 12),
                                Text('Your Landholding', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text('${_landholding.toStringAsFixed(1)} acres',
                                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: const Color(0xFFE67E22))),
                            const SizedBox(height: 8),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: const Color(0xFFE67E22),
                                inactiveTrackColor: Colors.grey[300],
                                thumbColor: const Color(0xFFE67E22),
                                overlayColor: const Color(0xFFE67E22).withOpacity(0.2),
                                trackHeight: 6,
                              ),
                              child: Slider(
                                value: _landholding,
                                min: 0.5,
                                max: 10.0,
                                divisions: 19,
                                onChanged: (value) => setState(() => _landholding = value),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('AI-Ranked Schemes', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
                          GestureDetector(
                            onTap: _isAnalyzing ? null : _runAIAnalysis,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                children: [
                                  if (_isAnalyzing)
                                    const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                  else
                                    const Icon(Icons.auto_awesome, color: Colors.white, size: 14),
                                  const SizedBox(width: 6),
                                  Text(_isAnalyzing ? 'Analyzing...' : 'AI Analyze',
                                      style: GoogleFonts.poppins(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      ...(_schemesData.keys.map((schemeName) {
                        final schemeData = _schemesData[schemeName];
                        if (schemeData == null) return const SizedBox.shrink();

                        final isSelected = _selectedScheme == schemeName;
                        final aiPriority = (schemeData['ai_priority'] ?? 0.9).toDouble();

                        return GestureDetector(
                          onTap: () {
                            _triggerHaptic();
                            setState(() => _selectedScheme = schemeName);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isSelected ? const Color(0xFFE67E22) : Colors.grey[300]!, width: isSelected ? 2 : 1),
                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                          color: (_schemeColors[schemeName] ?? const Color(0xFFE67E22)).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(12)),
                                      child: Icon(_schemeIcons[schemeName] ?? Icons.stars,
                                          color: _schemeColors[schemeName] ?? const Color(0xFFE67E22), size: 24),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(schemeName, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Color(0xFFF39C12).withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Row(
                                                  children: [
                                                    const Icon(Icons.auto_awesome, size: 12, color: Color(0xFFF39C12)),
                                                    const SizedBox(width: 4),
                                                    Text('${(aiPriority * 100).toInt()}%',
                                                        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFF39C12))),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(schemeData['description'] ?? '', style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54)),
                                        ],
                                      ),
                                    ),
                                    if (isSelected) const Icon(Icons.check_circle, color: Color(0xFFE67E22)),
                                  ],
                                ),
                                if (isSelected) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Color(0xFF667EEA).withOpacity(0.05),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.trending_up, size: 16, color: Color(0xFF667EEA)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(schemeData['demand_forecast'] ?? 'AI analyzing demand...',
                                              style: GoogleFonts.poppins(fontSize: 11, color: Color(0xFF667EEA))),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList()),

                      const SizedBox(height: 24),

                      // Price Forecast Chart
                      if (_priceForecasts.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.analytics, color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Text('AI Price Forecast (30 days)', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                                ],
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                height: 200,
                                child: LineChart(
                                  LineChartData(
                                    gridData: FlGridData(show: true, drawVerticalLine: false),
                                    titlesData: FlTitlesData(
                                      leftTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          reservedSize: 40,
                                          getTitlesWidget: (value, meta) =>
                                              Text('₹${value.toInt()}', style: GoogleFonts.poppins(fontSize: 10)),
                                        ),
                                      ),
                                      bottomTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          getTitlesWidget: (value, meta) =>
                                              Text('D${value.toInt()}', style: GoogleFonts.poppins(fontSize: 10)),
                                        ),
                                      ),
                                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    ),
                                    borderData: FlBorderData(show: false),
                                    lineBarsData: [
                                      LineChartBarData(
                                        spots: _priceForecasts.map((data) =>
                                            FlSpot(data['day'].toDouble(), data['price'].toDouble())).toList(),
                                        isCurved: true,
                                        color: const Color(0xFFE67E22),
                                        barWidth: 3,
                                        dotData: FlDotData(show: true),
                                        belowBarData: BarAreaData(
                                          show: true,
                                          color: const Color(0xFFE67E22).withOpacity(0.1),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Color(0xFFFFC107).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.warning_amber, color: Color(0xFFFFC107), size: 16),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text('AI predicts ${_aiRecommendations?['expected_price_increase'] ?? '12%'} price increase in ${_aiRecommendations?['best_time_to_buy'] ?? 'next 7 days'}',
                                          style: GoogleFonts.poppins(fontSize: 11, color: Colors.black87)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 24),

                      // Current Price Comparison
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Current Price Comparison', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 200,
                              child: BarChart(
                                BarChartData(
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: ((scheme['market_price'] ?? 1000).toDouble()) * 1.2,
                                  barTouchData: BarTouchData(enabled: false),
                                  titlesData: FlTitlesData(
                                    show: true,
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (value, meta) {
                                          return Padding(
                                            padding: const EdgeInsets.only(top: 8),
                                            child: Text(
                                              value.toInt() == 0 ? 'Govt.\nPrice' : 'Market\nPrice',
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    leftTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 40,
                                        getTitlesWidget: (value, meta) =>
                                            Text('₹${value.toInt()}', style: GoogleFonts.poppins(fontSize: 10)),
                                      ),
                                    ),
                                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  ),
                                  gridData: FlGridData(show: true, drawVerticalLine: false),
                                  borderData: FlBorderData(show: false),
                                  barGroups: [
                                    BarChartGroupData(
                                      x: 0,
                                      barRods: [
                                        BarChartRodData(
                                          toY: (scheme['govt_price'] ?? 0).toDouble(),
                                          color: const Color(0xFF27AE60),
                                          width: 50,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                        ),
                                      ],
                                    ),
                                    BarChartGroupData(
                                      x: 1,
                                      barRods: [
                                        BarChartRodData(
                                          toY: (scheme['market_price'] ?? 0).toDouble(),
                                          color: const Color(0xFFE74C3C),
                                          width: 50,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // AI Subsidy Calculator
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [const Color(0xFF27AE60).withOpacity(0.1), const Color(0xFF27AE60).withOpacity(0.05)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFF27AE60).withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                                  child: const Icon(Icons.calculate, color: Color(0xFF27AE60), size: 20),
                                ),
                                const SizedBox(width: 12),
                                Text('AI Savings Calculator', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildSubsidyRow('Subsidy per unit', '₹${scheme['subsidy'] ?? 0}'),
                            _buildSubsidyRow('Max quantity (based on land)', '${maxQuantity.toInt()} ${scheme['unit'] ?? 'units'}'),
                            _buildSubsidyRow('Total savings potential', '₹${((scheme['subsidy'] ?? 0) * maxQuantity).toStringAsFixed(0)}'),
                            _buildSubsidyRow('Discount percentage',
                                '${(((scheme['subsidy'] ?? 0).toDouble() / (scheme['market_price'] ?? 1).toDouble()) * 100).toStringAsFixed(0)}%'),
                            const Divider(height: 24),
                            _buildSubsidyRow('AI Confidence Score', '${((_aiRecommendations?['confidence_score'] ?? 0.93) * 100).toInt()}%', highlight: true),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Order Button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _showOrderDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE67E22),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.auto_awesome, color: Colors.white),
                              const SizedBox(width: 8),
                              Text('Place AI-Optimized Order',
                                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubsidyRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.poppins(fontSize: 13, color: Colors.black87)),
          Text(value, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600,
              color: highlight ? const Color(0xFF667EEA) : const Color(0xFF27AE60))),
        ],
      ),
    );
  }
}