// lib/pages/citizen_flow.dart
// PS11 — Citizen Mode: Real GPS + Groq AI scheme matching + PDF generation + Maps

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_filex/open_filex.dart';
import 'package:http/http.dart' as http;

// ─────────────────────────────────────────────────────────────────────────────
// REPLACE with your actual Groq API key — get one free at console.groq.com
// Recommended models: llama-3.3-70b-versatile | mixtral-8x7b-32768 | gemma2-9b-it
// ─────────────────────────────────────────────────────────────────────────────
// Groq keys moved to secure backend


class CitizenFlowPage extends StatefulWidget {
  final String language;
  const CitizenFlowPage({super.key, required this.language});

  @override
  State<CitizenFlowPage> createState() => _CitizenFlowPageState();
}

class _CitizenFlowPageState extends State<CitizenFlowPage>
    with TickerProviderStateMixin {
  // ── Form state ──────────────────────────────────────────────────────────
  final _nameCtrl = TextEditingController();
  int _age = 25;
  bool _isPregnant = false;
  int _weeksGestation = 0;
  bool _hasNewborn = false;
  String _incomeCategory = 'bpl';
  bool _aadhaarAvailable = true;
  double? _lat, _lng;
  String _district = '';
  String _locationStatus = '';

  // ── UI state ────────────────────────────────────────────────────────────
  bool _loading = false;
  int _step = 0; // 0=form, 1=schemes, 2=facility, 3=summary
  List<Map<String, dynamic>> _schemes = [];
  List<Map<String, dynamic>> _facilities = [];
  String _whatsappText = '';
  String _error = '';
  String? _pdfPath;

  String get _lang => widget.language;

  static const Map<String, Map<String, String>> _s = {
    'hi': {
      'title': 'नागरिक मोड',
      'name': 'पूरा नाम',
      'age': 'उम्र',
      'pregnant': 'क्या आप गर्भवती हैं?',
      'weeks': 'गर्भावस्था सप्ताह',
      'newborn': 'क्या नवजात है?',
      'income': 'आय वर्ग',
      'bpl': 'BPL (गरीबी रेखा से नीचे)',
      'apl': 'APL (सामान्य)',
      'aadhaar': 'आधार उपलब्ध है?',
      'district': 'जिला',
      'find_schemes': 'योजनाएं खोजें (AI)',
      'find_facility': 'नज़दीकी अस्पताल खोजें',
      'schemes_title': 'पात्र योजनाएं',
      'facilities_title': 'नज़दीकी अस्पताल',
      'no_schemes': 'कोई योजना नहीं मिली',
      'generate_pdf': '📄 PDF डाउनलोड करें',
      'whatsapp': '📲 WhatsApp पर भेजें',
      'benefit': 'लाभ:',
      'documents': 'जरूरी दस्तावेज:',
      'enroll_steps': 'पंजीकरण कैसे करें:',
      'km_away': 'किमी दूर',
      'services': 'सेवाएं:',
      'back': 'वापस',
      'get_location': '📍 स्थान प्राप्त करें',
      'open_maps': '🗺️ Maps में खोलें',
      'pdf_saved': 'PDF सहेजी गई',
      'loading_schemes': 'AI योजनाएं खोज रहा है...',
    },
    'mr': {
      'title': 'नागरिक मोड',
      'name': 'पूर्ण नाव',
      'age': 'वय',
      'pregnant': 'आपण गर्भवती आहात का?',
      'weeks': 'गर्भधारणा आठवडे',
      'newborn': 'नवजात आहे का?',
      'income': 'उत्पन्न श्रेणी',
      'bpl': 'BPL (दारिद्र्यरेषेखाली)',
      'apl': 'APL (सामान्य)',
      'aadhaar': 'आधार उपलब्ध आहे?',
      'district': 'जिल्हा',
      'find_schemes': 'योजना शोधा (AI)',
      'find_facility': 'रुग्णालय शोधा',
      'schemes_title': 'पात्र योजना',
      'facilities_title': 'जवळचे रुग्णालय',
      'no_schemes': 'कोणतीही योजना मिळाली नाही',
      'generate_pdf': '📄 PDF डाउनलोड करा',
      'whatsapp': '📲 WhatsApp वर पाठवा',
      'benefit': 'लाभ:',
      'documents': 'आवश्यक कागदपत्रे:',
      'enroll_steps': 'नोंदणी कशी करावी:',
      'km_away': 'किमी दूर',
      'services': 'सेवा:',
      'back': 'मागे',
      'get_location': '📍 स्थान मिळवा',
      'open_maps': '🗺️ Maps मध्ये उघडा',
      'pdf_saved': 'PDF जतन केली',
      'loading_schemes': 'AI योजना शोधत आहे...',
    },
    'ta': {
      'title': 'குடிமகன் முறை',
      'name': 'முழு பெயர்',
      'age': 'வயது',
      'pregnant': 'கர்ப்பமாக இருக்கிறீர்களா?',
      'weeks': 'கர்ப்ப வாரங்கள்',
      'newborn': 'குழந்தை இருக்கிறதா?',
      'income': 'வருமான வகை',
      'bpl': 'BPL (வறுமைக்கோட்டுக்கு கீழ்)',
      'apl': 'APL (சாதாரண)',
      'aadhaar': 'ஆதார் உள்ளதா?',
      'district': 'மாவட்டம்',
      'find_schemes': 'திட்டங்கள் கண்டறி (AI)',
      'find_facility': 'மருத்துவமனை கண்டறி',
      'schemes_title': 'தகுதியான திட்டங்கள்',
      'facilities_title': 'அருகில் மருத்துவமனை',
      'no_schemes': 'திட்டங்கள் இல்லை',
      'generate_pdf': '📄 PDF பதிவிறக்கு',
      'whatsapp': '📲 WhatsApp அனுப்பு',
      'benefit': 'பலன்கள்:',
      'documents': 'ஆவணங்கள்:',
      'enroll_steps': 'சேர்வது எப்படி:',
      'km_away': 'கிமீ தொலைவில்',
      'services': 'சேவைகள்:',
      'back': 'திரும்பு',
      'get_location': '📍 இருப்பிடம் பெறு',
      'open_maps': '🗺️ Maps-ல் திற',
      'pdf_saved': 'PDF சேமிக்கப்பட்டது',
      'loading_schemes': 'AI திட்டங்கள் தேடுகிறது...',
    },
    'en': {
      'title': 'Citizen Mode',
      'name': 'Full Name',
      'age': 'Age',
      'pregnant': 'Are you pregnant?',
      'weeks': 'Weeks of Pregnancy',
      'newborn': 'Do you have a newborn?',
      'income': 'Income Category',
      'bpl': 'BPL (Below Poverty Line)',
      'apl': 'APL (General)',
      'aadhaar': 'Aadhaar available?',
      'district': 'District',
      'find_schemes': 'Find Schemes (AI)',
      'find_facility': 'Find Hospital',
      'schemes_title': 'Eligible Schemes',
      'facilities_title': 'Nearest Hospital',
      'no_schemes': 'No schemes found',
      'generate_pdf': '📄 Download PDF',
      'whatsapp': '📲 Share on WhatsApp',
      'benefit': 'Benefit:',
      'documents': 'Documents Required:',
      'enroll_steps': 'How to Register:',
      'km_away': 'km away',
      'services': 'Services:',
      'back': 'Back',
      'get_location': '📍 Get My Location',
      'open_maps': '🗺️ Open in Maps',
      'pdf_saved': 'PDF Saved',
      'loading_schemes': 'AI finding schemes...',
    },
  };

  String _t(String key) => _s[_lang]?[key] ?? _s['en']![key]!;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  // ── 1. REAL GPS LOCATION ──────────────────────────────────────────────────

  Future<void> _getLocation() async {
    setState(() => _locationStatus = 'Requesting permission...');

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() =>
          _locationStatus = 'Location services disabled. Please enable GPS.');
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() => _locationStatus = 'Location permission denied.');
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() => _locationStatus =
          'Permission permanently denied. Enable in Settings.');
      await Geolocator.openAppSettings();
      return;
    }

    setState(() => _locationStatus = 'Getting position...');
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _locationStatus =
            '✅ ${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
      });
    } catch (e) {
      setState(() => _locationStatus = 'Could not get location: $e');
    }
  }

  // ── 2. OPEN GOOGLE MAPS ───────────────────────────────────────────────────

  Future<void> _openInMaps(double lat, double lng, String name) async {
    // Try Google Maps app first, fall back to browser
    final googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(name)}&center=$lat,$lng',
    );
    final googleMapsApp =
        Uri.parse('geo:$lat,$lng?q=${Uri.encodeComponent(name)}');

    if (await canLaunchUrl(googleMapsApp)) {
      await launchUrl(googleMapsApp);
    } else if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Could not open Maps. Please install Google Maps.')),
        );
      }
    }
  }

  // ── 3. CLAUDE AI SCHEME MATCHING ─────────────────────────────────────────

  Future<void> _findSchemes() async {
    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final String profileSummary = 'Name: ${_nameCtrl.text}, Age: $_age, Pregnant: $_isPregnant, District: $_district, Income: $_incomeCategory';
      final response = await http.post(
        Uri.parse('http://10.10.37.128:8000/api/v1/nlp/parse'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'text': profileSummary,
          'language': _lang,
          'city': 'Mumbai',
          'state': 'Maharashtra',
          'district': _district,
        }),
      );


      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // The backend now returns the schemes directly
        setState(() {
          _schemes = List<Map<String, dynamic>>.from(data['schemes'] ?? []);
          _step = 1;
          _loading = false;
        });
      } else {
        setState(() {
          _error = 'Backend Error: ${response.statusCode}';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _loading = false;
      });
    }

  }

  // ── 4. FIND NEAREST FACILITY (via Claude + optional real coords) ──────────

  Future<void> _findFacility() async {
    setState(() {
      _loading = true;
      _error = '';
    });

    final lat = _lat ?? 19.076;
    final lng = _lng ?? 72.8777;
    final districtName = _district.isEmpty ? 'Pune' : _district;

    try {

      final response = await http.post(
        Uri.parse('http://10.10.37.128:8000/api/v1/facilities/nearest'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'latitude': lat,
          'longitude': lng,
          'city': districtName,
          'state': 'Maharashtra',
          'type': 'hospital'
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _facilities = List<Map<String, dynamic>>.from(data['facilities'] ?? []);
          _step = 2;
          _loading = false;
        });
      } else {
        setState(() {
          _error = 'Backend Error: ${response.statusCode}';
          _loading = false;
        });
      }
    } catch (e) {

      setState(() {
        _error = 'Error: $e';
        _loading = false;
      });
    }
  }

  // ── 5. REAL PDF GENERATION ────────────────────────────────────────────────

  Future<void> _generateAndDownloadPdf() async {
    if (_schemes.isEmpty) return;
    setState(() => _loading = true);

    final pdf = pw.Document();
    final name = _nameCtrl.text.isEmpty ? 'Citizen' : _nameCtrl.text;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue800, width: 2)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Swasthya Setu — Entitlement Summary',
                      style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue800)),
                  pw.Text('Government Health Schemes — Maharashtra',
                      style: const pw.TextStyle(
                          fontSize: 11, color: PdfColors.grey700)),
                ],
              ),
              pw.Text(
                DateTime.now().toString().split(' ')[0],
                style:
                    const pw.TextStyle(fontSize: 11, color: PdfColors.grey600),
              ),
            ],
          ),
        ),
        build: (ctx) => [
          // Citizen Profile Box
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            margin: const pw.EdgeInsets.only(bottom: 20),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColors.blue200),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Citizen Profile',
                    style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800)),
                pw.SizedBox(height: 8),
                pw.Table(
                  columnWidths: {
                    0: const pw.FixedColumnWidth(120),
                    1: const pw.FlexColumnWidth(),
                  },
                  children: [
                    _pdfRow('Name', name),
                    _pdfRow('Age', '$_age years'),
                    _pdfRow('District',
                        _district.isEmpty ? 'Not specified' : _district),
                    _pdfRow('Income Category', _incomeCategory.toUpperCase()),
                    if (_isPregnant)
                      _pdfRow('Pregnancy', '$_weeksGestation weeks'),
                    if (_hasNewborn) _pdfRow('Newborn', 'Yes'),
                    _pdfRow('Aadhaar',
                        _aadhaarAvailable ? 'Available' : 'Not available'),
                  ],
                ),
              ],
            ),
          ),

          pw.Text('Eligible Government Schemes (${_schemes.length})',
              style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green800)),
          pw.SizedBox(height: 12),

          // Schemes
          ..._schemes.asMap().entries.map((entry) {
            final i = entry.key;
            final s = entry.value;
            final sName = s['name_en'] ?? s['id'] ?? 'Scheme ${i + 1}';
            final sBenefit = s['benefit_en'] ?? '';
            final sDocs =
                (s['documents_required'] as List?)?.cast<String>() ?? [];
            final sSteps =
                (s['enrollment_steps_en'] as List?)?.cast<String>() ?? [];

            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 16),
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(sName,
                            style: pw.TextStyle(
                                fontSize: 13,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.blue800)),
                      ),
                      if (s['amount'] != null)
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.green100,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(s['amount'],
                              style: pw.TextStyle(
                                  fontSize: 11,
                                  color: PdfColors.green800,
                                  fontWeight: pw.FontWeight.bold)),
                        ),
                    ],
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(sBenefit,
                      style: const pw.TextStyle(
                          fontSize: 11, color: PdfColors.grey800)),
                  if (sDocs.isNotEmpty) ...[
                    pw.SizedBox(height: 8),
                    pw.Text('Documents Required:',
                        style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey700)),
                    ...sDocs.map((d) => pw.Padding(
                          padding: const pw.EdgeInsets.only(left: 12, top: 2),
                          child: pw.Text('• $d',
                              style: const pw.TextStyle(fontSize: 10)),
                        )),
                  ],
                  if (sSteps.isNotEmpty) ...[
                    pw.SizedBox(height: 8),
                    pw.Text('How to Register:',
                        style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey700)),
                    ...sSteps.asMap().entries.map((e) => pw.Padding(
                          padding: const pw.EdgeInsets.only(left: 12, top: 2),
                          child: pw.Text('${e.key + 1}. ${e.value}',
                              style: const pw.TextStyle(fontSize: 10)),
                        )),
                  ],
                  if (s['helpline'] != null) ...[
                    pw.SizedBox(height: 6),
                    pw.Text('Helpline: ${s['helpline']}',
                        style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.blue700,
                            fontWeight: pw.FontWeight.bold)),
                  ],
                ],
              ),
            );
          }),

          // Nearest Facility
          if (_facilities.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text('Nearest Health Facility',
                style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green800)),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: PdfColors.green50,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColors.green200),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(_facilities.first['name'] ?? '',
                      style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green800)),
                  if (_facilities.first['address'] != null)
                    pw.Text(_facilities.first['address'],
                        style: const pw.TextStyle(
                            fontSize: 11, color: PdfColors.grey700)),
                  if (_facilities.first['phone'] != null)
                    pw.Text('📞 ${_facilities.first['phone']}',
                        style: const pw.TextStyle(
                            fontSize: 11, color: PdfColors.blue700)),
                ],
              ),
            ),
          ],

          // Footer
          pw.SizedBox(height: 20),
          pw.Divider(),
          pw.Text(
            'Generated by Swasthya Setu App | This document is for informational purposes only.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500),
          ),
        ],
      ),
    );

    // Save PDF
    try {
      final dir = await getApplicationDocumentsDirectory();
      final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final file = File(
          '${dir.path}/Swasthya_Setu_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(await pdf.save());

      // Build WhatsApp text
      final schemeNames = _schemes.map((s) => s['name_en'] ?? '').join(', ');
      _whatsappText = 'Swasthya Setu — Health Scheme Summary for $name\n\n'
          '✅ Eligible Schemes (${_schemes.length}): $schemeNames\n\n'
          '📍 Nearest Facility: ${_facilities.isNotEmpty ? _facilities.first['name'] : 'Not found'}\n\n'
          'Visit your nearest Anganwadi/PHC to enroll. Helpline: 104';

      setState(() {
        _pdfPath = file.path;
        _step = 3;
        _loading = false;
      });

      // Auto-open PDF
      await OpenFilex.open(file.path);
    } catch (e) {
      setState(() {
        _error = 'PDF Error: $e';
        _loading = false;
      });
    }
  }

  pw.TableRow _pdfRow(String label, String value) => pw.TableRow(children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Text(label,
              style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ),
      ]);

  // ── WIDGETS ───────────────────────────────────────────────────────────────

  Widget _buildStep0Form() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Name
        _field(
          label: _t('name'),
          child: TextField(
            controller: _nameCtrl,
            style: GoogleFonts.notoSans(),
            decoration: _inputDec(_t('name')),
          ),
        ),

        // Age
        _field(
          label: '${_t('age')}: $_age',
          child: Slider(
            value: _age.toDouble(),
            min: 15,
            max: 70,
            divisions: 55,
            activeColor: const Color(0xFF0277BD),
            label: '$_age',
            onChanged: (v) => setState(() => _age = v.round()),
          ),
        ),

        // Pregnant toggle
        _field(
          label: _t('pregnant'),
          child: Row(
            children: [
              Switch(
                value: _isPregnant,
                activeColor: const Color(0xFF0277BD),
                onChanged: (v) => setState(() => _isPregnant = v),
              ),
              if (_isPregnant) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_t('weeks')}: $_weeksGestation',
                          style: GoogleFonts.notoSans(fontSize: 13)),
                      Slider(
                        value: _weeksGestation.toDouble(),
                        min: 0,
                        max: 42,
                        divisions: 42,
                        activeColor: const Color(0xFF0277BD),
                        label: '$_weeksGestation',
                        onChanged: (v) =>
                            setState(() => _weeksGestation = v.round()),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // Newborn
        _field(
          label: _t('newborn'),
          child: Switch(
            value: _hasNewborn,
            activeColor: const Color(0xFF0277BD),
            onChanged: (v) => setState(() => _hasNewborn = v),
          ),
        ),

        // Income
        _field(
          label: _t('income'),
          child: DropdownButton<String>(
            value: _incomeCategory,
            isExpanded: true,
            style: GoogleFonts.notoSans(color: Colors.black87),
            items: [
              DropdownMenuItem(value: 'bpl', child: Text(_t('bpl'))),
              DropdownMenuItem(value: 'apl', child: Text(_t('apl'))),
            ],
            onChanged: (v) => setState(() => _incomeCategory = v!),
          ),
        ),

        // Aadhaar
        _field(
          label: _t('aadhaar'),
          child: Switch(
            value: _aadhaarAvailable,
            activeColor: const Color(0xFF0277BD),
            onChanged: (v) => setState(() => _aadhaarAvailable = v),
          ),
        ),

        // District
        _field(
          label: _t('district'),
          child: TextField(
            onChanged: (v) => setState(() => _district = v),
            style: GoogleFonts.notoSans(),
            decoration: _inputDec('Raigad / Pune / Chennai…'),
          ),
        ),

        // ── REAL GPS LOCATION SECTION ──
        _field(
          label: 'Location',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: _getLocation,
                icon: const Icon(Icons.my_location, size: 16),
                label: Text(_t('get_location'), style: GoogleFonts.notoSans()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0277BD),
                  side: const BorderSide(color: Color(0xFF0277BD)),
                ),
              ),
              if (_locationStatus.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(_locationStatus,
                    style: GoogleFonts.notoSans(
                        fontSize: 12,
                        color: _locationStatus.startsWith('✅')
                            ? Colors.green.shade700
                            : Colors.orange.shade700)),
              ],
            ],
          ),
        ),

        const SizedBox(height: 8),

        if (_error.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_error,
                style: GoogleFonts.notoSans(
                    color: Colors.red.shade700, fontSize: 13)),
          ),

        ElevatedButton.icon(
          onPressed: _loading ? null : _findSchemes,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.auto_awesome),
          label: Text(
            _loading ? _t('loading_schemes') : _t('find_schemes'),
            style:
                GoogleFonts.notoSans(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0277BD),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  Widget _buildStep1Schemes() {
    return Column(
      children: [
        Expanded(
          child: _schemes.isEmpty
              ? Center(
                  child: Text(_t('no_schemes'),
                      style: GoogleFonts.notoSans(fontSize: 16)))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _schemes.length,
                  itemBuilder: (_, i) => _schemeCard(_schemes[i]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _findFacility,
                  icon: const Icon(Icons.local_hospital),
                  label:
                      Text(_t('find_facility'), style: GoogleFonts.notoSans()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0277BD),
                    side: const BorderSide(color: Color(0xFF0277BD)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _generateAndDownloadPdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  label:
                      Text(_t('generate_pdf'), style: GoogleFonts.notoSans()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _schemeCard(Map<String, dynamic> scheme) {
    final nameLang = scheme['name_$_lang'] ?? scheme['name_en'] ?? scheme['id'];
    final benefitLang = scheme['benefit_$_lang'] ?? scheme['benefit_en'] ?? '';
    final docs = (scheme['documents_required'] as List?)?.cast<String>() ?? [];
    final steps = ((scheme['enrollment_steps_$_lang'] ??
                scheme['enrollment_steps_en']) as List?)
            ?.cast<String>() ??
        [];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          title: Text(nameLang,
              style: GoogleFonts.notoSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0277BD))),
          subtitle: Row(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  scheme['scheme_type']?.toString().toUpperCase() ?? '',
                  style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0277BD)),
                ),
              ),
              if (scheme['amount'] != null) ...[
                const SizedBox(width: 8),
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    scheme['amount'],
                    style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1B5E20)),
                  ),
                ),
              ],
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHead(_t('benefit')),
                  Text(benefitLang,
                      style: GoogleFonts.notoSans(
                          fontSize: 13, height: 1.5, color: Colors.black87)),
                  const SizedBox(height: 10),
                  if (docs.isNotEmpty) ...[
                    _sectionHead(_t('documents')),
                    ...docs.map((d) => Row(children: [
                          const Icon(Icons.check_circle_outline,
                              size: 14, color: Colors.green),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(d,
                                  style: GoogleFonts.notoSans(fontSize: 12))),
                        ])),
                    const SizedBox(height: 10),
                  ],
                  if (steps.isNotEmpty) ...[
                    _sectionHead(_t('enroll_steps')),
                    ...steps.asMap().entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: const BoxDecoration(
                                    color: Color(0xFF0277BD),
                                    shape: BoxShape.circle),
                                child: Center(
                                  child: Text('${e.key + 1}',
                                      style: GoogleFonts.poppins(
                                          fontSize: 10, color: Colors.white)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(e.value,
                                      style:
                                          GoogleFonts.notoSans(fontSize: 12))),
                            ],
                          ),
                        )),
                  ],
                  if (scheme['helpline'] != null) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      const Icon(Icons.phone, size: 14, color: Colors.green),
                      const SizedBox(width: 4),
                      Text('Helpline: ${scheme['helpline']}',
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2Facilities() {
    return Column(
      children: [
        Expanded(
          child: _facilities.isEmpty
              ? Center(
                  child: Text('No facilities found',
                      style: GoogleFonts.notoSans()))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _facilities.length,
                  itemBuilder: (_, i) => _facilityCard(_facilities[i]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton.icon(
            onPressed: _loading ? null : _generateAndDownloadPdf,
            icon: const Icon(Icons.picture_as_pdf),
            label: Text(_t('generate_pdf'), style: GoogleFonts.notoSans()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _facilityCard(Map<String, dynamic> f) {
    final dist = (f['distance_km'] as num?)?.toStringAsFixed(1) ?? '?';
    final services = (f['services'] as List?)?.cast<String>() ?? [];
    final facilityLat = (f['latitude'] as num?)?.toDouble();
    final facilityLng = (f['longitude'] as num?)?.toDouble();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  f['facility_type'] ?? '',
                  style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1B5E20)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(f['name'] ?? '',
                    style: GoogleFonts.notoSans(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Text('$dist ${_t('km_away')}',
                  style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFF0277BD),
                      fontWeight: FontWeight.w600)),
            ],
          ),
          if (f['address'] != null) ...[
            const SizedBox(height: 6),
            Text(f['address'],
                style:
                    GoogleFonts.notoSans(fontSize: 12, color: Colors.black54)),
          ],
          if (f['phone'] != null) ...[
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.phone, size: 13, color: Colors.green),
              const SizedBox(width: 4),
              Text(f['phone'],
                  style: GoogleFonts.poppins(
                      fontSize: 12, color: Colors.green.shade700)),
            ]),
          ],
          if (f['open_hours'] != null) ...[
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.access_time, size: 13, color: Colors.orange),
              const SizedBox(width: 4),
              Text(f['open_hours'],
                  style: GoogleFonts.poppins(
                      fontSize: 11, color: Colors.orange.shade700)),
            ]),
          ],
          if (services.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: services
                  .map((s) => Chip(
                        label:
                            Text(s, style: GoogleFonts.poppins(fontSize: 10)),
                        backgroundColor: const Color(0xFFE3F2FD),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                      ))
                  .toList(),
            ),
          ],
          if (f['voice_direction_$_lang'] != null ||
              f['voice_direction_hi'] != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.volume_up, size: 16, color: Colors.orange),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      f['voice_direction_$_lang'] ??
                          f['voice_direction_hi'] ??
                          '',
                      style: GoogleFonts.notoSans(fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // ── MAPS BUTTON (FIXED) ──
          if (facilityLat != null && facilityLng != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () =>
                    _openInMaps(facilityLat, facilityLng, f['name'] ?? ''),
                icon: const Icon(Icons.map, size: 16),
                label: Text(_t('open_maps'),
                    style: GoogleFonts.notoSans(fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0277BD),
                  side: const BorderSide(color: Color(0xFF0277BD)),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStep3Summary() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('✅ ${_t('pdf_saved')}',
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1B5E20))),
                const SizedBox(height: 8),
                Text(
                  'Entitlement PDF downloaded for ${_nameCtrl.text.isEmpty ? "citizen" : _nameCtrl.text} — ${_schemes.length} schemes matched.',
                  style: GoogleFonts.notoSans(fontSize: 13, height: 1.5),
                ),
                if (_pdfPath != null) ...[
                  const SizedBox(height: 8),
                  Text('Saved to: $_pdfPath',
                      style: GoogleFonts.notoSans(
                          fontSize: 11, color: Colors.grey.shade600)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_whatsappText.isNotEmpty) ...[
            Text('WhatsApp Summary:',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(_whatsappText,
                  style: GoogleFonts.notoSans(fontSize: 12, height: 1.5)),
            ),
          ],
          const SizedBox(height: 16),

          // Open PDF again
          if (_pdfPath != null)
            ElevatedButton.icon(
              onPressed: () => OpenFilex.open(_pdfPath!),
              icon: const Icon(Icons.picture_as_pdf),
              label: Text('Open PDF', style: GoogleFonts.notoSans()),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0277BD),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),

          const SizedBox(height: 12),

          // Copy WhatsApp
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _whatsappText));
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard!')));
            },
            icon: const Icon(Icons.copy),
            label: Text(_t('whatsapp'), style: GoogleFonts.notoSans()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _step = 0;
              _schemes = [];
              _facilities = [];
              _pdfPath = null;
            }),
            icon: const Icon(Icons.restart_alt),
            label: Text(_t('back'), style: GoogleFonts.notoSans()),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0277BD),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FFFE),
      appBar: AppBar(
        title: Text(_t('title'),
            style: GoogleFonts.notoSans(fontWeight: FontWeight.w700)),
        backgroundColor: const Color(0xFF0277BD),
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_step + 1) / 4,
            backgroundColor: Colors.white30,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ),
      body: Stack(
        children: [
          IndexedStack(
            index: _step,
            children: [
              _buildStep0Form(),
              _buildStep1Schemes(),
              _buildStep2Facilities(),
              _buildStep3Summary(),
            ],
          ),
          if (_loading)
            Container(
              color: Colors.black26,
              child: Center(
                child: Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          _step == 0 ? _t('loading_schemes') : 'Please wait...',
                          style: GoogleFonts.notoSans(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: _step > 0 && _step < 3
          ? FloatingActionButton.small(
              onPressed: () => setState(() => _step--),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF0277BD),
              child: const Icon(Icons.arrow_back),
            )
          : null,
    );
  }

  Widget _field({required String label, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.notoSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.notoSans(color: Colors.black38, fontSize: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        filled: true,
        fillColor: Colors.white,
      );

  Widget _sectionHead(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: GoogleFonts.notoSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.black54)),
      );
}
