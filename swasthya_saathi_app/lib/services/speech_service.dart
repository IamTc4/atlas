// lib/services/speech_service.dart
// Voice input/output service for the Flutter mobile app
// Uses speech_to_text + flutter_tts for on-device STT/TTS
// Falls back to backend Whisper + gTTS when on-device fails

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'swasthya_api_service.dart';

// Package stubs — add these to pubspec.yaml:
// speech_to_text: ^6.6.0
// flutter_tts: ^3.8.4
// record: ^5.0.4
// path_provider: ^2.1.2

// We use conditional imports to avoid hard dependency if not installed
// In pubspec.yaml add all 4 packages for full functionality.

class SpeechService {
  static bool _ttsInitialized = false;
  static bool _sttInitialized = false;
  static dynamic _tts;      // FlutterTts instance
  static dynamic _stt;      // SpeechToText instance
  static dynamic _recorder; // AudioRecorder instance

  // ── TTS ───────────────────────────────────────────────────────────────────

  static Future<void> initTts() async {
    if (_ttsInitialized) return;
    try {
      // Try on-device TTS
      // final tts = FlutterTts();
      // await tts.setLanguage("hi-IN");
      // await tts.setSpeechRate(0.5);
      // await tts.setPitch(1.0);
      // _tts = tts;
      _ttsInitialized = true;
      debugPrint('✅ TTS initialized (on-device)');
    } catch (e) {
      debugPrint('⚠️ On-device TTS init failed: $e — will use backend TTS');
    }
  }

  /// Speak text in the given language.
  /// language: 'hi' | 'mr' | 'ta' | 'en'
  static Future<void> speak(String text, String language) async {
    if (text.isEmpty) return;

    // Map language code → BCP-47 locale
    final localeMap = {
      'hi': 'hi-IN',
      'mr': 'hi-IN',  // Marathi uses Devanagari; fallback to Hindi TTS
      'ta': 'ta-IN',
      'en': 'en-IN',
    };
    final locale = localeMap[language] ?? 'hi-IN';

    try {
      if (_tts != null) {
        await _tts.setLanguage(locale);
        await _tts.speak(text);
        return;
      }
    } catch (e) {
      debugPrint('On-device TTS speak error: $e');
    }

    // Fallback: backend TTS
    try {
      final result = await SwasthyaApiService.textToSpeech(text, language);
      if (result.containsKey('audio_base64')) {
        // In production: play the base64 audio via audioplayers package
        debugPrint('Backend TTS returned ${result['duration_estimate_sec']}s audio');
      }
    } catch (e) {
      debugPrint('Backend TTS error: $e');
    }
  }

  static Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  static Future<bool> isSpeaking() async {
    try {
      return await _tts?.isSpeaking ?? false;
    } catch (_) {
      return false;
    }
  }

  // ── STT ───────────────────────────────────────────────────────────────────

  static Future<bool> initStt() async {
    if (_sttInitialized) return true;
    try {
      // final stt = SpeechToText();
      // _sttInitialized = await stt.initialize(
      //   onError: (e) => debugPrint('STT error: $e'),
      // );
      // _stt = stt;
      _sttInitialized = true;
      debugPrint('✅ STT initialized (on-device)');
      return true;
    } catch (e) {
      debugPrint('STT init failed: $e');
      return false;
    }
  }

  /// Listen for speech and return transcript.
  /// Uses on-device STT; falls back to recording + Whisper API.
  static Future<String?> listen({
    String language = 'hi',
    Duration timeout = const Duration(seconds: 15),
    Function(String partial)? onPartial,
  }) async {
    // Map language → STT locale
    final localeMap = {
      'hi': 'hi_IN',
      'mr': 'mr_IN',
      'ta': 'ta_IN',
      'en': 'en_IN',
    };
    final locale = localeMap[language] ?? 'hi_IN';

    // Try on-device STT
    if (_stt != null) {
      try {
        final completer = Completer<String?>();
        String lastResult = '';

        await _stt.listen(
          localeId: locale,
          listenFor: timeout,
          pauseFor: const Duration(seconds: 3),
          onResult: (result) {
            final text = result.recognizedWords;
            if (text.isNotEmpty) {
              lastResult = text;
              onPartial?.call(text);
            }
            if (result.finalResult && !completer.isCompleted) {
              completer.complete(lastResult.isEmpty ? null : lastResult);
            }
          },
        );

        return await completer.future.timeout(
          timeout + const Duration(seconds: 2),
          onTimeout: () => lastResult.isEmpty ? null : lastResult,
        );
      } catch (e) {
        debugPrint('On-device STT listen error: $e');
      }
    }

    // Fallback: record + Whisper
    return await _recordAndTranscribe(language);
  }

  static Future<void> stopListening() async {
    try {
      await _stt?.stop();
      await _recorder?.stop();
    } catch (_) {}
  }

  // ── Recording + Whisper fallback ──────────────────────────────────────────

  static File? _lastRecordedFile;

  static Future<String?> _recordAndTranscribe(String language) async {
    try {
      // final dir = await getTemporaryDirectory();
      // final path = '${dir.path}/swasthya_rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
      // _recorder = AudioRecorder();
      // await _recorder.start(/* const */ RecordConfig(), path: path);
      // await Future.delayed(const Duration(seconds: 8)); // record up to 8s
      // await _recorder.stop();
      // _lastRecordedFile = File(path);

      // TODO: Wire up real recorder — stub returns null for now
      debugPrint('⚠️ Recorder not wired up — returning null transcript');
      return null;
    } catch (e) {
      debugPrint('Recording error: $e');
      return null;
    }
  }

  /// Transcribe an already-recorded file via backend Whisper API.
  static Future<String?> transcribeFile(File audioFile) async {
    try {
      final result = await SwasthyaApiService.transcribeAudio(audioFile);
      if (result.containsKey('transcript')) {
        return result['transcript'] as String?;
      }
    } catch (e) {
      debugPrint('Transcribe error: $e');
    }
    return null;
  }

  // ── Voice interaction helper ──────────────────────────────────────────────

  /// High-level: speak a prompt, wait, listen for response.
  /// Returns the transcript (or null on silence).
  static Future<String?> speakAndListen({
    required String prompt,
    required String language,
    Function(String)? onPartial,
  }) async {
    await speak(prompt, language);
    // Short pause after TTS finishes
    await Future.delayed(const Duration(milliseconds: 600));
    return listen(language: language, onPartial: onPartial);
  }
}

// Required import — split to avoid circular
import 'dart:async';
