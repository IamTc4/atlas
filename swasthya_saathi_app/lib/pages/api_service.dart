import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

// Import the global variable
import '../pages/sign_in.dart';

class ApiService {
  // Fixed base URL - removed the duplicate path
  static const String baseUrl = 'http://10.10.37.128:8000';

  // Increased timeout duration for audio processing
  static const Duration timeoutDuration = Duration(seconds: 90);

  // Get supported languages
  static Future<List<Map<String, dynamic>>> getLanguages() async {
    try {
      print('Fetching languages from: $baseUrl/api/languages');

      final response = await http.get(
        Uri.parse('$baseUrl/api/v1/friend/languages'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(Duration(seconds: 15));

      print('Languages response status: ${response.statusCode}');
      print('Languages response body: ${response.body}');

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
  //Combined query request
  static Future<Map<String, dynamic>> processCombinedQuery({
    String? text,
    required String languageCode,
    File? imageFile,
    File? audioFile,
  }) async {
    try {
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/process-combined'));

      // Add text if available
      if (text != null && text.isNotEmpty) {
        request.fields['text'] = text;
      }

      request.fields['language'] = languageCode;

      // Add image if available
      if (imageFile != null) {
        request.files.add(await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          contentType: MediaType('image', 'jpeg'),
        ));
      }

      // Add audio if available
      if (audioFile != null) {
        request.files.add(await http.MultipartFile.fromPath(
          'audio',
          audioFile.path,
          contentType: MediaType('audio', 'wav'),
        ));
      }

      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      var jsonResponse = json.decode(responseData);

      return {
        'success': true,
        'analysis': jsonResponse['analysis'],
        'query': jsonResponse['transcribed_text'] ?? text,
      };

    } catch (e) {
      return {
        'success': false,
        'error': 'Failed to process combined query: $e'
      };
    }
  }
  // Process query with image and/or audio
  static Future<Map<String, dynamic>> processQueryEnhanced({
    required String languageCode,
    File? imageFile,
    File? audioFile,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      print('🚀 Enhanced query processing with real-time data');
      print('📍 Location: $city, $state ($district)');
      print('Image file: ${imageFile?.path}');
      print('Audio file: ${audioFile?.path}');

      // Validate input
      if (imageFile == null && audioFile == null) {
        return {
          'success': false,
          'error': 'At least one file (image or audio) must be provided'
        };
      }

      String selectedLanguage = selectedLanguageGlobal;
      print('Using global language: $selectedLanguage');

      // Prepare request body with location info
      Map<String, dynamic> requestBody = {
        'language': selectedLanguage,
        'city': city,
        'state': state,
        'district': district,
      };

      // Process image if provided
      if (imageFile != null) {
        try {
          int fileSize = await imageFile.length();
          if (fileSize > 5 * 1024 * 1024) {
            return {
              'success': false,
              'error': 'Image file too large. Please select an image smaller than 5MB.'
            };
          }

          Uint8List imageBytes = await imageFile.readAsBytes();
          String base64Image = base64Encode(imageBytes);
          String extension = imageFile.path.split('.').last.toLowerCase();
          String mimeType = _getImageMimeType(extension);

          requestBody['image'] = 'data:$mimeType;base64,$base64Image';
          print('Image encoded successfully (${imageBytes.length} bytes)');
        } catch (e) {
          return {
            'success': false,
            'error': 'Failed to process image file: $e'
          };
        }
      }

      // Process audio if provided
      if (audioFile != null) {
        try {
          int fileSize = await audioFile.length();
          if (fileSize > 10 * 1024 * 1024) {
            return {
              'success': false,
              'error': 'Audio file too large. Please select an audio file smaller than 10MB.'
            };
          }

          Uint8List audioBytes = await audioFile.readAsBytes();
          String base64Audio = base64Encode(audioBytes);
          String extension = audioFile.path.split('.').last.toLowerCase();
          String mimeType = _getAudioMimeType(extension);

          requestBody['audio'] = 'data:$mimeType;base64,$base64Audio';
          print('Audio encoded successfully (${audioBytes.length} bytes)');
        } catch (e) {
          return {
            'success': false,
            'error': 'Failed to process audio file: $e'
          };
        }
      }

      print('Sending enhanced request to: $baseUrl/api/process-query-enhanced');

      // Send request with extended timeout for data fetching
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/friend/process-query'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(requestBody),
      ).timeout(Duration(seconds: 120)); // Extended timeout for real-time data

      print('Enhanced response status: ${response.statusCode}');
      print('Enhanced response body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {
          'success': true,
          ...responseData,
        };
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode} - ${response.body}'
        };
      }
    } on SocketException catch (e) {
      print('Network error: $e');
      return {
        'success': false,
        'error': 'Network connection failed. Please check your connection and server status.'
      };
    } on HttpException catch (e) {
      print('HTTP error: $e');
      return {
        'success': false,
        'error': 'HTTP error: $e'
      };
    } on FormatException catch (e) {
      print('JSON parsing error: $e');
      return {
        'success': false,
        'error': 'Invalid response format from server'
      };
    } catch (e) {
      print('Unexpected error: $e');
      if (e.toString().contains('TimeoutException')) {
        return {
          'success': false,
          'error': 'Request timed out. The system is gathering real-time weather and market data - please try again.'
        };
      }
      return {
        'success': false,
        'error': 'Unexpected error: $e'
      };
    }
  }

  // Process text-only queries
  static Future<Map<String, dynamic>> processTextQueryEnhanced({
    required String text,
    String city = 'Mumbai',
    String state = 'Maharashtra',
    String district = 'Pune',
  }) async {
    try {
      String selectedLanguage = selectedLanguageGlobal;
      print('🚀 Enhanced text processing: $text');
      print('📍 Location: $city, $state ($district)');
      print('🌐 Language: $selectedLanguage');

      Map<String, dynamic> requestBody = {
        'language': selectedLanguage,
        'text': text,
        'city': city,
        'state': state,
        'district': district,
      };

      print('Sending enhanced text request to: $baseUrl/api/process-text-enhanced');

      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/friend/process-text'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(requestBody),
      ).timeout(Duration(seconds: 60)); // Longer timeout for data fetching

      print('Enhanced text response status: ${response.statusCode}');
      print('Enhanced text response body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return {
          'success': true,
          ...responseData,
        };
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode} - ${response.body}'
        };
      }
    } on SocketException catch (e) {
      print('Network error: $e');
      return {
        'success': false,
        'error': 'Network connection failed. Please check your connection and server status.'
      };
    } catch (e) {
      print('Error processing enhanced text: $e');
      if (e.toString().contains('TimeoutException')) {
        return {
          'success': false,
          'error': 'Request timed out. The system is gathering real-time data - please try again.'
        };
      }
      return {
        'success': false,
        'error': 'Error processing text: $e'
      };
    }
  }

  // Helper method to get image MIME type
  static String _getImageMimeType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      default:
        return 'image/jpeg'; // default fallback
    }
  }

  // Helper method to get audio MIME type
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
        return 'audio/wav'; // default fallback
    }
  }

  // Test server connection
  static Future<bool> testConnection() async {
    try {
      print('Testing connection to: $baseUrl');

      final response = await http.get(
        Uri.parse('$baseUrl/health'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(Duration(seconds: 10));

      print('Connection test response: ${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      print('Connection test failed: $e');
      return false;
    }
  }

  // Pick image from gallery or camera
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
        print('Image selected: ${file.path}');
        print('Image size: ${await file.length()} bytes');
        return file;
      }
      return null;
    } catch (e) {
      print('Error picking image: $e');
      return null;
    }
  }

  // Pick audio file
  static Future<File?> pickAudio() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.first.path!);
        print('Audio selected: ${file.path}');
        print('Audio size: ${await file.length()} bytes');
        return file;
      }
      return null;
    } catch (e) {
      print('Error picking audio: $e');
      return null;
    }
  }
}