import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../services/camera_service.dart';
import '../services/camera_guidance_service.dart';
import '../services/permission_service.dart';
import '../services/text_to_speech_service.dart';
import '../services/speech_to_text_service.dart';
import '../utils/vibration_service.dart';
import '../theme/app_theme.dart';

/// The camera screen is used by every vision-based feature.
/// It:
///  1. Opens the camera with spoken positioning instructions.
///  2. Analyzes preview frames for image quality guidance.
///  3. Captures a photo by voice command or button tap.
///  4. Returns the captured File to the caller.
class CameraScreen extends StatefulWidget {
  final String featureName;
  final String positioningInstruction;
  final bool autoCapture;
  /// When true, the post-capture image quality check (blur/darkness) is
  /// skipped. Used for face enrollment where blur rejection is too aggressive.
  final bool skipQualityCheck;

  const CameraScreen({
    super.key,
    required this.featureName,
    required this.positioningInstruction,
    this.autoCapture = false,
    this.skipQualityCheck = false,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  final CameraService _camera = CameraService();
  final CameraGuidanceService _guidance = CameraGuidanceService();
  final TextToSpeechService _tts = TextToSpeechService();
  final SpeechToTextService _stt = SpeechToTextService();
  final PermissionService _permissions = PermissionService();

  bool _cameraReady = false;
  bool _isCapturing = false;
  bool _isListening = false;
  String _statusMessage = 'Initializing camera…';
  String _guidanceMessage = '';
  Timer? _guidanceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    // Request camera permission with spoken rationale
    final permResult = await _permissions.requestCamera();
    if (permResult != PermissionResult.granted) {
      if (!mounted) return;
      setState(() {
        _cameraReady = false;
        _statusMessage = 'Camera permission is required for this feature.';
      });
      await _tts.speak(
        'Camera permission is required for ${widget.featureName}. '
        'Please grant camera access in Settings.',
      );
      return;
    }

    await _camera.initialize();
    if (!mounted) return;
    setState(() {
      _cameraReady = _camera.isReady;
      _statusMessage = _cameraReady
          ? 'Camera ready.'
          : (_camera.errorMessage ?? 'Camera unavailable.');
    });

    if (_cameraReady) {
      await _tts.speak(
        'Camera open for ${widget.featureName}. ${widget.positioningInstruction} '
        'Say capture photo when ready, or tap the capture button.',
      );
      _startGuidanceLoop();
      _startVoiceListening();
    } else {
      await _tts.speak(
        'Camera is not available. ${_camera.errorMessage ?? ''}',
      );
    }
  }

  void _startGuidanceLoop() {
    _guidanceTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!_cameraReady || _isCapturing) return;
      // Use luminance-based guidance from the camera controller
      if (_camera.controller == null) return;
      // Guidance is done via periodic spoken hints
      if (_guidanceMessage.isNotEmpty && !_tts.isSpeaking) {
        await _tts.speak(_guidanceMessage, interrupt: false);
      }
    });
  }

  void _startVoiceListening() {
    _stt.setCallbacks(
      onResult: _handleVoiceCommand,
      onError: (_) {},
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _isListening = state == SpeechState.listening);
        // Auto-restart listening
        if (state == SpeechState.idle && _cameraReady && !_isCapturing) {
          Future.delayed(const Duration(milliseconds: 600), _restartListening);
        }
      },
    );
    _restartListening();
  }

  void _restartListening() {
    if (!mounted || _isCapturing || !_cameraReady) return;
    _stt.startListening();
  }

  Future<void> _handleVoiceCommand(String command) async {
    final c = command.toLowerCase().trim();
    if (c.contains('capture') || c.contains('take') || c.contains('shoot') || c.contains('photo')) {
      await _capture();
    } else if (c.contains('retake') || c.contains('try again')) {
      _guidance.reset();
      await _tts.speak('Ready. ${widget.positioningInstruction}');
    } else if (c.contains('cancel') || c.contains('go home') || c.contains('back')) {
      await _tts.speak('Returning home.');
      if (mounted) Navigator.of(context).pop(null);
    } else if (c.contains('help')) {
      await _tts.speak(
        'Say capture photo to take a picture. '
        'Say cancel to go back. '
        '${widget.positioningInstruction}',
      );
      _restartListening();
    }
  }

  Future<void> _capture() async {
    if (_isCapturing || !_cameraReady) return;
    setState(() {
      _isCapturing = true;
      _statusMessage = 'Capturing…';
    });

    await _stt.stopListening();
    await VibrationService.light();
    await _tts.speak('Capturing photo.');

    final file = await _camera.captureImage();
    if (!mounted) return;

    if (file == null) {
      setState(() {
        _isCapturing = false;
        _statusMessage = 'Capture failed. Please try again.';
      });
      await _tts.speak(
        'Photo capture failed. Make sure the camera is pointed at the subject and try again.',
      );
      _restartListening();
      return;
    }

    // Quick image quality check — skipped for face enrollment
    if (!widget.skipQualityCheck) {
      final bytes = await file.readAsBytes();
      final qualityResult = await _guidance.analyzeImageQuality(bytes);

      if (!qualityResult.canCapture) {
        await _camera.deleteImage(file);
        setState(() {
          _isCapturing = false;
          _statusMessage = qualityResult.message;
          _guidanceMessage = qualityResult.message;
        });
        await _tts.speak('${qualityResult.message} Please retake the photo.');
        _restartListening();
        return;
      }
    }

    setState(() {
      _isCapturing = false;
      _statusMessage = 'Photo captured!';
    });

    _guidanceTimer?.cancel();
    await _stt.stopListening();

    if (mounted) Navigator.of(context).pop(file);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _camera.disposeController();
    } else if (state == AppLifecycleState.resumed) {
      _initialize();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _guidanceTimer?.cancel();
    _stt.stopListening();
    _camera.disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.featureName),
        leading: Semantics(
          label: 'Go back',
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _tts.speak('Cancelled.');
              Navigator.of(context).pop(null);
            },
          ),
        ),
      ),
      body: Column(
        children: [
          // Camera preview
          Expanded(
            child: _buildPreview(),
          ),
          // Status message
          Container(
            color: Colors.black87,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _statusMessage,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (_guidanceMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _guidanceMessage,
                      style: const TextStyle(
                        color: AppTheme.warning,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
          // Controls
          Container(
            color: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Cancel
                Semantics(
                  label: 'Cancel and go back',
                  button: true,
                  child: _CircleButton(
                    icon: Icons.close,
                    color: AppTheme.error,
                    onPressed: () {
                      _tts.speak('Cancelled.');
                      Navigator.of(context).pop(null);
                    },
                  ),
                ),
                // Capture
                Semantics(
                  label: 'Capture photo',
                  button: true,
                  child: _CaptureButton(
                    isCapturing: _isCapturing,
                    onPressed: _capture,
                  ),
                ),
                // Listening indicator
                Semantics(
                  label: _isListening ? 'Listening for voice command' : 'Voice inactive',
                  child: _CircleButton(
                    icon: _isListening ? Icons.mic : Icons.mic_off,
                    color: _isListening ? AppTheme.listening : Colors.grey,
                    onPressed: _isListening ? _stt.stopListening : _restartListening,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (!_cameraReady || _camera.controller == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt, color: Colors.white54, size: 64),
            const SizedBox(height: 16),
            Text(
              _statusMessage,
              style: const TextStyle(color: Colors.white70, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    // Exclude camera preview from semantics tree — screen readers should not
    // describe the live preview pixels; guidance is provided through audio.
    return ExcludeSemantics(
      child: ClipRRect(
        child: CameraPreview(_camera.controller!),
      ),
    );
  }
}

class _CaptureButton extends StatelessWidget {
  final bool isCapturing;
  final VoidCallback onPressed;

  const _CaptureButton({required this.isCapturing, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          color: isCapturing ? Colors.white38 : Colors.white24,
        ),
        child: isCapturing
            ? const Center(
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                ),
              )
            : const Icon(Icons.camera, color: Colors.white, size: 40),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _CircleButton({
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.2),
          border: Border.all(color: color, width: 2),
        ),
        child: Icon(icon, color: color, size: 26),
      ),
    );
  }
}
