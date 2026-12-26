import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:flutter/foundation.dart';

enum SpeechState { idle, listening, processing, error, unavailable }

class SpeechToTextService {
  static final SpeechToTextService _instance = SpeechToTextService._internal();
  factory SpeechToTextService() => _instance;
  SpeechToTextService._internal();

  final SpeechToText _stt = SpeechToText();
  SpeechState _state = SpeechState.idle;
  bool _available = false;
  String _lastWords = '';
  Function(String)? _onResult;
  Function(String)? _onError;
  Function(SpeechState)? _onStateChange;

  bool get isAvailable => _available;
  bool get isListening => _state == SpeechState.listening;
  SpeechState get state => _state;
  String get lastWords => _lastWords;

  Future<bool> initialize() async {
    try {
      _available = await _stt.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
        debugLogging: false,
      );
      if (!_available) {
        _state = SpeechState.unavailable;
        _onStateChange?.call(_state);
      }
      return _available;
    } catch (e) {
      debugPrint('STT init error: $e');
      _state = SpeechState.unavailable;
      _available = false;
      return false;
    }
  }

  void setCallbacks({
    Function(String)? onResult,
    Function(String)? onError,
    Function(SpeechState)? onStateChange,
  }) {
    _onResult = onResult;
    _onError = onError;
    _onStateChange = onStateChange;
  }

  Future<void> startListening({
    String localeId = 'en_IN',
    Duration listenFor = const Duration(seconds: 10),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (!_available) {
      _onError?.call('Speech recognition is not available on this device.');
      return;
    }
    if (_stt.isListening) {
      await stopListening();
    }
    try {
      _setState(SpeechState.listening);
      // ignore: deprecated_member_use
      await _stt.listen(
        onResult: _handleResult,
        listenFor: listenFor,
        pauseFor: pauseFor,
        localeId: localeId,
        // ignore: deprecated_member_use
        listenMode: ListenMode.confirmation,
        // ignore: deprecated_member_use
        cancelOnError: false,
        // ignore: deprecated_member_use
        partialResults: false,
      );
    } catch (e) {
      debugPrint('STT listen error: $e');
      _setState(SpeechState.error);
      _onError?.call('Failed to start listening: $e');
    }
  }

  Future<void> stopListening() async {
    try {
      if (_stt.isListening) {
        await _stt.stop();
      }
      _setState(SpeechState.idle);
    } catch (e) {
      debugPrint('STT stop error: $e');
      _setState(SpeechState.idle);
    }
  }

  Future<void> cancelListening() async {
    try {
      await _stt.cancel();
      _setState(SpeechState.idle);
    } catch (e) {
      debugPrint('STT cancel error: $e');
      _setState(SpeechState.idle);
    }
  }

  void _handleResult(SpeechRecognitionResult result) {
    if (result.finalResult) {
      _lastWords = result.recognizedWords.trim().toLowerCase();
      if (_lastWords.isNotEmpty) {
        _setState(SpeechState.processing);
        _onResult?.call(_lastWords);
      }
      _setState(SpeechState.idle);
    }
  }

  void _handleStatus(String status) {
    debugPrint('STT status: $status');
    if (status == 'done' || status == 'notListening') {
      if (_state == SpeechState.listening) {
        _setState(SpeechState.idle);
      }
    }
  }

  void _handleError(dynamic error) {
    debugPrint('STT error: $error');
    final errorMsg = error.toString();
    if (errorMsg.contains('error_no_match') || errorMsg.contains('no_match')) {
      _onError?.call('I didn\'t catch that. Please try again.');
    } else if (errorMsg.contains('error_network') || errorMsg.contains('network')) {
      _onError?.call('Network error. Please check your connection or use offline speech.');
    } else if (errorMsg.contains('error_audio') || errorMsg.contains('audio')) {
      _onError?.call('Microphone error. Please check microphone permissions.');
    } else {
      _onError?.call('Speech recognition error. Please try again.');
    }
    _setState(SpeechState.idle);
  }

  void _setState(SpeechState newState) {
    _state = newState;
    _onStateChange?.call(_state);
  }

  void dispose() {
    _stt.cancel();
  }
}
