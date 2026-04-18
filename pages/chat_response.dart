import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'sign_in.dart';
import 'dart:math' as math;
import 'dart:io';
import 'api_service.dart';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher.dart';
import 'package:telephony/telephony.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'package:open_filex/open_filex.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class ChatResponsePage extends StatefulWidget {
  const ChatResponsePage({super.key});

  @override
  State<ChatResponsePage> createState() => _ChatResponsePageState();
}

class _ChatResponsePageState extends State<ChatResponsePage>
    with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isRecording = false;
  bool _showVoiceModal = false;
  File? _selectedImage;
  File? _audioFile;
  String userCity = 'Mumbai';
  String userState = 'Maharashtra';
  String userDistrict = 'Pune';
  bool isUsingEnhancedMode = true;

  // Enhanced TTS variables
  FlutterTts? _flutterTts;
  bool _isSpeaking = false;
  String _currentSpeakingMessageId = '';
  bool _ttsInitialized = false;

  // Audio recorder
  final AudioRecorder _audioRecorder = AudioRecorder();
  final stt.SpeechToText _speech = stt.SpeechToText();
  String _lastTranscribedWords = '';
  bool _isSpeechInitialized = false;

  // Animation controllers
  AnimationController? _amplifierAnimationController;
  Animation<double>? _amplifierAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize TTS first
    _initTts();
    _initSpeech();

    // Initialize animation controllers
    _amplifierAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _amplifierAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _amplifierAnimationController!,
      curve: Curves.easeInOut,
    ));

    // Add initial welcome message
    _addWelcomeMessage();
  }

  Future<void> _initSpeech() async {
    try {
      _isSpeechInitialized = await _speech.initialize(
        onStatus: (status) {
          print('🎙️ Speech status: $status');
          if (status == 'notListening' && mounted && _isRecording) {
            // If it stopped listening unexpectedly while we think we are recording
            // we don't force stop here as we might be waiting for finalResult
          }
        },
        onError: (errorNotification) {
          print('❌ Speech error: ${errorNotification.errorMsg} - Permanent: ${errorNotification.permanent}');
          if (mounted && _isRecording) {
            // Don't stop immediately on minor errors
          }
        },
      );
      if (mounted) setState(() {});
    } catch (e) {
      print('❌ Speech initialization failed: $e');
      _isSpeechInitialized = false;
    }
  }

  // Enhanced TTS initialization
  Future<void> _initTts() async {
    try {
      _flutterTts = FlutterTts();

      // Wait for TTS to be ready
      await _flutterTts!.awaitSpeakCompletion(true);

      // Enhanced TTS Settings
      await _flutterTts!.setVolume(0.8);
      await _flutterTts!.setSpeechRate(0.45);
      await _flutterTts!.setPitch(1.0);

      // Set language based on selected language
      await _setTtsLanguage();

      // Enhanced TTS event handlers
      _flutterTts!.setStartHandler(() {
        if (mounted) {
          setState(() {
            _isSpeaking = true;
          });
        }
        print('🔊 TTS Started speaking');
      });

      _flutterTts!.setCompletionHandler(() {
        if (mounted) {
          setState(() {
            _isSpeaking = false;
            _currentSpeakingMessageId = '';
          });
        }
        print('✅ TTS Completed speaking');
      });

      _flutterTts!.setProgressHandler(
          (String text, int startOffset, int endOffset, String word) {
        print('🗣️ TTS Progress: $word');
      });

      _flutterTts!.setErrorHandler((msg) {
        if (mounted) {
          setState(() {
            _isSpeaking = false;
            _currentSpeakingMessageId = '';
          });
        }
        print('❌ TTS Error: $msg');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Voice playback error. Please try again.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      });

      _ttsInitialized = true;
      print('✅ TTS initialized successfully');
    } catch (e) {
      print('❌ TTS initialization error: $e');
      _ttsInitialized = false;
    }
  }

  // Enhanced language setting with better error handling
  Future<void> _setTtsLanguage() async {
    try {
      if (!_ttsInitialized || _flutterTts == null) {
        print('⚠️ TTS not initialized, skipping language setting');
        return;
      }

      // Enhanced language mapping for TTS
      Map<String, String> ttsLanguageCodes = {
        'English': 'en-US',
        'हिन्दी': 'hi-IN',
        'मराठी': 'mr-IN',
        'ਪੰਜਾਬੀ': 'pa-IN',
        'ಕನ್ನಡ': 'kn-IN',
        'தமிழ்': 'ta-IN',
        'తెలుగు': 'te-IN',
        'മലയാളം': 'ml-IN',
        'ગુજરાતી': 'gu-IN',
        'বাংলা': 'bn-IN',
        'ଓଡ଼ିଆ': 'or-IN',
        'اردو': 'ur-PK',
      };

      String languageCode = ttsLanguageCodes[selectedLanguageGlobal] ?? 'en-US';

      // Check if language is available
      List<dynamic> languages = await _flutterTts!.getLanguages;
      print('📋 Available TTS languages: $languages');

      bool isLanguageAvailable = languages.any((lang) => lang
          .toString()
          .toLowerCase()
          .contains(languageCode.split('-')[0].toLowerCase()));

      if (isLanguageAvailable) {
        await _flutterTts!.setLanguage(languageCode);
        print(
            '✅ TTS Language set to: $languageCode for $selectedLanguageGlobal');
      } else {
        await _flutterTts!.setLanguage('en-US');
        print('⚠️ Language $languageCode not available, falling back to en-US');

        if (mounted && selectedLanguageGlobal != 'English') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Voice for $selectedLanguageGlobal not available. Using English voice.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error setting TTS language: $e');
      try {
        await _flutterTts!.setLanguage('en-US');
      } catch (fallbackError) {
        print('❌ Fallback language setting failed: $fallbackError');
      }
    }
  }

  // Enhanced speak method with better error handling
  Future<void> _speak(String text, String messageId) async {
    try {
      if (!_ttsInitialized || _flutterTts == null) {
        print('⚠️ TTS not initialized, attempting to reinitialize...');
        await _initTts();
        if (!_ttsInitialized) {
          _showTtsError('Voice feature not available');
          return;
        }
      }

      // Stop any ongoing speech
      if (_isSpeaking) {
        await _flutterTts!.stop();
        await Future.delayed(Duration(milliseconds: 100));
      }

      // Clean text for better speech
      String cleanedText = _cleanTextForSpeech(text);

      if (cleanedText.trim().isEmpty) {
        print('⚠️ Empty text, skipping TTS');
        return;
      }

      setState(() {
        _currentSpeakingMessageId = messageId;
      });

      // Ensure correct language is set
      await _setTtsLanguage();

      // Add delay to ensure TTS is ready
      await Future.delayed(Duration(milliseconds: 200));

      print(
          '🔊 Speaking: ${cleanedText.substring(0, math.min(50, cleanedText.length))}...');

      // Start speaking
      var result = await _flutterTts!.speak(cleanedText);

      if (result == 0) {
        print('❌ TTS speak returned error code 0');
        _showTtsError('Failed to start voice playback');
      }
    } catch (e) {
      print('❌ Error in speak method: $e');
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _currentSpeakingMessageId = '';
        });
      }
      _showTtsError('Voice playback failed');
    }
  }

  // Clean text for better speech synthesis
  String _cleanTextForSpeech(String text) {
    String cleaned = text
        .replaceAll(RegExp(r'[*_~`]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'\.{2,}'), '.')
        .trim();

    return cleaned;
  }

  // Show TTS error to user
  void _showTtsError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // Enhanced stop TTS method
  Future<void> _stopTts() async {
    try {
      if (_flutterTts != null && _isSpeaking) {
        await _flutterTts!.stop();
        if (mounted) {
          setState(() {
            _isSpeaking = false;
            _currentSpeakingMessageId = '';
          });
        }
        print('🔇 TTS stopped');
      }
    } catch (e) {
      print('❌ Error stopping TTS: $e');
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _currentSpeakingMessageId = '';
        });
      }
    }
  }

  Future<void> _generateEntitlementCard(ChatMessage message) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Generating your entitlement card...'),
          backgroundColor: Colors.orange),
    );

    // Extract schemes from last entitlement_summary if available
    // For demo, pass a minimal scheme list
    final schemes = [
      {
        'name': 'Ayushman Bharat PM-JAY',
        'coverage': '₹5 lakh/year',
        'helpline': '14555'
      },
      {
        'name': 'Free Drugs Initiative',
        'coverage': 'Free medicines at PHC/CHC',
        'helpline': '104'
      },
    ];

    final result = await ApiService.generateEntitlementCard(
      citizenName: 'Citizen',
      district: userDistrict,
      state: userState,
      schemes: schemes,
    );

    if (result['success'] == true) {
      final Uint8List pdfBytes = base64Decode(result['pdf_base64']);

      // Save and open the PDF
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/entitlement_card.pdf');
      await file.writeAsBytes(pdfBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Card ready! Saved to ${file.path}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
        // Open PDF using open_filex (handles FileProvider on Android)
        await OpenFilex.open(file.path);
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: ${result['error']}'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _sendToAshaWorker(ChatMessage message) async {
    final schemes = [
      {'name': 'Ayushman Bharat PM-JAY', 'coverage': '₹5 lakh/year'},
      {'name': 'Free Drugs Initiative', 'coverage': 'Free medicines'},
    ];

    final result = await ApiService.getAshaWhatsappLink(
      citizenName: 'Citizen',
      district: userDistrict,
      state: userState,
      symptoms:
          message.message.substring(0, message.message.length.clamp(0, 80)),
      schemes: schemes,
    );

    if (result['success'] == true) {
      final Uri waUri = Uri.parse(result['whatsapp_url']);
      if (await canLaunchUrl(waUri)) {
        await launchUrl(waUri, mode: LaunchMode.externalApplication);
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: ${result['error']}'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  void _addWelcomeMessage() {
    final Map<String, String> welcomeMessages = {
      'English':
          'Hello! I am Swasthya Sahayak, your health navigator. Tell me your health concern or ask about government health schemes — I will guide you.',
      'हिन्दी':
          'नमस्ते! मैं स्वास्थ्य सहायक हूं। अपनी स्वास्थ्य समस्या बताएं या सरकारी योजनाओं के बारे में पूछें — मैं आपकी मदद करूंगा।',
      'ਪੰਜਾਬੀ':
          'ਸਤ ਸ੍ਰੀ ਅਕਾਲ! ਮੈਂ ਸਵਾਸਥਯ ਸਹਾਇਕ ਹਾਂ। ਆਪਣੀ ਸਿਹਤ ਸਮੱਸਿਆ ਦੱਸੋ ਜਾਂ ਸਰਕਾਰੀ ਯੋਜਨਾਵਾਂ ਬਾਰੇ ਪੁੱਛੋ।',
      'मराठी':
          'नमस्कार! मी स्वास्थ्य सहायक आहे। तुमची आरोग्य समस्या सांगा किंवा सरकारी आरोग्य योजनांबद्दल विचारा।',
      'ગુજરાતી':
          'નમસ્તે! હું સ્વાસ્થ્ય સહાયક છું. તમારી સ્વાસ્થ્ય સમસ્યા જણાવો અથવા સરકારી આરોગ્ય યોજનાઓ વિશે પૂછો।',
      'தமிழ்':
          'வணக்கம்! நான் சுகாதார சகாயக். உங்கள் உடல்நல கவலையை சொல்லுங்கள் அல்லது அரசு சுகாதார திட்டங்களைப் பற்றி கேளுங்கள்.',
      'తెలుగు':
          'నమస్కారం! నేను స్వాస్థ్య సహాయక్. మీ ఆరోగ్య సమస్యను చెప్పండి లేదా ప్రభుత్వ ఆరోగ్య పథకాల గురించి అడగండి.',
      'ಕನ್ನಡ':
          'ನಮಸ್ಕಾರ! ನಾನು ಸ್ವಾಸ್ಥ್ಯ ಸಹಾಯಕ. ನಿಮ್ಮ ಆರೋಗ್ಯ ಸಮಸ್ಯೆಯನ್ನು ಹೇಳಿ ಅಥವಾ ಸರ್ಕಾರಿ ಆರೋಗ್ಯ ಯೋಜನೆಗಳ ಬಗ್ಗೆ ಕೇಳಿ.',
      'മലയാളം':
          'നമസ്കാരം! ഞാൻ സ്വാസ്ഥ്യ സഹായക്. നിങ്ങളുടെ ആരോഗ്യ പ്രശ്നം പറയൂ അല്ലെങ്കിൽ സർക്കാർ ആരോഗ്യ പദ്ധതികളെ കുറിച്ച് ചോദിക്കൂ.',
      'বাংলা':
          'নমস্কার! আমি স্বাস্থ্য সহায়ক। আপনার স্বাস্থ্য সমস্যা বলুন অথবা সরকারি স্বাস্থ্য প্রকল্প সম্পর্কে জিজ্ঞেস করুন।',
      'اردو':
          'السلام علیکم! میں صحت مددگار ہوں۔ اپنی صحت کی پریشانی بتائیں یا سرکاری صحت اسکیموں کے بارے میں پوچھیں۔',
      'ଓଡ଼ିଆ':
          'ନମସ୍କାର! ମୁଁ ସ୍ୱାସ୍ଥ୍ୟ ସହାୟକ। ଆପଣଙ୍କ ସ୍ୱାସ୍ଥ୍ୟ ସମସ୍ୟା କୁହନ୍ତୁ ବା ସରକାରୀ ସ୍ୱାସ୍ଥ୍ୟ ଯୋଜନା ବିଷୟରେ ପ୍ରଶ୍ନ କରନ୍ତୁ।',
    };

    String welcomeText =
        welcomeMessages[selectedLanguageGlobal] ?? welcomeMessages['English']!;

    String messageId = 'welcome_${DateTime.now().millisecondsSinceEpoch}';

    setState(() {
      _messages.add(ChatMessage(
        message: welcomeText,
        isUser: false,
        timestamp: DateTime.now(),
        id: messageId,
      ));
    });

    // Auto-play welcome message after a delay
    Future.delayed(Duration(milliseconds: 1500), () {
      _speak(welcomeText, messageId);
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _amplifierAnimationController?.dispose();
    _audioRecorder.dispose();

    // Enhanced TTS cleanup
    if (_flutterTts != null) {
      _flutterTts!.stop();
      _flutterTts = null;
    }

    super.dispose();
  }

  void _triggerHaptic() {
    HapticFeedback.lightImpact();
  }

  Future<void> _processFileQueryEnhanced() async {
    try {
      // 1. Handle Voice/Audio Transcription
      if (_lastTranscribedWords.isNotEmpty) {
        final String transcript = _lastTranscribedWords;
        _lastTranscribedWords = ''; // Reset for next time

        // Add transcribed text as user message if not already added by _sendCombinedMessage
        // Note: _sendCombinedMessage already adds a bubble with "Audio recording", 
        // but we want to show the actual text too.
        setState(() {
          _messages.add(ChatMessage(
            message: "I heard: \"$transcript\"",
            isUser: false,
            timestamp: DateTime.now(),
            id: 'transcript_${DateTime.now().millisecondsSinceEpoch}',
            isEnhanced: true,
          ));
        });
        _scrollToBottom();

        // Clear audio file and process as text
        _audioFile = null;
        await _processTextMessageEnhanced(transcript);
        return;
      } else if (_audioFile != null) {
        // Audio was recorded but no text was transcribed locally
        _addErrorMessage('I could not recognize any speech in your recording. Please try speaking louder or more clearly.');
        setState(() {
          _audioFile = null;
        });
        return;
      }

      // 2. Handle Image-only query (if still applicable)
      if (_selectedImage != null) {
        setState(() {
          _messages.add(ChatMessage(
            message: "Analyzing the image for you...",
            isUser: false,
            timestamp: DateTime.now(),
            isLoading: true,
            id: 'loading_${DateTime.now().millisecondsSinceEpoch}',
          ));
        });
        _scrollToBottom();

        // Call enhanced API for image
        final response = await ApiService.processQueryEnhanced(
          languageCode: selectedLanguageGlobal,
          imageFile: _selectedImage,
          city: userCity,
          state: userState,
          district: userDistrict,
          history: _getHistoryJson(),
        );

        // Remove loading message
        _removeLoadingIfAny();

        if (response['success'] == true) {
          String responseText = response['analysis'] ?? 'Image analyzed successfully.';
          _addBotMessage(responseText);
        } else {
          _addErrorMessage(response['error'] ?? 'Image analysis failed.');
        }

        setState(() {
          _selectedImage = null;
        });
      } else if (_selectedImage == null && _audioFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an image or record audio first')),
        );
      }
    } catch (e) {
      print('Error in _processFileQueryEnhanced: $e');
      _removeLoadingIfAny();
      _addErrorMessage('Sorry, there was a problem processing your request.');
    }
  }

  void _removeLoadingIfAny() {
    if (_messages.isNotEmpty && _messages.last.isLoading) {
      setState(() {
        _messages.removeLast();
      });
    }
  }

  void _addBotMessage(String text) {
    bool isEmergency = text.contains("[EMERGENCY]");
    String cleanText = isEmergency ? text.replaceAll("[EMERGENCY]", "").trim() : text;
    String messageId = 'bot_${DateTime.now().millisecondsSinceEpoch}';

    setState(() {
      _messages.add(ChatMessage(
        message: cleanText,
        isUser: false,
        timestamp: DateTime.now(),
        id: messageId,
        isEnhanced: true,
        isEmergency: isEmergency,
      ));
    });
    _scrollToBottom();
    _speak(cleanText, messageId);
  }

  void _addErrorMessage(String error) {
    setState(() {
      _messages.add(ChatMessage(
        message: error,
        isUser: false,
        timestamp: DateTime.now(),
        isError: true,
        id: 'error_${DateTime.now().millisecondsSinceEpoch}',
      ));
    });
    _scrollToBottom();
  }

  Future<bool> _isOnline() async {
    return await ApiService.testConnection();
  }

  Future<void> _trySendSmsFallback(String query) async {
    if (await _isOnline()) return;

    // Build SMS body locally with hardcoded schemes for reliable offline demo
    final schemes = [
      {'name': 'Ayushman Bharat PM-JAY', 'helpline': '14555'},
      {'name': 'Free Drugs Initiative', 'helpline': '104'},
    ];

    final StringBuffer smsBody = StringBuffer();
    smsBody.writeln('Swasthya Sahayak - Scheme Eligibility');
    smsBody.writeln('$userDistrict, $userState');
    smsBody.writeln('Eligible schemes:');
    for (final s in schemes) {
      smsBody.writeln('- ${s['name']}: Call ${s['helpline']}');
    }
    smsBody.writeln('Health: 104 | Emergency: 108');

    // Hardcoded demo number — for PS11 offline demo
    const String phone = '+919969416111';

    // Call native Android SmsManager directly — no dialog, no internet needed
    const platform = MethodChannel('com.example.swasthi/sms');
    try {
      final result = await platform.invokeMethod('sendSms', {
        'phone': phone,
        'message': smsBody.toString(),
      });
      print('Native SMS result: $result');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ SMS sent automatically!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on PlatformException catch (e) {
      print('Native SMS error: ${e.code} — ${e.message}');
      // Fallback: open native SMS app
      final Uri smsUri = Uri(
        scheme: 'sms',
        path: phone,
        queryParameters: {'body': smsBody.toString()},
      );
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      print('Unexpected SMS error: $e');
    }
  }

  // Method for handling text messages
  Future<void> _processTextMessageEnhanced(String messageText) async {
    print("DEBUG: Processing text message: $messageText");
    // ── Offline SMS fallback ──
    if (!await _isOnline()) {
      await _trySendSmsFallback(messageText);
      setState(() {
        _messages.add(ChatMessage(
          message: 'You are offline. We\'ve sent your scheme info via SMS.',
          isUser: false,
          timestamp: DateTime.now(),
          id: 'offline_${DateTime.now().millisecondsSinceEpoch}',
        ));
      });
      return; // Don't attempt the API call
    }

    try {
      // Show loading message
      setState(() {
        _messages.add(ChatMessage(
          message: "Finding relevant health schemes and guidance for you...",
          isUser: false,
          timestamp: DateTime.now(),
          isLoading: true,
          id: 'loading_${DateTime.now().millisecondsSinceEpoch}',
        ));
      });
      _scrollToBottom();

      // Prepare history
      List<Map<String, dynamic>> history = _getHistoryJson();

      // Use enhanced API call
      final response = isUsingEnhancedMode
          ? await ApiService.processTextQueryEnhanced(
              text: messageText,
              city: userCity,
              state: userState,
              district: userDistrict,
              history: history,
            )
          : await ApiService.processTextQueryEnhanced(
              text: messageText,
              history: history,
            );

      // Remove loading message
      setState(() {
        if (_messages.isNotEmpty && _messages.last.isLoading) {
          _messages.removeLast();
        }
      });

      if (response['success'] == true) {
        // 'response' is the health navigation AI response for text queries
        String responseText =
            response['response'] ?? 'Query processed successfully.';
        bool isEmergency = responseText.contains("[EMERGENCY]");
        if (isEmergency) {
          responseText = responseText.replaceAll("[EMERGENCY]", "").trim();
        }
        String messageId = 'bot_${DateTime.now().millisecondsSinceEpoch}';

        setState(() {
          _messages.add(ChatMessage(
            message: responseText,
            isUser: false,
            timestamp: DateTime.now(),
            id: messageId,
            isEnhanced: isUsingEnhancedMode,
            isEmergency: isEmergency,
          ));
        });
        _scrollToBottom();

        // Auto-play TTS for bot response
        Future.delayed(const Duration(milliseconds: 500), () {
          _speak(responseText, messageId);
        });
      } else {
        // Show error message in chat
        setState(() {
          _messages.add(ChatMessage(
            message: response['error'] ??
                'Sorry, I could not process your message. Please try again.',
            isUser: false,
            timestamp: DateTime.now(),
            isError: true,
            id: 'error_${DateTime.now().millisecondsSinceEpoch}',
          ));
        });
        _scrollToBottom();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['error'] ?? 'Processing failed'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      print('Error in _processTextMessageEnhanced: $e');

      // Remove loading message if error occurs
      if (_messages.isNotEmpty && _messages.last.isLoading) {
        setState(() {
          _messages.removeLast();
        });
      }

      setState(() {
        _messages.add(ChatMessage(
          message:
              'Sorry, there was a connection problem. Please check your internet and try again.',
          isUser: false,
          timestamp: DateTime.now(),
          isError: true,
          id: 'error_${DateTime.now().millisecondsSinceEpoch}',
        ));
      });
      _scrollToBottom();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: Please check your connection'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  // Helper to get history in Groq format
  List<Map<String, dynamic>> _getHistoryJson() {
    return _messages
        .where((m) => !m.isLoading && !m.isError)
        .map((m) => {
              "role": m.isUser ? "user" : "assistant",
              "content": m.message,
            })
        .toList();
  }

  Future<void> _pickImage() async {
    final File? image = await ApiService.pickImage();
    if (image != null) {
      setState(() {
        _selectedImage = image;
      });
      await _processFileQueryEnhanced();
    }
  }

  // Fixed _sendMessage method for text only
  void _sendMessage() {
    if (_messageController.text.trim().isNotEmpty) {
      final String messageText = _messageController.text.trim();

      setState(() {
        _messages.add(ChatMessage(
          message: messageText,
          isUser: true,
          timestamp: DateTime.now(),
        ));
      });

      _messageController.clear();
      _scrollToBottom();
      _triggerHaptic();

      // Use enhanced processing
      _processTextMessageEnhanced(messageText);
    }
  }

  Future<void> _startRecording() async {
    try {
      if (!_isSpeechInitialized) {
        await _initSpeech();
      }

      if (_isSpeechInitialized) {
        setState(() {
          _isRecording = true;
          _lastTranscribedWords = '';
        });
        _amplifierAnimationController?.repeat();

        // Get available locales to match the best one
        var locales = await _speech.locales();
        String targetLocale = _getSpeechLocale();
        
        // Try to find an exact match or a partial match in the device locales
        String? matchedLocaleId;
        try {
          matchedLocaleId = locales
              .firstWhere(
                (locale) => locale.localeId.toLowerCase().startsWith(targetLocale.split('-')[0].toLowerCase()),
                orElse: () => locales.firstWhere((l) => l.localeId == 'en-US', orElse: () => locales.first),
              )
              .localeId;
        } catch (e) {
          matchedLocaleId = targetLocale;
        }

        print('🎙️ Starting listener with locale: $matchedLocaleId');

        // Start local STT
        await _speech.listen(
          onResult: (result) {
            print('🎙️ STT Result: "${result.recognizedWords}" | Final: ${result.finalResult}');
            setState(() {
              _lastTranscribedWords = result.recognizedWords;
            });
          },
          localeId: matchedLocaleId,
          listenFor: const Duration(seconds: 40),
          pauseFor: const Duration(seconds: 10),
          partialResults: true,
          listenMode: stt.ListenMode.dictation,
          cancelOnError: false,
        );

        // Also start recording audio file as backup/image combo
        final Directory tempDir = await getTemporaryDirectory();
        final String filePath = '${tempDir.path}/recording_${DateTime.now().millisecondsSinceEpoch}.wav';
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.wav),
          path: filePath,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Listening... Speak clearly', style: GoogleFonts.poppins()),
            duration: const Duration(seconds: 2),
            backgroundColor: const Color(0xFFE67E22),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speech recognition not available')),
        );
      }
    } catch (e) {
      print('Recording error: $e');
    }
  }

  String _getSpeechLocale() {
    Map<String, String> localeMap = {
      'English': 'en-US',
      'हिन्दी': 'hi-IN',
      'मराठी': 'mr-IN',
      'ਪੰਜਾਬੀ': 'pa-IN',
      'ಕನ್ನಡ': 'kn-IN',
      'தமிழ்': 'ta-IN',
      'తెలుగు': 'te-IN',
      'മലയാളം': 'ml-IN',
      'ગુજરાતી': 'gu-IN',
      'বাংলা': 'bn-IN',
      'ଓଡ଼ିଆ': 'or-IN',
      'اردو': 'ur-PK',
    };
    return localeMap[selectedLanguageGlobal] ?? 'en-US';
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;

    try {
      setState(() {
        _isRecording = false;
      });
      _amplifierAnimationController?.stop();
      _amplifierAnimationController?.reset();

      // Stop local STT
      await _speech.stop();

      // Stop audio recording
      final String? path = await _audioRecorder.stop();

      if (path != null) {
        final File audioFile = File(path);
        setState(() {
          _audioFile = audioFile;
          _showVoiceModal = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Transcription complete. Tap send to process.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('❌ Error stopping recording: $e');
      setState(() {
        _isRecording = false;
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _toggleEnhancedMode() {
    setState(() {
      isUsingEnhancedMode = !isUsingEnhancedMode;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isUsingEnhancedMode
              ? 'Enhanced mode ON: Health scheme matching active'
              : 'Enhanced mode OFF: Using standard processing',
        ),
        backgroundColor: isUsingEnhancedMode ? Colors.green : Colors.orange,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _updateUserLocation(String city, String state, String district) {
    setState(() {
      userCity = city;
      userState = state;
      userDistrict = district;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'Location updated: $city, $state — health facilities will be shown for this area'),
        backgroundColor: Colors.blue,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // Location dialog method
  void _showLocationDialog() {
    final TextEditingController cityController =
        TextEditingController(text: userCity);
    final TextEditingController stateController =
        TextEditingController(text: userState);
    final TextEditingController districtController =
        TextEditingController(text: userDistrict);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Set Your Location',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: cityController,
              decoration: InputDecoration(
                labelText: 'City',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 12),
            TextField(
              controller: stateController,
              decoration: InputDecoration(
                labelText: 'State',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 12),
            TextField(
              controller: districtController,
              decoration: const InputDecoration(
                labelText: 'District (for nearby facilities)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _updateUserLocation(
                cityController.text.trim(),
                stateController.text.trim(),
                districtController.text.trim(),
              );
              Navigator.pop(context);
            },
            child: Text('Update'),
          ),
        ],
      ),
    );
  }

  void _toggleVoiceModal() {
    _triggerHaptic();
    setState(() {
      _showVoiceModal = !_showVoiceModal;
    });

    if (!_showVoiceModal && _isRecording) {
      _stopRecording();
    }
  }

  Future<void> _handleImageSelection() async {
    final File? image = await ApiService.pickImage();
    if (image != null) {
      setState(() {
        _selectedImage = image;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Image selected. Add audio or text message, then tap send.',
            style: GoogleFonts.poppins(),
          ),
          duration: const Duration(seconds: 3),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _clearSelectedFiles() {
    setState(() {
      _selectedImage = null;
      _audioFile = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Files cleared')),
    );
  }

  void _sendCombinedMessage() {
    final bool hasImage = _selectedImage != null;
    final bool hasAudio = _audioFile != null;
    final bool hasText = _messageController.text.trim().isNotEmpty;

    if (!hasImage && !hasAudio && !hasText) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a message, image, or audio')),
      );
      return;
    }

    // Create a combined message description
    String messageDescription = '';
    if (hasText) {
      messageDescription = _messageController.text.trim();
    } else {
      List<String> parts = [];
      if (hasImage) parts.add('📷 Image');
      if (hasAudio) parts.add('🎤 Audio recording');
      messageDescription = parts.join(' + ');
    }

    // Add the combined message to chat
    setState(() {
      _messages.add(ChatMessage(
        message: messageDescription,
        isUser: true,
        timestamp: DateTime.now(),
        imageFile: _selectedImage,
        audioFile: _audioFile,
      ));
    });

    _scrollToBottom();
    _triggerHaptic();

    // Route to correct processing method based on content
    if (hasImage || hasAudio) {
      _processFileQueryEnhanced();
    } else {
      _processTextMessageEnhanced(_messageController.text.trim());
    }

    // Clear inputs immediately
    _messageController.clear();
    setState(() {
      _selectedImage = null;
      _audioFile = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // Enhanced Header
                _buildEnhancedHeader(),

                // Chat Messages
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      return _buildEnhancedMessageBubble(message);
                    },
                  ),
                ),

                // Enhanced Message Input Section
                Container(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      // File selection indicators
                      if (_selectedImage != null || _audioFile != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 16),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: Row(
                            children: [
                              if (_selectedImage != null)
                                Row(
                                  children: [
                                    Icon(Icons.image,
                                        color: Colors.green[700], size: 16),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Image selected',
                                      style: GoogleFonts.poppins(fontSize: 12),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                ),
                              if (_audioFile != null)
                                Row(
                                  children: [
                                    Icon(Icons.mic,
                                        color: Colors.blue[700], size: 16),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Audio recorded',
                                      style: GoogleFonts.poppins(fontSize: 12),
                                    ),
                                  ],
                                ),
                              const Spacer(),
                              GestureDetector(
                                onTap: _clearSelectedFiles,
                                child: Icon(Icons.clear,
                                    color: Colors.red, size: 16),
                              ),
                            ],
                          ),
                        ),

                      Row(
                        children: [
                          // Image Upload Button
                          GestureDetector(
                            onTap: _handleImageSelection,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: _selectedImage != null
                                    ? Colors.green[200]
                                    : Colors.grey[200],
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Icon(
                                Icons.image,
                                color: _selectedImage != null
                                    ? Colors.green[700]
                                    : const Color(0xFFE67E22),
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(25),
                                border: Border.all(
                                  color: Colors.grey[300]!,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _messageController,
                                      maxLines: null,
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        color: Colors.black87,
                                      ),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Write Your Message (optional)',
                                        hintStyle: GoogleFonts.poppins(
                                          fontSize: 16,
                                          color: Colors.black54,
                                        ),
                                        border: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 16,
                                        ),
                                      ),
                                      onSubmitted: (_) =>
                                          _sendCombinedMessage(),
                                    ),
                                  ),
                                  // Mic Button
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8.0),
                                    child: GestureDetector(
                                      onTap: _toggleVoiceModal,
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: _audioFile != null
                                              ? Colors.blue.withOpacity(0.1)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                        child: Icon(
                                          _audioFile != null
                                              ? Icons.mic
                                              : Icons.mic_none,
                                          color: _audioFile != null
                                              ? Colors.blue[700]
                                              : Colors.grey[600],
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: _sendCombinedMessage,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: (_selectedImage != null ||
                                        _audioFile != null ||
                                        _messageController.text.isNotEmpty)
                                    ? const Color(0xFFE67E22)
                                    : Colors.grey[300],
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Icon(
                                Icons.send,
                                color: (_selectedImage != null ||
                                        _audioFile != null ||
                                        _messageController.text.isNotEmpty)
                                    ? Colors.white
                                    : Colors.grey[500],
                                size: 24,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Voice Recording Modal
          if (_showVoiceModal)
            GestureDetector(
              onTap: () {
                if (!_isRecording) {
                  _toggleVoiceModal();
                }
              },
              child: Container(
                color: Colors.black.withOpacity(0.5),
                child: Center(
                  child: GestureDetector(
                    onTap: () {}, // Prevent closing when tapping modal content
                    child: Container(
                      margin: EdgeInsets.symmetric(horizontal: 32),
                      padding: EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2C3E2D),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Title
                          Text(
                            _audioFile != null
                                ? 'Audio Recorded!'
                                : 'Voice Recording',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Voice Amplifier Animation
                          _buildVoiceAmplifier(),

                          const SizedBox(height: 24),

                          // Record Button
                          GestureDetector(
                            onTap:
                                _isRecording ? _stopRecording : _startRecording,
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: _isRecording
                                    ? Colors.red
                                    : _audioFile != null
                                        ? Colors.green
                                        : Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Icon(
                                _isRecording
                                    ? Icons.stop
                                    : _audioFile != null
                                        ? Icons.check
                                        : Icons.mic,
                                color: _isRecording || _audioFile != null
                                    ? Colors.white
                                    : const Color(0xFF2C3E2D),
                                size: 40,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Recording status
                          Text(
                            _isRecording
                                ? 'Recording... Tap to stop'
                                : _audioFile != null
                                    ? 'Ready to send'
                                    : 'Tap to start recording',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Action buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_audioFile != null && !_isRecording)
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _audioFile = null;
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text('Recording cleared')),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      'Clear',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              if (_audioFile != null && !_isRecording)
                                const SizedBox(width: 16),
                              GestureDetector(
                                onTap: _toggleVoiceModal,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.3),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    'Close',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Enhanced header with toggle and location settings
  Widget _buildEnhancedHeader() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Back Button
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
                  child: const Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              // Title with language and enhanced mode indicator
              Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Swasthya Sahayak',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                      if (isUsingEnhancedMode) ...[
                        SizedBox(width: 8),
                        Container(
                          padding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'LIVE',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    selectedLanguageGlobal,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              // Settings menu
              PopupMenuButton<String>(
                icon: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage("assets/logo4.png"),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'toggle_enhanced':
                      _toggleEnhancedMode();
                      break;
                    case 'location':
                      _showLocationDialog();
                      break;
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'toggle_enhanced',
                    child: Row(
                      children: [
                        Icon(
                          isUsingEnhancedMode
                              ? Icons.toggle_on
                              : Icons.toggle_off,
                          color:
                              isUsingEnhancedMode ? Colors.green : Colors.grey,
                        ),
                        SizedBox(width: 8),
                        Text(
                          isUsingEnhancedMode
                              ? 'Enhanced Mode ON'
                              : 'Enhanced Mode OFF',
                          style: GoogleFonts.poppins(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'location',
                    child: Row(
                      children: [
                        Icon(Icons.location_on, color: Colors.blue),
                        SizedBox(width: 8),
                        Text(
                          'Set Location',
                          style: GoogleFonts.poppins(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Enhanced mode info bar
          if (isUsingEnhancedMode)
            Container(
              margin: EdgeInsets.only(top: 12),
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green[200]!),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.health_and_safety,
                      size: 16, color: Colors.green[700]),
                  SizedBox(width: 4),
                  Icon(Icons.medical_services,
                      size: 16, color: Colors.green[700]),
                  SizedBox(width: 8),
                  Text(
                    'Using Swasthya AI Health Navigator',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.green[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(width: 4),
                  Text(
                    '• $userCity,\n $userState',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: Colors.green[600],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // Enhanced message bubble with indicators
  Widget _buildEnhancedMessageBubble(ChatMessage message) {
    bool isCurrentlySpeaking =
        _currentSpeakingMessageId == message.id && _isSpeaking;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            // Enhanced Bot Avatar with indicator
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: message.isEnhanced
                    ? Border.all(color: Colors.green, width: 2)
                    : null,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                  image: DecorationImage(
                    image: AssetImage("assets/logo4.png"),
                    fit: BoxFit.cover,
                  ),
                ),
                child: message.isEnhanced
                    ? Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ],
          // Message Bubble
          Flexible(
            child: Column(
              crossAxisAlignment: message.isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.7,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: message.isLoading
                        ? Colors.grey[200]
                        : message.isError
                            ? Colors.red[50]
                            : message.isEmergency
                                ? Colors.red[100]
                                : message.isUser
                                    ? const Color(0xFFE67E22)
                                    : message.isEnhanced
                                        ? Colors.green[50]
                                        : Colors.grey[100],
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: message.isUser
                          ? const Radius.circular(20)
                          : const Radius.circular(5),
                      bottomRight: message.isUser
                          ? const Radius.circular(5)
                          : const Radius.circular(20),
                    ),
                    border: !message.isUser
                        ? Border.all(
                            color: message.isError
                                ? Colors.red[200]!
                                : message.isEmergency
                                    ? Colors.red[400]!
                                    : message.isEnhanced
                                        ? Colors.green[200]!
                                        : Colors.grey[300]!,
                            width: 1,
                          )
                        : null,
                  ),
                  child: message.isLoading
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.grey[600]!,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                message.message,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: Colors.grey[600],
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Enhanced indicator for bot messages
                            if (!message.isUser &&
                                message.isEnhanced &&
                                !message.isError)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.wb_sunny,
                                        size: 14, color: Colors.green[600]),
                                    SizedBox(width: 4),
                                    Icon(Icons.trending_up,
                                        size: 14, color: Colors.green[600]),
                                    SizedBox(width: 8),
                                    Text(
                                      'Enhanced with real-time data',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: Colors.green[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // Emergency indicator
                            if (message.isEmergency)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red[700],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.warning,
                                        size: 14, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'EMERGENCY DETECTED',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // Message text
                            Row(
                              children: [
                                if (message.isError)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8.0),
                                    child: Icon(
                                      Icons.error_outline,
                                      color: Colors.red[600],
                                      size: 18,
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    message.message,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      color: message.isError
                                          ? Colors.red[700]
                                          : message.isUser
                                              ? Colors.white
                                              : Colors.black87,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // File indicators for user messages
                            if (message.isUser &&
                                (message.imageFile != null ||
                                    message.audioFile != null))
                              Container(
                                margin: const EdgeInsets.only(top: 8),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (message.imageFile != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.3),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.image,
                                                size: 14, color: Colors.white),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Image',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (message.audioFile != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.3),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.audio_file,
                                                size: 14, color: Colors.white),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Audio',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),

                // Enhanced TTS Controls
                if (!message.isUser && !message.isLoading && !message.isError)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Listen/Stop Button
                        GestureDetector(
                          onTap: () => isCurrentlySpeaking
                              ? _stopTts()
                              : _speak(message.message, message.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isCurrentlySpeaking
                                  ? Colors.red[100]
                                  : Colors.blue[100],
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: isCurrentlySpeaking
                                    ? Colors.red[300]!
                                    : Colors.blue[300]!,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isCurrentlySpeaking
                                      ? Icons.stop
                                      : Icons.volume_up,
                                  size: 16,
                                  color: isCurrentlySpeaking
                                      ? Colors.red[700]
                                      : Colors.blue[700],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isCurrentlySpeaking ? 'Stop' : 'Listen',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: isCurrentlySpeaking
                                        ? Colors.red[700]
                                        : Colors.blue[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Enhanced mode indicator
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: message.isEnhanced
                                ? Colors.green[100]
                                : Colors.grey[100],
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: message.isEnhanced
                                  ? Colors.green[300]!
                                  : Colors.grey[300]!,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            message.isEnhanced
                                ? 'LIVE'
                                : selectedLanguageGlobal,
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: message.isEnhanced
                                  ? Colors.green[700]
                                  : Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        // ── New Card and Handoff Buttons ──
                        if (!message.isUser &&
                            message.isEnhanced &&
                            !message.isLoading &&
                            !message.isError) ...[
                          const SizedBox(width: 8),
                          // QR Card button
                          GestureDetector(
                            onTap: () => _generateEntitlementCard(message),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.orange[50],
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                    color: Colors.orange[200]!, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.qr_code,
                                      size: 14, color: Colors.orange[700]),
                                  const SizedBox(width: 4),
                                  Text('Card',
                                      style: GoogleFonts.poppins(
                                          fontSize: 10,
                                          color: Colors.orange[700])),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // ASHA handoff button
                          GestureDetector(
                            onTap: () => _sendToAshaWorker(message),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green[50],
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                    color: Colors.green[200]!, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.phone_android,
                                      size: 14, color: Colors.green[700]),
                                  const SizedBox(width: 4),
                                  Text('ASHA',
                                      style: GoogleFonts.poppins(
                                          fontSize: 10,
                                          color: Colors.green[700])),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),

          if (message.isUser) ...[
            // User Avatar
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF9CAF88),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.person,
                color: Colors.white,
                size: 24,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVoiceAmplifier() {
    if (_amplifierAnimationController == null) {
      return SizedBox(
        height: 80,
        child: _audioFile != null
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.audio_file,
                    color: Colors.white.withOpacity(0.8),
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Audio ready to send',
                    style: GoogleFonts.poppins(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 16,
                    ),
                  ),
                ],
              )
            : const SizedBox.shrink(),
      );
    }

    return AnimatedBuilder(
      animation: _amplifierAnimationController!,
      builder: (context, child) {
        return SizedBox(
          height: 80,
          child: _audioFile != null && !_isRecording
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.audio_file,
                      color: Colors.white.withOpacity(0.8),
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Audio ready to send',
                      style: GoogleFonts.poppins(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 16,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(15, (index) {
                    final double animationValue = _isRecording
                        ? _amplifierAnimationController!.value
                        : 0.0;
                    final double baseHeight = 6.0;
                    final double maxHeight = 50.0;
                    final double centerIndex = 7.0;
                    final double distanceFromCenter =
                        (index - centerIndex).abs();

                    final double waveEffect = math
                        .sin((animationValue * 2 * math.pi) + (index * 0.5));
                    final double heightMultiplier =
                        (1.0 - (distanceFromCenter / 7.0)) * waveEffect;
                    final double barHeight = baseHeight +
                        (maxHeight * heightMultiplier.abs() * animationValue);

                    return Container(
                      width: 4,
                      height: math.max(baseHeight, barHeight),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color:
                            Colors.white.withOpacity(_isRecording ? 0.9 : 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                ),
        );
      },
    );
  }
}

// Enhanced ChatMessage class
class ChatMessage {
  final String message;
  final bool isUser;
  final DateTime timestamp;
  final File? imageFile;
  final File? audioFile;
  final bool isLoading;
  final bool isError;
  final String id;
  final bool isEnhanced;
  final bool isEmergency;

  ChatMessage({
    required this.message,
    required this.isUser,
    required this.timestamp,
    this.imageFile,
    this.audioFile,
    this.isLoading = false,
    this.isError = false,
    this.isEnhanced = false,
    this.isEmergency = false,
    String? id,
  }) : id = id ?? 'msg_${DateTime.now().millisecondsSinceEpoch}';
}
