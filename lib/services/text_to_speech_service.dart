import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';

class TextToSpeechService {
  static final TextToSpeechService _instance = TextToSpeechService._internal();
  factory TextToSpeechService() => _instance;
  TextToSpeechService._internal();

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _isSpeaking = false;
  String _lastSpoken = '';
  VoidCallback? _onComplete;

  Future<void> initialize({
    double rate = 0.5,
    double pitch = 1.0,
    double volume = 1.0,
    String language = 'en-IN',
  }) async {
    if (_initialized) return;
    try {
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);
      await _tts.awaitSpeakCompletion(true);

      _tts.setStartHandler(() {
        _isSpeaking = true;
      });
      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        _onComplete?.call();
        _onComplete = null;
      });
      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
        debugPrint('TTS error: $msg');
      });

      _initialized = true;
    } catch (e) {
      debugPrint('TTS initialization error: $e');
    }
  }

  Future<void> updateSettings({
    double? rate,
    double? pitch,
    double? volume,
    String? language,
  }) async {
    try {
      if (rate != null) await _tts.setSpeechRate(rate);
      if (pitch != null) await _tts.setPitch(pitch);
      if (volume != null) await _tts.setVolume(volume);
      if (language != null) await _tts.setLanguage(language);
    } catch (e) {
      debugPrint('TTS settings error: $e');
    }
  }

  Future<void> speak(String text, {bool interrupt = true, VoidCallback? onComplete}) async {
    if (text.trim().isEmpty) return;
    try {
      if (interrupt && _isSpeaking) {
        await stop();
      }
      _lastSpoken = text;
      _onComplete = onComplete;
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak error: $e');
    }
  }

  Future<void> speakQueued(String text) async {
    await speak(text, interrupt: false);
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
      _onComplete = null;
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
  }

  Future<void> pause() async {
    try {
      await _tts.pause();
    } catch (e) {
      debugPrint('TTS pause error: $e');
    }
  }

  Future<void> repeatLast() async {
    if (_lastSpoken.isNotEmpty) {
      await speak(_lastSpoken);
    }
  }

  bool get isSpeaking => _isSpeaking;
  String get lastSpoken => _lastSpoken;

  void dispose() {
    _tts.stop();
    _initialized = false;
  }
}
