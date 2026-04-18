// lib/pages/citizen_flow.dart
// PS11 — Citizen Mode: Voice navigator for scheme matching + facility finder

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/swasthya_api_service.dart';

class CitizenFlowPage extends StatefulWidget {
  final String language;
  const CitizenFlowPage({super.key, required this.language});

  @override
  State<CitizenFlowPage> createState() => _CitizenFlowPageState();
}

class _CitizenFlowPageState extends State<CitizenFlowPage>
    with TickerProviderStateMixin {
  late AnimationController _waveCtrl;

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

  // ── UI state ────────────────────────────────────────────────────────────
  bool _loading = false;
  int _step = 0; // 0=form, 1=schemes, 2=facility, 3=summary
  List<dynamic> _schemes = [];
  List<dynamic> _facilities = [];
  String _summaryPdfBase64 = '';
  String _whatsappText = '';
  String _error = '';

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
      'find_schemes': 'योजनाएं खोजें',
      'find_facility': 'अस्पताल खोजें',
      'schemes_title': 'पात्र योजनाएं',
      'facilities_title': 'नज़दीकी अस्पताल',
      'no_schemes': 'कोई योजना नहीं मिली',
      'generate_pdf': '📄 PDF बनाएं',
      'whatsapp': '📲 WhatsApp पर भेजें',
      'benefit': 'लाभ:',
      'documents': 'जरूरी दस्तावेज:',
      'enroll_steps': 'पंजीकरण कैसे करें:',
      'km_away': 'किमी दूर',
      'services': 'सेवाएं:',
      'back': 'वापस',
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
      'find_schemes': 'योजना शोधा',
      'find_facility': 'रुग्णालय शोधा',
      'schemes_title': 'पात्र योजना',
      'facilities_title': 'जवळचे रुग्णालय',
      'no_schemes': 'कोणतीही योजना मिळाली नाही',
      'generate_pdf': '📄 PDF बनवा',
      'whatsapp': '📲 WhatsApp वर पाठवा',
      'benefit': 'लाभ:',
      'documents': 'आवश्यक कागदपत्रे:',
      'enroll_steps': 'नोंदणी कशी करावी:',
      'km_away': 'किमी दूर',
      'services': 'सेवा:',
      'back': 'मागे',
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
      'find_schemes': 'திட்டங்கள் கண்டறி',
      'find_facility': 'மருத்துவமனை கண்டறி',
      'schemes_title': 'தகுதியான திட்டங்கள்',
      'facilities_title': 'அருகில் மருத்துவமனை',
      'no_schemes': 'திட்டங்கள் இல்லை',
      'generate_pdf': '📄 PDF உருவாக்கு',
      'whatsapp': '📲 WhatsApp அனுப்பு',
      'benefit': 'பலன்கள்:',
      'documents': 'ஆவணங்கள்:',
      'enroll_steps': 'சேர்வது எப்படி:',
      'km_away': 'கிமீ தொலைவில்',
      'services': 'சேவைகள்:',
      'back': 'திரும்பு',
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
      'find_schemes': 'Find Schemes',
      'find_facility': 'Find Hospital',
      'schemes_title': 'Eligible Schemes',
      'facilities_title': 'Nearest Hospital',
      'no_schemes': 'No schemes found',
      'generate_pdf': '📄 Generate PDF',
      'whatsapp': '📲 Share on WhatsApp',
      'benefit': 'Benefit:',
      'documents': 'Documents Required:',
      'enroll_steps': 'How to Register:',
      'km_away': 'km away',
      'services': 'Services:',
      'back': 'Back',
    },
  };

  String _t(String key) => _s[_lang]?[key] ?? _s['en']![key]!;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  // ── API calls ────────────────────────────────────────────────────────────

  Future<void> _findSchemes() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final profile = {
        'name': _nameCtrl.text.isEmpty ? 'Citizen' : _nameCtrl.text,
        'age': _age,
        'is_pregnant': _isPregnant,
        'weeks_gestation': _weeksGestation,
        'has_newborn': _hasNewborn,
        'income_category': _incomeCategory,
        'aadhaar_available': _aadhaarAvailable,
        'state': 'MH',
        'district': _district,
        'language': _lang,
      };
      final result = await SwasthyaApiService.matchSchemes(profile);
      if (result.containsKey('error')) {
        setState(() { _error = result['error']; _loading = false; });
        return;
      }
      setState(() {
        _schemes = result['schemes'] ?? [];
        _step = 1;
        _loading = false;
      });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _findFacility() async {
    setState(() { _loading = true; _error = ''; });
    // Use Mumbai as demo coordinates if GPS not available
    final lat = _lat ?? 19.076;
    final lng = _lng ?? 72.8777;
    final result = await SwasthyaApiService.nearestFacility(
        latitude: lat, longitude: lng, language: _lang);
    setState(() {
      _facilities = result['facilities'] ?? [];
      _step = 2;
      _loading = false;
    });
  }

  Future<void> _generatePdf() async {
    if (_schemes.isEmpty) return;
    setState(() => _loading = true);
    final data = {
      'citizen_profile': {
        'name': _nameCtrl.text.isEmpty ? 'Citizen' : _nameCtrl.text,
        'age': _age,
        'district': _district,
        'is_pregnant': _isPregnant,
        'income_category': _incomeCategory,
      },
      'schemes': _schemes,
      'nearest_facility': _facilities.isNotEmpty ? _facilities.first : null,
      'language': _lang,
    };
    final result = await SwasthyaApiService.generateSummary(data);
    setState(() {
      _summaryPdfBase64 = result['pdf_base64'] ?? '';
      _whatsappText = result['whatsapp_text'] ?? '';
      _step = 3;
      _loading = false;
    });
  }

  // ── Widgets ─────────────────────────────────────────────────────────────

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
            onChanged: (v) => _district = v,
            style: GoogleFonts.notoSans(),
            decoration: _inputDec('Raigad / Pune / Chennai…'),
          ),
        ),

        const SizedBox(height: 24),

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

        // CTA button
        ElevatedButton.icon(
          onPressed: _loading ? null : _findSchemes,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.search),
          label: Text(_t('find_schemes'),
              style: GoogleFonts.notoSans(
                  fontSize: 16, fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0277BD),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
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
                  label: Text(_t('find_facility'),
                      style: GoogleFonts.notoSans()),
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
                  onPressed: _loading ? null : _generatePdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: Text(_t('generate_pdf'),
                      style: GoogleFonts.notoSans()),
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
    final steps = (scheme['enrollment_steps_$_lang'] as List? ??
            scheme['enrollment_steps_en'] as List? ??
            [])
        .cast<String>();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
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
          subtitle: Container(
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
                                  shape: BoxShape.circle,
                                ),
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
                                        GoogleFonts.notoSans(fontSize: 12)),
                              ),
                            ],
                          ),
                        )),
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
            onPressed: _loading ? null : _generatePdf,
            icon: const Icon(Icons.picture_as_pdf),
            label: Text(_t('generate_pdf'),
                style: GoogleFonts.notoSans()),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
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
                style: GoogleFonts.notoSans(
                    fontSize: 12, color: Colors.black54)),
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
          if (services.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: services
                  .map((s) => Chip(
                        label: Text(s,
                            style: GoogleFonts.poppins(fontSize: 10)),
                        backgroundColor: const Color(0xFFE3F2FD),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                        labelPadding:
                            const EdgeInsets.symmetric(horizontal: 6),
                      ))
                  .toList(),
            ),
          ],
          // Voice direction
          if (f['voice_direction_hi'] != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.volume_up,
                      size: 16, color: Colors.orange),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      f['voice_direction_$_lang'] ??
                          f['voice_direction_hi'] ??
                          '',
                      style:
                          GoogleFonts.notoSans(fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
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
                Text('✅ PDF Ready!',
                    style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1B5E20))),
                const SizedBox(height: 8),
                Text(
                  'Entitlement PDF generated for ${_nameCtrl.text.isEmpty ? "citizen" : _nameCtrl.text} — ${_schemes.length} schemes matched.',
                  style: GoogleFonts.notoSans(fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_whatsappText.isNotEmpty) ...[
            Text('WhatsApp Text:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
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
              _summaryPdfBase64 = '';
            }),
            icon: const Icon(Icons.restart_alt),
            label:
                Text(_t('back'), style: GoogleFonts.notoSans()),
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

  // ── Layout ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final steps = [
      _t('name'),
      _t('schemes_title'),
      _t('facilities_title'),
      'PDF',
    ];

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
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      // Back button if not on first step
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

  // ── Helpers ──────────────────────────────────────────────────────────────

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
