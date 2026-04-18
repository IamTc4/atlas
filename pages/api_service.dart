import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

// Import the global language variable
import '../pages/sign_in.dart';

class ApiService {
  // ─── SERVER CONFIG ────────────────────────────────────────────────────────
  // Flask backend (main.py) runs on port 5000
  // Run: ipconfig (Windows) / ifconfig (Mac/Linux) to find your IP
  // static const String _serverIp = ''; // <-- UPDATE to your IP
  // static const int _serverPort = 5000;
  static String get baseUrl => 'http://10.10.37.128:8000';


  static const Duration shortTimeout = Duration(seconds: 3);
  static const Duration longTimeout = Duration(seconds: 90);

  // ─── HEALTH CHECK ─────────────────────────────────────────────────────────
  // GET /health
  static Future<bool> testConnection() async {
    try {
      print('Testing connection to: $baseUrl/health');
      final response =
          await http.get(Uri.parse('$baseUrl/health')).timeout(shortTimeout);
      print('Connection test response: ${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      print('Connection test failed: $e');
      return false;
    }
  }

  // ─── LANGUAGES ────────────────────────────────────────────────────────────
  // GET /api/languages
  // Response: { "languages": [ { "code": "hi", "name": "हिन्दी", "display": "हिन्दी" } ] }
  static Future<List<Map<String, dynamic>>> getLanguages() async {
    try {
      print('Fetching languages from: $baseUrl/api/v1/language');
      final response = await http.get(
        Uri.parse('$baseUrl/api/v1/language'),

        headers: {'Accept': 'application/json'},
      ).timeout(shortTimeout);
      print('Languages response status: ${response.statusCode}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['languages']);
      }
      throw Exception('Failed to load languages: ${response.statusCode}');
    } catch (e) {
      print('Error fetching languages: $e');
      throw Exception('Error fetching languages: $e');
    }
  }

  // ─── PROCESS AUDIO QUERY ──────────────────────────────────────────────────
  // POST /api/process-query
  // Sends audio as base64 JSON. The backend runs STT → health navigation.
  //
  // Request body: {
  //   "language": "हिन्दी",   ← display name from selectedLanguageGlobal
  //   "audio":    "<base64>", ← WAV encoded as base64 (data URL prefix optional)
  //   "city": "Mumbai", "state": "Maharashtra", "district": "Pune"
  // }
  //
  // Response (success): {
  //   "success": true,
  //   "query": "transcribed text",
  //   "language": "hi",
  //   "language_name": "हिन्दी",
  //   "analysis": "AI health navigation response",
  //   "entitlement_summary": { ... }
  // }
  static Future<Map<String, dynamic>> processQueryEnhanced({
    required String
        languageCode, // kept for signature compatibility (ignored — uses global)
    File?
        imageFile, // kept for signature compatibility (not used by health backend)
    File? audioFile,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
    List<Map<String, dynamic>> history = const [],
  }) async {
    try {
      if (audioFile == null) {
        return {
          'success': false,
          'error': 'Audio file must be provided for voice queries',
        };
      }

      // Validate file size (max 10 MB)
      final int fileSize = await audioFile.length();
      if (fileSize > 10 * 1024 * 1024) {
        return {
          'success': false,
          'error': 'Audio file too large. Please keep it under 10 MB.',
        };
      }

      // Encode audio to base64
      final Uint8List audioBytes = await audioFile.readAsBytes();
      final String base64Audio = base64Encode(audioBytes);
      final String ext = audioFile.path.split('.').last.toLowerCase();
      final String mimeType = _getAudioMimeType(ext);

      // Use the display name (e.g. "हिन्दी") — main.py maps it to a code internally
      final String languageName = selectedLanguageGlobal;

      print(
          '🚀 Health voice query | Language: $languageName | Audio: ${fileSize}B');
      print('📍 Location: $city, $state ($district)');

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/speech/transcribe'),

            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({
              'language': languageName,
              'audio': 'data:$mimeType;base64,$base64Audio',
              'city': city,
              'state': state,
              'district': district,
              'history': history,
            }),
          )
          .timeout(longTimeout);

      print('process-query status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode} — ${response.body}',
        };
      }
    } on SocketException catch (e) {
      print('Network error: $e');
      return {
        'success': false,
        'error':
            'Network connection failed. Please check your connection and server status.',
      };
    } on FormatException catch (e) {
      print('JSON error: $e');
      return {'success': false, 'error': 'Invalid response from server'};
    } catch (e) {
      print('Unexpected error in processQueryEnhanced: $e');
      if (e.toString().contains('TimeoutException')) {
        return {
          'success': false,
          'error': 'Request timed out. Please try again.',
        };
      }
      return {'success': false, 'error': 'Unexpected error: $e'};
    }
  }

  static Future<Map<String, dynamic>> transcribeAudio({
    required File audioFile,
    required String languageName,
  }) async {
    try {
      final int fileSize = await audioFile.length();
      final Uint8List audioBytes = await audioFile.readAsBytes();
      final String base64Audio = base64Encode(audioBytes);
      final String ext = audioFile.path.split('.').last.toLowerCase();
      final String mimeType = _getAudioMimeType(ext);

      print('🎙️ Transcribing audio | Language: $languageName | Size: ${fileSize}B');

      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/speech/transcribe'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'language': languageName,
          'audio': 'data:$mimeType;base64,$base64Audio',
        }),
      ).timeout(longTimeout);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {
          'success': true,
          'transcript': responseData['query'] ?? '',
        };
      } else {
        return {
          'success': false,
          'error': 'Transcription failed: ${response.statusCode}',
        };
      }
    } catch (e) {
      print('❌ Transcription error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── PROCESS TEXT QUERY ───────────────────────────────────────────────────
  // POST /api/process-text
  //
  // Request body: {
  //   "language": "हिन्दी",   ← display name from selectedLanguageGlobal
  //   "text": "मुझे दवाई चाहिए",
  //   "city": "Mumbai", "state": "Maharashtra", "district": "Pune"
  // }
  //
  // Response (success): {
  //   "success": true,
  //   "query": "input text",
  //   "response": "AI health navigation response",
  //   "entitlement_summary": { ... },
  //   "language": "hi",
  //   "language_name": "हिन्दी"
  // }
  static Future<Map<String, dynamic>> processTextQueryEnhanced({
    required String text,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
    List<Map<String, dynamic>> history = const [],
  }) async {
    try {
      final String languageName = selectedLanguageGlobal;
      print('📝 Health text query: $text');
      print('🌐 Language: $languageName | 📍 $city, $state ($district)');

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/nlp/parse'),

            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({
              'language': languageName,
              'text': text,
              'city': city,
              'state': state,
              'district': district,
              'history': history,
            }),
          )
          .timeout(longTimeout);

      print('process-text status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode} — ${response.body}',
        };
      }
    } on SocketException catch (e) {
      print('Network error: $e');
      return {
        'success': false,
        'error':
            'Network connection failed. Please check your connection and server status.',
      };
    } catch (e) {
      print('Error in processTextQueryEnhanced: $e');
      if (e.toString().contains('TimeoutException')) {
        return {
          'success': false,
          'error': 'Request timed out. Please try again.',
        };
      }
      return {'success': false, 'error': 'Error processing text: $e'};
    }
  }

  // ─── ENTITLEMENT SUMMARY ──────────────────────────────────────────────────
  // POST /api/entitlement-summary
  // Generates a structured summary of matched health schemes and facilities.
  //
  // Response shape: see SwasthyaApiService.generateEntitlementSummary docs
  static Future<Map<String, dynamic>> getEntitlementSummary({
    required String text,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      final String languageName = selectedLanguageGlobal;
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/summary/generate'),

            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode({
              'language': languageName,
              'text': text,
              'city': city,
              'state': state,
              'district': district,
            }),
          )
          .timeout(longTimeout);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {'success': true, ...responseData};
      }
      return {
        'success': false,
        'error': 'Summary failed: ${response.statusCode}'
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> generateEntitlementCard({
    required String citizenName,
    required String district,
    required String state,
    required List<Map<String, dynamic>> schemes,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/friend/generate-entitlement-card'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'citizen_name': citizenName,
              'district': district,
              'state': state,
              'schemes': schemes,
            }),
          )
          .timeout(longTimeout);

      if (response.statusCode == 200) {
        return {'success': true, ...json.decode(response.body)};
      }
      return {
        'success': false,
        'error': 'Card generation failed: ${response.statusCode}'
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> getAshaWhatsappLink({
    required String citizenName,
    required String district,
    required String state,
    required String symptoms,
    required List<Map<String, dynamic>> schemes,
    String ashaNumber = '919969416111',
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/friend/asha-whatsapp'),

            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'citizen_name': citizenName,
              'district': district,
              'state': state,
              'symptoms': symptoms,
              'schemes': schemes,
              'asha_number': ashaNumber,
            }),
          )
          .timeout(shortTimeout);

      if (response.statusCode == 200) {
        return {'success': true, ...json.decode(response.body)};
      }
      return {'success': false, 'error': 'WhatsApp link failed'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  static String _getAudioMimeType(String extension) {
    switch (extension) {
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'ogg':
        return 'audio/ogg';
      case 'flac':
        return 'audio/flac';
      default:
        return 'audio/wav';
    }
  }

  // Pick image from gallery or camera (utility — kept for compatibility)
  static Future<File?> pickImage(
      {ImageSource source = ImageSource.gallery}) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        final file = File(pickedFile.path);
        print('Image selected: ${file.path} (${await file.length()} bytes)');
        return file;
      }
      return null;
    } catch (e) {
      print('Error picking image: $e');
      return null;
    }
  }
}
