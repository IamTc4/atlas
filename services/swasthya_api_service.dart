// lib/services/swasthya_api_service.dart
// All HTTP calls to the Swasthya Sahayak Flask backend (main.py)
// Backend runs on port 5000 via Flask — update _serverIp to your machine's IP

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class SwasthyaApiService {
  // ─── SERVER CONFIG ────────────────────────────────────────────────────────
  // Change this to your laptop's IP when on the same WiFi
  // Run: ipconfig (Windows) or ifconfig (Mac/Linux) to find your IP
  // static const String _serverIp = '10.10.37.'; // <-- UPDATE THIS
  // static const int _serverPort = 5000; // Flask runs on 5000 in main.py
  static String get baseUrl => 'http://10.10.37.128:8000';

  static const Duration shortTimeout = Duration(seconds: 15);
  static const Duration longTimeout = Duration(seconds: 90);

  // ─── HEALTH CHECK ─────────────────────────────────────────────────────────
  // GET /health
  // Response: { "status": "healthy", "message": "Swasthya Sahayak server running" }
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

  // ─── TEST ─────────────────────────────────────────────────────────────────
  // GET /test
  // Response: { "message": "Server working!", "routes": [...] }
  static Future<Map<String, dynamic>> testServer() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/test'))
          .timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'error': 'Test failed: ${resp.statusCode}'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  // ─── LANGUAGES ────────────────────────────────────────────────────────────
  // GET /api/languages
  // Response: { "languages": [ { "code": "hi", "name": "हिन्दी", "display": "हिन्दी" }, ... ] }
  static Future<List<dynamic>> getSupportedLanguages() async {
    try {
      final resp = await http
          .get(Uri.parse('$baseUrl/api/v1/language/list'))

          .timeout(shortTimeout);
      if (resp.statusCode == 200) {
        final data = json.decode(resp.body);
        return data['languages'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // ─── SCHEMES ──────────────────────────────────────────────────────────────
  // GET /api/schemes?state=Maharashtra&language=hi
  // Response: { "success": true, "schemes": [ { "id", "name", "type", "coverage", "helpline" } ], "count": N }
  static Future<Map<String, dynamic>> getAllSchemes({
    String? state,
    String language = 'en',
  }) async {
    try {
      final queryParams = <String, String>{'language': language};
      if (state != null && state.isNotEmpty) queryParams['state'] = state;

      final uri = Uri.parse('$baseUrl/api/v1/schemes/list')

          .replace(queryParameters: queryParams);
      final resp = await http.get(uri).timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Schemes fetch failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── FACILITIES ───────────────────────────────────────────────────────────
  // GET /api/facilities?city=Mumbai&state=Maharashtra&district=Pune&type=primary
  // Response: { "success": true, "source": "...", "facilities": [...], "location": "..." }
  // Facility types: "emergency", "maternal", "child", "primary", "mental"
  static Future<Map<String, dynamic>> getFacilities({
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
    String facilityType = 'primary',
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/facilities/nearest').replace(

        queryParameters: {
          'city': city,
          'state': state,
          'district': district,
          'type': facilityType,
        },
      );
      final resp = await http.get(uri).timeout(shortTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'facilities': [], 'error': 'Facilities fetch failed'};
    } catch (e) {
      return {'success': false, 'facilities': [], 'error': e.toString()};
    }
  }

  // ─── PROCESS AUDIO QUERY ──────────────────────────────────────────────────
  // POST /api/process-query
  // Request body: {
  //   "language": "Hindi",          ← language name (not code), e.g. "English", "हिन्दी"
  //   "audio": "<base64 WAV data>", ← base64-encoded audio (data URL or raw base64)
  //   "city": "Mumbai",
  //   "state": "Maharashtra",
  //   "district": "Pune"
  // }
  // Response (success): {
  //   "success": true,
  //   "query": "transcribed text",
  //   "language": "hi",
  //   "language_name": "हिन्दी",
  //   "analysis": "AI health navigation response",
  //   "entitlement_summary": { ... }  ← see generateEntitlementSummary for shape
  // }
  static Future<Map<String, dynamic>> processAudioQuery({
    required String audioBase64,
    required String languageName,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/speech/transcribe'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'language': languageName,
              'audio': audioBase64,
              'city': city,
              'state': state,
              'district': district,
            }),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Query failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── PROCESS TEXT QUERY ───────────────────────────────────────────────────
  // POST /api/process-text
  // Request body: {
  //   "language": "Hindi",          ← language name (not code)
  //   "text": "मुझे दवाई चाहिए",
  //   "city": "Mumbai",
  //   "state": "Maharashtra",
  //   "district": "Pune"
  // }
  // Response (success): {
  //   "success": true,
  //   "query": "input text",
  //   "response": "AI health navigation response",
  //   "entitlement_summary": { ... },
  //   "language": "hi",
  //   "language_name": "हिन्दी"
  // }
  static Future<Map<String, dynamic>> processTextQuery({
    required String text,
    required String languageName,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/nlp/parse'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'language': languageName,
              'text': text,
              'city': city,
              'state': state,
              'district': district,
            }),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Text query failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── ENTITLEMENT SUMMARY ──────────────────────────────────────────────────
  // POST /api/entitlement-summary
  // Request body: {
  //   "text": "user query text",
  //   "language": "Hindi",          ← language name (not code)
  //   "city": "Mumbai",
  //   "state": "Maharashtra",
  //   "district": "Pune"
  // }
  // Response: {
  //   "success": true,
  //   "generated_at": "18 April 2026, 02:30 PM",
  //   "language": "hi",
  //   "language_name": "हिन्दी",
  //   "location": "Pune, Maharashtra",
  //   "query_summary": "first 100 chars of query",
  //   "matched_schemes": [
  //     {
  //       "scheme_name": "...",
  //       "coverage": "...",
  //       "eligibility": ["...", "..."],
  //       "steps": ["Step 1: ...", "Step 2: ...", "Step 3: ..."],
  //       "helpline": "14555",
  //       "website": "pmjay.gov.in"
  //     }
  //   ],
  //   "nearest_facilities": [ { "name", "type", "address", "phone", "distance", "services" } ],
  //   "national_helpline": "104",
  //   "abdm_helpline": "1800-11-4477",
  //   "emergency": "108"
  // }
  static Future<Map<String, dynamic>> generateEntitlementSummary({
    required String text,
    required String languageName,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/summary/generate'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'text': text,
              'language': languageName,
              'city': city,
              'state': state,
              'district': district,
            }),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Summary failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── REAL BACKEND ENDPOINTS ─────────────────────────────────────────────
  
  static Future<Map<String, dynamic>> matchSchemes(Map<String, dynamic> profile) async {
    return await getAllSchemes(
      state: profile['state'] ?? 'Maharashtra', 
      language: profile['language'] ?? 'en'
    );
  }

  static Future<Map<String, dynamic>> matchSchemesSemantic(String query) async {
    try {
      final resp = await http.post(
        Uri.parse('$baseUrl/api/v1/schemes/match-semantic'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'query': query}),
      ).timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false};
    } catch (e) {
      return {'success': false};
    }
  }


  static Future<Map<String, dynamic>> nearestFacility({
    required double latitude,
    required double longitude,
    required String language,
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    return await getFacilities(
      state: state,
      district: district,
      facilityType: 'primary',
    );
  }

  static Future<Map<String, dynamic>> generateSummary(Map<String, dynamic> data) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/friend/generate-entitlement-card'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode(data),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Summary failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> assessPatient(Map<String, dynamic> vitals) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/cdss/predict'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode(vitals),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Assessment failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> generateReferral(Map<String, dynamic> referralData) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl/api/v1/summary/generate'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode(referralData),
          )
          .timeout(longTimeout);
      if (resp.statusCode == 200) return json.decode(resp.body);
      return {'success': false, 'error': 'Referral failed: ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> textToSpeech(String text, String language) async {
    return {'audio_base64': 'mock_base64', 'duration_estimate_sec': 2};
  }

  static Future<Map<String, dynamic>> transcribeAudio(dynamic audioFile) async {
    return {'transcript': 'Mock transcription'};
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  /// Decode a base64 string to raw bytes (useful for PDF/audio playback)
  static Uint8List base64ToBytes(String base64String) {
    return base64Decode(base64String);
  }

  /// Language display name → language name string expected by the backend
  static const Map<String, String> languageCodeToName = {
    'en': 'English',
    'hi': 'हिन्दी',
    'mr': 'मराठी',
    'pa': 'ਪੰਜਾਬੀ',
    'kn': 'ಕನ್ನಡ',
    'ta': 'தமிழ்',
    'te': 'తెలుగు',
    'ml': 'മലയാളം',
    'gu': 'ગુજરાતી',
    'bn': 'বাংলা',
    'or': 'ଓଡ଼ିଆ',
    'ur': 'اردو',
  };

  /// Get the language name string to pass to the backend from a code
  static String getLanguageName(String code) {
    return languageCodeToName[code] ?? 'English';
  }
}
