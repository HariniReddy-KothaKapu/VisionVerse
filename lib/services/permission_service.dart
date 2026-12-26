import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'text_to_speech_service.dart';

enum PermissionResult { granted, denied, permanentlyDenied }

/// Requests runtime permissions with spoken explanations.
/// Called before opening the camera or microphone.
class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  final TextToSpeechService _tts = TextToSpeechService();

  /// Request camera permission. Speaks a rationale before requesting.
  Future<PermissionResult> requestCamera() async {
    final status = await Permission.camera.status;
    if (status.isGranted) return PermissionResult.granted;

    if (status.isPermanentlyDenied) {
      await _tts.speak(
        'Camera permission was permanently denied. '
        'Please open Android Settings, find Vision Verse, '
        'and enable the camera permission.',
      );
      return PermissionResult.permanentlyDenied;
    }

    // Speak rationale
    await _tts.speak(
      'Vision Verse needs camera access to capture images for analysis. '
      'A permission request will appear.',
    );

    final result = await Permission.camera.request();
    if (result.isGranted) return PermissionResult.granted;
    if (result.isPermanentlyDenied) {
      await _tts.speak(
        'Camera permission denied. Camera features will not be available.',
      );
      return PermissionResult.permanentlyDenied;
    }
    await _tts.speak('Camera permission was not granted. Camera features will not be available.');
    return PermissionResult.denied;
  }

  /// Request microphone permission. Speaks a rationale before requesting.
  Future<PermissionResult> requestMicrophone() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return PermissionResult.granted;

    if (status.isPermanentlyDenied) {
      await _tts.speak(
        'Microphone permission was permanently denied. '
        'Please open Android Settings, find Vision Verse, '
        'and enable the microphone permission.',
      );
      return PermissionResult.permanentlyDenied;
    }

    await _tts.speak(
      'Vision Verse needs microphone access to hear your voice commands. '
      'A permission request will appear.',
    );

    final result = await Permission.microphone.request();
    if (result.isGranted) return PermissionResult.granted;
    if (result.isPermanentlyDenied) {
      await _tts.speak(
        'Microphone permission denied. Voice commands will not be available.',
      );
      return PermissionResult.permanentlyDenied;
    }
    await _tts.speak(
      'Microphone permission was not granted. Voice commands will not be available.',
    );
    return PermissionResult.denied;
  }

  /// Request both camera and microphone at once.
  Future<Map<Permission, PermissionResult>> requestAll() async {
    final camResult = await requestCamera();
    final micResult = await requestMicrophone();
    return {
      Permission.camera: camResult,
      Permission.microphone: micResult,
    };
  }

  Future<bool> isCameraGranted() async =>
      (await Permission.camera.status).isGranted;

  Future<bool> isMicrophoneGranted() async =>
      (await Permission.microphone.status).isGranted;

  /// Open device app settings (for permanently denied permissions).
  Future<void> openSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      debugPrint('Open settings error: $e');
    }
  }
}
