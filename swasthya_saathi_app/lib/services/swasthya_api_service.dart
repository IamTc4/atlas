// lib/services/swasthya_api_service.dart
// All HTTP calls to the Swasthya Saathi FastAPI backend
// Your laptop (server) IP is set here — friend's laptop just opens the app

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class SwasthyaApiService {
  // ─── SERVER CONFIG ────────────────────────────────────────────────────────
  // Change this to your laptop's IP when on the same WiFi
  // Run: ipconfig (Windows) or ifconfig (Mac/Linux) to find it
  static const String _serverIp = '10.10.37.128'; // <-- UPDATE THIS
  static const int _serverPort = 8000;
  static String get baseUrl => 'http://$_serverIp:$_serverPort';

  static const Duration shortTimeout = Duration(seconds: 15);
  static const Duration longTimeout = Duration(seconds: 90);

  // ─── HEALTH CHECK ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> checkHealth() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'status': 'error', 'code': resp.statusCode};
    } catch (e) {
      return {'status': 'offline', 'error': e.toString()};
    }
  }

  // ─── SPEECH ───────────────────────────────────────────────────────────────

  /// Transcribe audio file → { transcript, language, confidence, duration_sec }
  static Future<Map<String, dynamic>> transcribeAudio(File audioFile) async {
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/v1/speech/transcribe'),
      );
      final ext = audioFile.path.split('.').last;
      req.files.add(await http.MultipartFile.fromPath(
        'audio',
        audioFile.path,
        contentType: MediaType('audio', ext),
      ));
      final streamed = await req.send().timeout(longTimeout);
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) return json.decode(body);
      return {'error': 'STT failed: ${streamed.statusCode}'};
    } catch (e) {
      return {'error': 'STT error: $e'};
    }
  }

  /// Text → speech audio (base64 MP3)
  /// { audio_base64, format, duration_estimate_sec }
  static Future<Map<String, dynamic>> textToSpeech(
      String text, String language) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/speech/tts'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'text': text, 'language': language}),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'TTS failed'};
    } catch (e) {
      return {'error': 'TTS error: $e'};
    }
  }

  // ─── NLP ──────────────────────────────────────────────────────────────────

  /// Parse utterance → { intent, entities, missing_fields, follow_up_question }
  static Future<Map<String, dynamic>> parseText(
      String text, String mode) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/nlp/parse'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'text': text, 'mode': mode}),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'NLP failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── SCHEMES (PS11) ───────────────────────────────────────────────────────

  /// Match citizen → eligible schemes list
  static Future<Map<String, dynamic>> matchSchemes(
      Map<String, dynamic> citizenProfile) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/schemes/match'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(citizenProfile),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Scheme match failed: ${resp.statusCode}'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  /// Full scheme list (for offline caching)
  static Future<List<dynamic>> listSchemes() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/api/v1/schemes/list'))
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return [];
    } catch (e) {
      return [];
    }
  }

  /// Enrollment steps for one scheme
  static Future<Map<String, dynamic>> getSchemeSteps(
      String schemeId, String language) async {
    try {
      final resp = await http
          .get(Uri.parse(
              '$baseUrl/api/v1/schemes/$schemeId/steps?language=$language'))
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {};
    } catch (e) {
      return {};
    }
  }

  // ─── FACILITIES (PS11) ────────────────────────────────────────────────────

  /// Find nearest PHC/CHC from GPS co-ordinates
  static Future<Map<String, dynamic>> nearestFacility({
    required double latitude,
    required double longitude,
    String? facilityType,
    String language = 'hi',
    double radiusKm = 50,
  }) async {
    try {
      final body = {
        'latitude': latitude,
        'longitude': longitude,
        'language': language,
        'radius_km': radiusKm,
        if (facilityType != null) 'facility_type': facilityType,
      };
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/facilities/nearest'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(body),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'facilities': [], 'total_found': 0};
    } catch (e) {
      return {'facilities': [], 'total_found': 0, 'error': e.toString()};
    }
  }

  // ─── CDSS (PS9) ──────────────────────────────────────────────────────────

  /// Assess patient vitals → CDSS result (risk level, referral, rationale)
  static Future<Map<String, dynamic>> assessPatient(
      Map<String, dynamic> vitals) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/cdss/assess'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(vitals),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'CDSS failed: ${resp.statusCode}'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── REFERRAL (PS9) ───────────────────────────────────────────────────────

  /// Generate referral slip PDF (base64)
  static Future<Map<String, dynamic>> generateReferral(
      Map<String, dynamic> referralData) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/referral/generate'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(referralData),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Referral failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── SUMMARY / PDF (PS11) ─────────────────────────────────────────────────

  /// Generate entitlement PDF + WhatsApp text
  static Future<Map<String, dynamic>> generateSummary(
      Map<String, dynamic> summaryData) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/summary/generate'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(summaryData),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Summary failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── ABDM (PS9) ───────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createPatient(
      Map<String, dynamic> patientData) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/abdm/patient/create'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(patientData),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Patient create failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> recordVisit(
      Map<String, dynamic> visitData) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/abdm/visit/record'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(visitData),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Visit record failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── TRANSLATION ─────────────────────────────────────────────────────────

  static Future<String> translateText(
      String text, String from, String to) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/language/translate'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'text': text,
              'source_language': from,
              'target_language': to,
            }),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) {
        return json.decode(resp.body)['translated'] ?? text;
      }
      return text;
    } catch (e) {
      return text;
    }
  }

  // ─── ESCALATION ──────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> triggerEscalation(
      Map<String, dynamic> citizenData, String transcript) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/escalate/trigger'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'citizen_data': citizenData,
              'transcript': transcript,
              'language': 'hi',
            }),
          )
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Escalation failed'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  static Uint8List base64ToPdf(String base64String) {
    return base64Decode(base64String);
  }
}
