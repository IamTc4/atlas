// lib/pages/worker_flow.dart
// PS9 — ANM Worker Mode: Vitals → CDSS Risk Assessment → Referral Slip

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/swasthya_api_service.dart';

class WorkerFlowPage extends StatefulWidget {
  final String language;
  const WorkerFlowPage({super.key, required this.language});

  @override
  State<WorkerFlowPage> createState() => _WorkerFlowPageState();
}

class _WorkerFlowPageState extends State<WorkerFlowPage> {
  // ── Vitals state ──────────────────────────────────────────────────────────
  final _patientNameCtrl = TextEditingController();
  final _workerNameCtrl = TextEditingController();
  int _bpSystolic = 120;
  int _bpDiastolic = 80;
  int _weeksGestation = 28;
  double _muacCm = 24.0;
  double _hbGdl = 11.0;
  int _fhrBpm = 140;
  bool _oedema = false;
  bool _headache = false;
  bool _bleeding = false;
  bool _convulsions = false;
  bool _reducedMovement = false;
  bool _isNeonate = false;
  int _neonateAgeHours = 0;
  double _birthWeightKg = 2.8;
  bool _hypothermia = false;
  bool _poorFeed = false;
  bool _jaundice = false;

  // ── UI state ──────────────────────────────────────────────────────────────
  bool _loading = false;
  int _step = 0; // 0=vitals, 1=result, 2=referral
  Map<String, dynamic> _cdssResult = {};
  Map<String, dynamic> _referral = {};
  String _error = '';
  String get _lang => widget.language;

  static const Map<String, Map<String, String>> _s = {
    'hi': {
      'title': 'ANM वर्कर मोड',
      'patient_name': 'मरीज का नाम',
      'worker_name': 'ANM का नाम',
      'bp': 'ब्लड प्रेशर (BP)',
      'systolic': 'सिस्टोलिक',
      'diastolic': 'डायस्टोलिक',
      'weeks': 'गर्भावस्था (हफ्ते)',
      'muac': 'MUAC (cm)',
      'hb': 'हीमोग्लोबिन (g/dL)',
      'fhr': 'FHR (बीट/मिनट)',
      'oedema': 'सूजन (Oedema)',
      'headache': 'सिरदर्द',
      'bleeding': 'खून बहना',
      'convulsions': 'दौरे (Convulsions)',
      'reduced_movement': 'हलचल कम',
      'neonate': 'नवजात मोड',
      'neonate_age': 'नवजात की उम्र (घंटे)',
      'birth_weight': 'जन्म वजन (kg)',
      'hypothermia': 'ठंड',
      'poor_feed': 'दूध नहीं पी रहा',
      'jaundice': 'पीलिया',
      'assess': 'जांच करें',
      'risk_result': 'जोखिम मूल्यांकन',
      'generate_referral': 'रेफरल स्लिप बनाएं',
      'new_assessment': 'नई जांच',
      'conditions': 'पहचाने गए:',
      'rationale': 'कारण:',
      'recommendations': 'सिफारिशें:',
      'destination': 'रेफरल:',
      'risk_low': '✅ कम जोखिम',
      'risk_medium': '⚠️ मध्यम जोखिम',
      'risk_high': '🚨 उच्च जोखिम',
      'risk_critical': '🔴 गंभीर स्थिति',
    },
    'mr': {
      'title': 'ANM वर्कर मोड',
      'patient_name': 'रुग्णाचे नाव',
      'worker_name': 'ANM चे नाव',
      'bp': 'रक्तदाब (BP)',
      'systolic': 'सिस्टोलिक',
      'diastolic': 'डायस्टोलिक',
      'weeks': 'गर्भधारणा (आठवडे)',
      'muac': 'MUAC (cm)',
      'hb': 'हिमोग्लोबिन (g/dL)',
      'fhr': 'FHR (ठोके/मिनिट)',
      'oedema': 'सूज (Oedema)',
      'headache': 'डोकेदुखी',
      'bleeding': 'रक्तस्राव',
      'convulsions': 'झटके',
      'reduced_movement': 'हालचाल कमी',
      'neonate': 'नवजात मोड',
      'neonate_age': 'नवजात वय (तास)',
      'birth_weight': 'जन्म वजन (kg)',
      'hypothermia': 'थंडी',
      'poor_feed': 'दूध पित नाही',
      'jaundice': 'कावीळ',
      'assess': 'तपासणी करा',
      'risk_result': 'जोखीम मूल्यमापन',
      'generate_referral': 'रेफरल स्लिप बनवा',
      'new_assessment': 'नवीन तपासणी',
      'conditions': 'आढळलेले:',
      'rationale': 'कारण:',
      'recommendations': 'शिफारसी:',
      'destination': 'रेफरल:',
      'risk_low': '✅ कमी जोखीम',
      'risk_medium': '⚠️ मध्यम जोखीम',
      'risk_high': '🚨 उच्च जोखीम',
      'risk_critical': '🔴 गंभीर स्थिती',
    },
    'ta': {
      'title': 'ANM பணியாளர் முறை',
      'patient_name': 'நோயாளி பெயர்',
      'worker_name': 'ANM பெயர்',
      'bp': 'இரத்த அழுத்தம்',
      'systolic': 'சிஸ்டோலிக்',
      'diastolic': 'டயஸ்டோலிக்',
      'weeks': 'கர்ப்ப வாரங்கள்',
      'muac': 'MUAC (cm)',
      'hb': 'ஹீமோகுளோபின் (g/dL)',
      'fhr': 'FHR (தாள/நிமிடம்)',
      'oedema': 'வீக்கம்',
      'headache': 'தலைவலி',
      'bleeding': 'இரத்தப்போக்கு',
      'convulsions': 'வலிப்பு',
      'reduced_movement': 'குறைந்த அசைவு',
      'neonate': 'நவஜாத முறை',
      'neonate_age': 'நவஜாத வயது (மணி)',
      'birth_weight': 'பிறப்பு எடை (kg)',
      'hypothermia': 'குளிர்',
      'poor_feed': 'தாய்ப்பால் குடிக்கவில்லை',
      'jaundice': 'மஞ்சள் காமாலை',
      'assess': 'மதிப்பீடு செய்',
      'risk_result': 'அபாய மதிப்பீடு',
      'generate_referral': 'பரிந்துரை உருவாக்கு',
      'new_assessment': 'புதிய மதிப்பீடு',
      'conditions': 'கண்டுபிடிக்கப்பட்டவை:',
      'rationale': 'காரணம்:',
      'recommendations': 'பரிந்துரைகள்:',
      'destination': 'பரிந்துரை:',
      'risk_low': '✅ குறைந்த அபாயம்',
      'risk_medium': '⚠️ நடுத்தர அபாயம்',
      'risk_high': '🚨 அதிக அபாயம்',
      'risk_critical': '🔴 தீவிர நிலை',
    },
    'en': {
      'title': 'ANM Worker Mode',
      'patient_name': 'Patient Name',
      'worker_name': 'ANM Name',
      'bp': 'Blood Pressure',
      'systolic': 'Systolic',
      'diastolic': 'Diastolic',
      'weeks': 'Weeks of Gestation',
      'muac': 'MUAC (cm)',
      'hb': 'Haemoglobin (g/dL)',
      'fhr': 'FHR (bpm)',
      'oedema': 'Oedema',
      'headache': 'Headache',
      'bleeding': 'Bleeding',
      'convulsions': 'Convulsions',
      'reduced_movement': 'Reduced Foetal Movement',
      'neonate': 'Neonate Mode',
      'neonate_age': 'Neonate Age (hours)',
      'birth_weight': 'Birth Weight (kg)',
      'hypothermia': 'Hypothermia',
      'poor_feed': 'Poor Feeding',
      'jaundice': 'Jaundice',
      'assess': 'Assess Patient',
      'risk_result': 'Risk Assessment',
      'generate_referral': 'Generate Referral Slip',
      'new_assessment': 'New Assessment',
      'conditions': 'Conditions Detected:',
      'rationale': 'Rationale:',
      'recommendations': 'Recommendations:',
      'destination': 'Refer To:',
      'risk_low': '✅ Low Risk',
      'risk_medium': '⚠️ Moderate Risk',
      'risk_high': '🚨 High Risk',
      'risk_critical': '🔴 Critical',
    },
  };

  String _t(String key) => _s[_lang]?[key] ?? _s['en']![key]!;

  // ── API calls ─────────────────────────────────────────────────────────────

  Future<void> _assess() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final vitals = {
        'bp_systolic': _bpSystolic,
        'bp_diastolic': _bpDiastolic,
        'weeks_gestation': _weeksGestation,
        'muac_cm': _muacCm,
        'hb_gdl': _hbGdl,
        'fhr_bpm': _fhrBpm,
        'oedema': _oedema,
        'headache': _headache,
        'bleeding': _bleeding,
        'convulsions': _convulsions,
        'reduced_foetal_movement': _reducedMovement,
        'is_neonate': _isNeonate,
        'neonate_age_hours': _neonateAgeHours,
        'birth_weight_kg': _birthWeightKg,
        'hypothermia': _hypothermia,
        'poor_feeding': _poorFeed,
        'jaundice': _jaundice,
        'language': _lang,
        'patient_name': _patientNameCtrl.text,
        'worker_id': _workerNameCtrl.text,
      };
      final result = await SwasthyaApiService.assessPatient(vitals);
      if (result.containsKey('error')) {
        setState(() {
          _error = result['error'];
          _loading = false;
        });
        return;
      }
      setState(() {
        _cdssResult = result;
        _step = 1;
        _loading = false;
      });
      HapticFeedback.heavyImpact();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _generateReferral() async {
    setState(() => _loading = true);
    final vitalsMap = {
      'bp_systolic': _bpSystolic,
      'bp_diastolic': _bpDiastolic,
      'weeks_gestation': _weeksGestation,
    };
    final referralData = {
      'patient_name':
          _patientNameCtrl.text.isEmpty ? 'Patient' : _patientNameCtrl.text,
      'patient_age': 25,
      'vitals': vitalsMap,
      'cdss_result': _cdssResult,
      'referring_facility': 'PHC',
      'destination_facility':
          _cdssResult['referral_recommendation']?['destination'] ?? 'CHC',
      'worker_name':
          _workerNameCtrl.text.isEmpty ? 'ANM' : _workerNameCtrl.text,
      'language': _lang,
    };
    final result = await SwasthyaApiService.generateReferral(referralData);
    setState(() {
      _referral = result;
      _step = 2;
      _loading = false;
    });
  }

  // ── Risk display ─────────────────────────────────────────────────────────

  Color _riskColor(String risk) {
    switch (risk.toUpperCase()) {
      case 'CRITICAL':
        return Colors.purple.shade800;
      case 'HIGH':
        return Colors.red.shade700;
      case 'MEDIUM':
        return Colors.orange.shade700;
      default:
        return Colors.green.shade700;
    }
  }

  String _riskLabel(String risk) {
    switch (risk.toUpperCase()) {
      case 'CRITICAL':
        return _t('risk_critical');
      case 'HIGH':
        return _t('risk_high');
      case 'MEDIUM':
        return _t('risk_medium');
      default:
        return _t('risk_low');
    }
  }

  // ── Step widgets ─────────────────────────────────────────────────────────

  Widget _buildVitalsForm() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Names
        _field(
            _t('patient_name'),
            TextField(
              controller: _patientNameCtrl,
              decoration: _inputDec('Kamla Devi…'),
              style: GoogleFonts.notoSans(),
            )),
        _field(
            _t('worker_name'),
            TextField(
              controller: _workerNameCtrl,
              decoration: _inputDec('ANM Sunita…'),
              style: GoogleFonts.notoSans(),
            )),

        // Mode toggle
        _boolTile(_t('neonate'), _isNeonate,
            (v) => setState(() => _isNeonate = v), Colors.purple),

        const Divider(height: 24),

        if (!_isNeonate) ...[
          // ── Maternal vitals ──────────────────────────────────────────
          _sectionHeader('🩺 Maternal Vitals'),

          // BP
          _field(
            '${_t('bp')}: $_bpSystolic / $_bpDiastolic mmHg',
            Row(children: [
              Expanded(
                  child: Column(children: [
                Text(_t('systolic'), style: GoogleFonts.notoSans(fontSize: 11)),
                Slider(
                    value: _bpSystolic.toDouble(),
                    min: 70,
                    max: 200,
                    activeColor: _bpSystolic >= 140 ? Colors.red : Colors.blue,
                    label: '$_bpSystolic',
                    divisions: 130,
                    onChanged: (v) => setState(() => _bpSystolic = v.round())),
              ])),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(children: [
                Text(_t('diastolic'),
                    style: GoogleFonts.notoSans(fontSize: 11)),
                Slider(
                    value: _bpDiastolic.toDouble(),
                    min: 40,
                    max: 130,
                    activeColor: _bpDiastolic >= 90 ? Colors.red : Colors.blue,
                    label: '$_bpDiastolic',
                    divisions: 90,
                    onChanged: (v) => setState(() => _bpDiastolic = v.round())),
              ])),
            ]),
          ),

          // BP warning
          if (_bpSystolic >= 140 || _bpDiastolic >= 90)
            _warningBanner(
                '⚠️ BP elevated (≥140/90) — potential preeclampsia risk'),

          _field(
              '${_t('weeks')}: $_weeksGestation',
              Slider(
                  value: _weeksGestation.toDouble(),
                  min: 1,
                  max: 42,
                  activeColor: const Color(0xFFB71C1C),
                  label: '$_weeksGestation',
                  divisions: 41,
                  onChanged: (v) =>
                      setState(() => _weeksGestation = v.round()))),

          _field(
              '${_t('muac')}: ${_muacCm.toStringAsFixed(1)} cm',
              Slider(
                  value: _muacCm,
                  min: 14,
                  max: 35,
                  activeColor: _muacCm < 21 ? Colors.red : Colors.teal,
                  label: _muacCm.toStringAsFixed(1),
                  divisions: 42,
                  onChanged: (v) => setState(() => _muacCm = v))),

          if (_muacCm < 21)
            _warningBanner('⚠️ MUAC < 21 cm — severe acute malnutrition'),

          _field(
              '${_t('hb')}: ${_hbGdl.toStringAsFixed(1)} g/dL',
              Slider(
                  value: _hbGdl,
                  min: 4,
                  max: 16,
                  activeColor: _hbGdl < 7
                      ? Colors.red
                      : _hbGdl < 10
                          ? Colors.orange
                          : Colors.teal,
                  label: _hbGdl.toStringAsFixed(1),
                  divisions: 24,
                  onChanged: (v) => setState(() => _hbGdl = v))),

          _field(
              '${_t('fhr')}: $_fhrBpm bpm',
              Slider(
                  value: _fhrBpm.toDouble(),
                  min: 60,
                  max: 200,
                  activeColor: (_fhrBpm < 110 || _fhrBpm > 160)
                      ? Colors.red
                      : Colors.green,
                  label: '$_fhrBpm',
                  divisions: 140,
                  onChanged: (v) => setState(() => _fhrBpm = v.round()))),

          if (_fhrBpm < 110 || _fhrBpm > 160)
            _warningBanner('⚠️ Abnormal FHR (normal: 110–160 bpm)'),

          const SizedBox(height: 8),
          _sectionHeader('📋 Symptoms (select all that apply)'),
          _boolTile(_t('oedema'), _oedema, (v) => setState(() => _oedema = v),
              Colors.orange),
          _boolTile(_t('headache'), _headache,
              (v) => setState(() => _headache = v), Colors.orange),
          _boolTile(_t('bleeding'), _bleeding,
              (v) => setState(() => _bleeding = v), Colors.red),
          _boolTile(_t('convulsions'), _convulsions,
              (v) => setState(() => _convulsions = v), Colors.red),
          _boolTile(_t('reduced_movement'), _reducedMovement,
              (v) => setState(() => _reducedMovement = v), Colors.orange),
        ] else ...[
          // ── Neonate vitals ────────────────────────────────────────────
          _sectionHeader('👶 Neonate Vitals'),

          _field(
              '${_t('neonate_age')}: $_neonateAgeHours hours',
              Slider(
                  value: _neonateAgeHours.toDouble(),
                  min: 0,
                  max: 720,
                  activeColor: Colors.purple,
                  label: '$_neonateAgeHours hrs',
                  divisions: 72,
                  onChanged: (v) =>
                      setState(() => _neonateAgeHours = v.round()))),

          _field(
              '${_t('birth_weight')}: ${_birthWeightKg.toStringAsFixed(1)} kg',
              Slider(
                  value: _birthWeightKg,
                  min: 0.5,
                  max: 5.0,
                  activeColor:
                      _birthWeightKg < 2.5 ? Colors.red : Colors.purple,
                  label: _birthWeightKg.toStringAsFixed(1),
                  divisions: 45,
                  onChanged: (v) => setState(() => _birthWeightKg = v))),

          if (_birthWeightKg < 2.5)
            _warningBanner(
                '⚠️ Low Birth Weight (< 2.5 kg) — SNCU referral needed'),

          _boolTile(_t('hypothermia'), _hypothermia,
              (v) => setState(() => _hypothermia = v), Colors.blue),
          _boolTile(_t('poor_feed'), _poorFeed,
              (v) => setState(() => _poorFeed = v), Colors.orange),
          _boolTile(_t('jaundice'), _jaundice,
              (v) => setState(() => _jaundice = v), Colors.orange),
        ],

        const SizedBox(height: 16),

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
          onPressed: _loading ? null : _assess,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.analytics_outlined),
          label: Text(_t('assess'),
              style: GoogleFonts.notoSans(
                  fontSize: 16, fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFB71C1C),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  Widget _buildCDSSResult() {
    if (_cdssResult.isEmpty)
      return const Center(child: CircularProgressIndicator());

    final risk = _cdssResult['risk_level'] ?? 'LOW';
    final riskColor = _riskColor(risk);
    final conditions =
        (_cdssResult['conditions_detected'] as List?)?.cast<String>() ?? [];
    final rationale = (_cdssResult['rationale'] as List?)?.cast<String>() ?? [];
    final recommendations =
        (_cdssResult['recommendations'] as List?)?.cast<String>() ?? [];
    final referralRec =
        _cdssResult['referral_recommendation'] as Map<String, dynamic>? ?? {};
    final confidencePct =
        ((_cdssResult['confidence'] as num? ?? 0) * 100).round();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Risk banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: riskColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: riskColor, width: 2),
          ),
          child: Column(
            children: [
              Text(_riskLabel(risk),
                  style: GoogleFonts.notoSans(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: riskColor)),
              const SizedBox(height: 8),
              Text(
                  '${_patientNameCtrl.text.isEmpty ? "Patient" : _patientNameCtrl.text} · ${_weeksGestation}w gestation',
                  style: GoogleFonts.notoSans(
                      fontSize: 13, color: Colors.black54)),
              const SizedBox(height: 8),
              Text(
                  '${_t('bp')}: $_bpSystolic/$_bpDiastolic mmHg · MUAC: ${_muacCm.toStringAsFixed(1)} cm · Hb: ${_hbGdl.toStringAsFixed(1)} g/dL',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: riskColor)),
              const SizedBox(height: 6),
              Text('Model Confidence: $confidencePct%',
                  style:
                      GoogleFonts.poppins(fontSize: 11, color: Colors.black38)),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Conditions
        if (conditions.isNotEmpty) ...[
          _resultSection(
              _t('conditions'),
              conditions
                  .map(
                    (c) => Row(children: [
                      Icon(Icons.circle, size: 6, color: riskColor),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(c,
                              style: GoogleFonts.notoSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: riskColor))),
                    ]),
                  )
                  .toList()),
          const SizedBox(height: 12),
        ],

        // Rationale (explainable)
        if (rationale.isNotEmpty) ...[
          _resultSection(
              _t('rationale'),
              rationale
                  .map(
                    (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.chevron_right,
                                  size: 16, color: Colors.black45),
                              Expanded(
                                  child: Text(r,
                                      style: GoogleFonts.notoSans(
                                          fontSize: 13, height: 1.4))),
                            ])),
                  )
                  .toList()),
          const SizedBox(height: 12),
        ],

        // Recommendations
        if (recommendations.isNotEmpty) ...[
          _resultSection(
              _t('recommendations'),
              recommendations
                  .asMap()
                  .entries
                  .map(
                    (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                    color: riskColor, shape: BoxShape.circle),
                                child: Center(
                                    child: Text('${e.key + 1}',
                                        style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            color: Colors.white))),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(e.value,
                                      style: GoogleFonts.notoSans(
                                          fontSize: 13, height: 1.4))),
                            ])),
                  )
                  .toList()),
          const SizedBox(height: 12),
        ],

        // Referral destination
        if (referralRec.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_t('destination'),
                    style: GoogleFonts.notoSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade700)),
                const SizedBox(height: 4),
                Text(
                    referralRec['destination']?.toString() ??
                        'CHC / District Hospital',
                    style: GoogleFonts.notoSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade800)),
                if (referralRec['urgency'] != null) ...[
                  const SizedBox(height: 4),
                  Text('Urgency: ${referralRec['urgency']}',
                      style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.red.shade600,
                          fontWeight: FontWeight.w600)),
                ],
                if (referralRec['transport'] != null) ...[
                  const SizedBox(height: 4),
                  Text('Transport under: ${referralRec['transport']}',
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.black54)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        ElevatedButton.icon(
          onPressed: _loading ? null : _generateReferral,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.assignment_turned_in),
          label: Text(_t('generate_referral'),
              style: GoogleFonts.notoSans(
                  fontSize: 15, fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFB71C1C),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _step = 0;
            _cdssResult = {};
          }),
          icon: const Icon(Icons.restart_alt),
          label: Text(_t('new_assessment'), style: GoogleFonts.notoSans()),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB71C1C),
            side: const BorderSide(color: Color(0xFFB71C1C)),
            minimumSize: const Size(double.infinity, 48),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  Widget _buildReferralStep() {
    final referralId = _referral['referral_id'] ?? 'REF-XXXX';
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.green.shade400),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 32),
                const SizedBox(height: 10),
                Text('Referral Generated!',
                    style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.green.shade800)),
                const SizedBox(height: 6),
                Text(referralId,
                    style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade700)),
                const SizedBox(height: 12),
                Text(
                  '• Patient: ${_patientNameCtrl.text.isEmpty ? "Patient" : _patientNameCtrl.text}\n'
                  '• Risk Level: ${_cdssResult['risk_level'] ?? "–"}\n'
                  '• Destination: ${_cdssResult['referral_recommendation']?['destination'] ?? "CHC"}\n'
                  '• ANM: ${_workerNameCtrl.text.isEmpty ? "ANM" : _workerNameCtrl.text}',
                  style: GoogleFonts.notoSans(
                      fontSize: 13, height: 1.6, color: Colors.black87),
                ),
                if (_referral['pdf_base64'] != null) ...[
                  const SizedBox(height: 10),
                  Text('PDF slip generated and ready.',
                      style: GoogleFonts.notoSans(
                          fontSize: 12, color: Colors.green.shade600))
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(
                  text:
                      'Referral: $referralId\nPatient: ${_patientNameCtrl.text}\nRisk: ${_cdssResult['risk_level']}\nDest: ${_cdssResult['referral_recommendation']?['destination']}'));
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Referral info copied!')));
            },
            icon: const Icon(Icons.copy),
            label: Text('Copy Referral Info', style: GoogleFonts.notoSans()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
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
              _cdssResult = {};
              _referral = {};
            }),
            icon: const Icon(Icons.add),
            label: Text(_t('new_assessment'), style: GoogleFonts.notoSans()),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB71C1C),
              side: const BorderSide(color: Color(0xFFB71C1C)),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F8),
      appBar: AppBar(
        title: Text(_t('title'),
            style: GoogleFonts.notoSans(fontWeight: FontWeight.w700)),
        backgroundColor: const Color(0xFFB71C1C),
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_step + 1) / 3,
            backgroundColor: Colors.red.shade200,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ),
      body: Stack(
        children: [
          IndexedStack(
            index: _step,
            children: [
              _buildVitalsForm(),
              _buildCDSSResult(),
              _buildReferralStep(),
            ],
          ),
          if (_loading)
            Container(
              color: Colors.black26,
              child: const Center(
                  child: CircularProgressIndicator(color: Colors.red)),
            ),
        ],
      ),
      floatingActionButton: _step == 1
          ? FloatingActionButton.small(
              onPressed: () => setState(() => _step = 0),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFFB71C1C),
              child: const Icon(Icons.arrow_back),
            )
          : null,
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Widget _field(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: GoogleFonts.notoSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87)),
          const SizedBox(height: 6),
          child,
        ]),
      );

  InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.notoSans(color: Colors.black38, fontSize: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        filled: true,
        fillColor: Colors.white,
      );

  Widget _boolTile(
          String label, bool val, Function(bool) onChanged, Color color) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: val ? color.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: val ? color.withOpacity(0.4) : Colors.grey.shade200),
        ),
        child: SwitchListTile(
          title: Text(label, style: GoogleFonts.notoSans(fontSize: 14)),
          value: val,
          activeColor: color,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            onChanged(v);
          },
          dense: true,
        ),
      );

  Widget _sectionHeader(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text,
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.black87)),
      );

  Widget _warningBanner(String msg) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.shade300),
        ),
        child: Row(children: [
          const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
          const SizedBox(width: 6),
          Expanded(
              child: Text(msg,
                  style: GoogleFonts.notoSans(
                      fontSize: 12, color: Colors.orange.shade800))),
        ]),
      );

  Widget _resultSection(String title, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.black54)),
          const SizedBox(height: 6),
          ...children,
        ],
      );
}
