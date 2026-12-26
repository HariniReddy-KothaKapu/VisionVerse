import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../services/text_to_speech_service.dart';
import '../services/speech_to_text_service.dart';
import '../services/intent_service.dart';
import '../services/ocr_service.dart';
import '../services/scene_analysis_service.dart';
import '../services/currency_recognition_service.dart';
import '../services/face_recognition_service.dart';
import '../services/belongings_service.dart';
import '../services/local_storage_service.dart';
import '../models/activity_item.dart';
import '../models/app_settings.dart';
import '../utils/response_templates.dart';
import '../utils/vibration_service.dart';
import '../services/permission_service.dart';
import '../services/image_labeling_service.dart';
import '../widgets/voice_button.dart';
import '../widgets/feature_card.dart';
import '../widgets/status_banner.dart';
import 'camera_screen.dart';
import 'belongings_screen.dart';
import 'activity_screen.dart';
import 'settings_screen.dart';
import 'help_screen.dart';
import 'general_assistant_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextToSpeechService _tts = TextToSpeechService();
  final SpeechToTextService _stt = SpeechToTextService();
  final IntentService _intent = IntentService();
  final LocalStorageService _storage = LocalStorageService();
  final BelongingsService _belongings = BelongingsService();
  final PermissionService _permissions = PermissionService();
  final FaceRecognitionService _faceService = FaceRecognitionService();

  AppSettings _settings = const AppSettings();
  bool _isListening = false;
  bool _isProcessing = false;
  String _statusMessage = 'Say a command or tap the microphone.';
  bool _hasError = false;
  bool _hasSuccess = false;

  // Double-tap detection
  DateTime? _lastTap;
  static const Duration _doubleTapWindow = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _settings = await _storage.loadSettings();
    await _tts.initialize(
      rate: _settings.speechRate,
      pitch: _settings.speechPitch,
      volume: _settings.speechVolume,
      language: _settings.speechLanguage,
    );

    // Pre-warm ML Kit image labeler so it's ready for first use
    ImageLabelingService().initialize();
    // Pre-warm OCR recognizer so first text capture is fast
    OcrService();

    // Request microphone permission with spoken rationale
    final micPerm = await _permissions.requestMicrophone();
    if (!mounted) return;

    if (micPerm != PermissionResult.granted) {
      _setStatus(
        'Microphone permission required for voice commands.',
        isError: true,
      );
    }

    final sttOk = await _stt.initialize();
    if (!mounted) return;

    _stt.setCallbacks(
      onResult: _handleVoiceResult,
      onError: (err) {
        if (!mounted) return;
        _setStatus(err, isError: true);
        _tts.speak(err);
        Future.delayed(const Duration(seconds: 1), _restartListening);
      },
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _isListening = state == SpeechState.listening);
        if (state == SpeechState.idle && !_isProcessing) {
          Future.delayed(const Duration(milliseconds: 800), _restartListening);
        }
      },
    );

    if (!_settings.onboardingCompleted) {
      // Onboarding is handled by OnboardingScreen; just welcome back here
      await _tts.speak(ResponseTemplates.welcomeBack);
      final updated = _settings.copyWith(onboardingCompleted: true);
      _settings = updated;
      await _storage.saveSettings(updated);
    } else {
      await _tts.speak(ResponseTemplates.welcomeBack);
    }

    if (!sttOk) {
      _setStatus('Speech recognition unavailable on this device.', isError: true);
    }
  }

  void _restartListening() {
    if (!mounted || _isProcessing || _isListening) return;
    _stt.startListening();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await VibrationService.light();
      await _stt.stopListening();
    } else {
      await VibrationService.medium();
      await _stt.startListening();
    }
  }

  /// Handles a tap on the home screen body area.
  /// Double-tap anywhere toggles listening, making it easy for blind users
  /// without needing to locate the microphone button visually.
  void _handleBodyTap() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) <= _doubleTapWindow) {
      _lastTap = null;
      _toggleListening();
    } else {
      _lastTap = now;
    }
  }

  Future<void> _handleVoiceResult(String text) async {
    if (!mounted) return;
    setState(() => _isProcessing = true);
    _setStatus('Processing: "$text"');

    final result = _intent.recognize(text);
    await _routeIntent(result);

    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _routeIntent(IntentResult result) async {
    switch (result.intent) {
      case AppIntent.help:
        await _navigateTo(context, const HelpScreen());
        break;

      case AppIntent.stopSpeaking:
        await _tts.stop();
        _setStatus('Stopped speaking.');
        break;

      case AppIntent.pauseSpeech:
        await _tts.pause();
        _setStatus('Paused.');
        break;

      case AppIntent.resumeSpeech:
        await _tts.speak(_tts.lastSpoken);
        break;

      case AppIntent.repeat:
        await _tts.repeatLast();
        break;

      case AppIntent.cancel:
        await _tts.stop();
        _setStatus('Ready.');
        break;

      case AppIntent.describeScene:
        await _runCameraFeature(
          featureName: 'Scene Description',
          instruction: 'Point the phone at the scene you want described.',
          skipQualityCheck: true,
          processImage: (file) async {
            _setStatus('Analyzing scene…');
            await _tts.speak('Analyzing the scene. Please wait.');
            final scene = SceneAnalysisService();
            final description = await scene.describeScene(file);
            await _speakInSentences(description);
            _setStatus(description);
            return description;
          },
          activityType: ActivityType.sceneDescription,
          query: result.originalText,
        );
        break;

      case AppIntent.identifyObject:
        await _runCameraFeature(
          featureName: 'Identify Object',
          instruction: 'Point the phone at the object you want to identify.',
          skipQualityCheck: true,
          processImage: (file) async {
            _setStatus('Identifying…');
            await _tts.speak('Analyzing the image. Please wait.');
            final scene = SceneAnalysisService();
            final description = await scene.describeScene(file);
            await _speakInSentences(description);
            _setStatus(description);
            return description;
          },
          activityType: ActivityType.objectDetection,
          query: result.originalText,
        );
        break;

      case AppIntent.readText:
        await _runCameraFeature(
          featureName: 'Read Text',
          instruction: 'Point the camera at the text you want read. Hold steady.',
          // Skip quality check — signs, receipts and menus often score low
          // on the Laplacian blur metric even when the text is readable.
          skipQualityCheck: true,
          processImage: (file) async {
            _setStatus('Reading text…');
            await _tts.speak('Reading text. Please wait.');
            final ocr = OcrService();
            final ocrResult = await ocr.recognizeFromFile(file);
            if (ocrResult.isEmpty) {
              const response = 'I could not find any readable text in this image. '
                  'Try moving closer, improving the lighting, or holding the phone steadier.';
              await _tts.speak(response);
              _setStatus(response);
              return response;
            }
            // Speak the TTS-clean version; show the full display version on screen
            await _tts.speak(ocrResult.spokenText);
            _setStatus(ocrResult.fullText);
            return ocrResult.fullText;
          },
          activityType: ActivityType.textReading,
          query: result.originalText,
        );
        break;

      case AppIntent.identifyCurrency:
        await _runCameraFeature(
          featureName: 'Currency Recognition',
          instruction: 'Place the banknote flat in front of the phone, denomination side up. '
              'Ensure good lighting.',
          processImage: (file) async {
            _setStatus('Analyzing banknote…');
            await _tts.speak('Analyzing the banknote. Please wait.');
            final currency = CurrencyRecognitionService();
            await currency.initialize();
            final currResult = await currency.recognize(file);
            await _tts.speak(currResult.message);
            _setStatus(currResult.message);
            return currResult.message;
          },
          activityType: ActivityType.currencyRecognition,
          query: result.originalText,
        );
        break;

      case AppIntent.readBusDisplay:
        // Bus display feature removed — route to read text instead
        await _tts.speak(
          'The bus display feature has been removed. '
          'You can use Read Text to read any visible text instead.',
        );
        _setStatus('Bus display feature removed. Use Read Text instead.');
        break;

      case AppIntent.readMedicineLabel:
        // Medicine label feature removed
        await _tts.speak('The medicine label feature has been removed from this app.');
        _setStatus('Medicine label feature removed.');
        break;

      case AppIntent.checkObstacles:
        await _runCameraFeature(
          featureName: 'Obstacle Check',
          instruction: 'Hold the phone forward, pointing at your path. '
              'Keep it level at chest height.',
          skipQualityCheck: true,
          processImage: (file) async {
            _setStatus('Checking for obstacles…');
            await _tts.speak('Checking for obstacles. Please wait.');
            final scene = SceneAnalysisService();
            final response = await scene.checkObstacles(file);
            await _speakInSentences(response);
            _setStatus(response);
            return response;
          },
          activityType: ActivityType.obstacleCheck,
          query: result.originalText,
        );
        break;

      // ── Face features ────────────────────────────────────────────────────
      case AppIntent.enrollFace:
        await _handleEnrollFace(result);
        break;

      case AppIntent.recognizeFace:
        await _runCameraFeature(
          featureName: 'Recognize Person',
          instruction: 'Point the camera at the person\'s face.',
          processImage: (file) async {
            _setStatus('Recognizing person…');
            await _tts.speak('Analyzing the face. Please wait.');
            final recResult = await _faceService.recognize(file);
            await _tts.speak(recResult.message);
            _setStatus(recResult.message);
            return recResult.message;
          },
          activityType: ActivityType.faceRecognition,
          query: result.originalText,
        );
        break;

      case AppIntent.listFaces:
        final enrolled = await _faceService.listEnrolled();
        if (enrolled.isEmpty) {
          const msg = 'No people enrolled yet. Say "enroll face" to add someone.';
          await _tts.speak(msg);
          _setStatus(msg);
        } else {
          final names = enrolled.map((p) => p.name).join(', ');
          final msg = 'I know ${enrolled.length} '
              'person${enrolled.length == 1 ? '' : 's'}: $names.';
          await _tts.speak(msg);
          _setStatus(msg);
        }
        break;

      case AppIntent.forgetFace:
        final name = result.entities['name'] ?? '';
        if (name.isEmpty) {
          await _tts.speak('Please say the name of the person to forget.');
        } else {
          await _faceService.forgetPerson(name);
          final msg = 'Removed face data for $name.';
          await _tts.speak(msg);
          _setStatus(msg);
        }
        break;

      case AppIntent.rememberBelonging:
        await _handleRemember(result);
        break;

      case AppIntent.findBelonging:
        await _handleFind(result);
        break;

      case AppIntent.updateBelonging:
        await _handleRemember(result);
        break;

      case AppIntent.forgetBelonging:
        await _handleForget(result);
        break;

      case AppIntent.listBelongings:
        final listResult = await _belongings.listAll();
        await _tts.speak(listResult.message);
        _setStatus(listResult.message, isSuccess: listResult.success);
        break;

      case AppIntent.askAssistant:
        await _navigateTo(context, const GeneralAssistantScreen());
        break;

      case AppIntent.goHome:
        _setStatus('You are already on the home screen.');
        await _tts.speak('You are already on the home screen.');
        break;

      case AppIntent.capturePhoto:
      case AppIntent.retakePhoto:
        _setStatus('Say a feature name first, like "identify currency."');
        await _tts.speak('Please say a feature name first, such as read text or identify currency.');
        break;

      case AppIntent.unknown:
      default:
        final msg = 'I didn\'t understand "${result.originalText}". '
            'Say Help to hear available commands.';
        _setStatus(msg, isError: true);
        await _tts.speak(msg);    }
  }

  Future<void> _runCameraFeature({
    required String featureName,
    required String instruction,
    required Future<String> Function(File) processImage,
    required ActivityType activityType,
    required String query,
    bool skipQualityCheck = false,
  }) async {
    await _stt.stopListening();
    if (!mounted) return;
    // ignore: use_build_context_synchronously
    final navigator = Navigator.of(context); // captured before any await
    final file = await navigator.push<File>(
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          featureName: featureName,
          positioningInstruction: instruction,
          autoCapture: _settings.autoCapture,
          skipQualityCheck: skipQualityCheck,
        ),
      ),
    );

    if (!mounted) return;

    if (file == null) {
      _setStatus('Cancelled.');
      _restartListening();
      return;
    }

    try {
      final result = await processImage(file);
      await _storage.addActivity(ActivityItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: activityType,
        query: query,
        result: result,
        timestamp: DateTime.now(),
      ));
    } finally {
      // Clean up the temporary image
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
      _restartListening();
    }
  }

  Future<void> _handleRemember(IntentResult result) async {
    final item = result.entities['item'] ?? '';
    final location = result.entities['location'] ?? '';

    if (item.isEmpty || location.isEmpty) {
      await _tts.speak(
        'I need both the item and its location. '
        'For example: remember that my keys are in the drawer.',
      );
      _setStatus('Please specify item and location.');
      return;
    }

    final bResult = await _belongings.remember(item, location);
    await _tts.speak(bResult.message);
    _setStatus(bResult.message, isSuccess: bResult.success);
    await _storage.addActivity(ActivityItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: ActivityType.belonging,
      query: result.originalText,
      result: bResult.message,
      timestamp: DateTime.now(),
    ));
  }

  Future<void> _handleFind(IntentResult result) async {
    final item = result.entities['item'] ?? '';
    if (item.isEmpty) {
      await _tts.speak('Please tell me what item you are looking for.');
      return;
    }
    final bResult = await _belongings.find(item);
    await _tts.speak(bResult.message);
    _setStatus(bResult.message, isSuccess: bResult.success);
    await _storage.addActivity(ActivityItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: ActivityType.belonging,
      query: result.originalText,
      result: bResult.message,
      timestamp: DateTime.now(),
    ));
  }

  Future<void> _handleForget(IntentResult result) async {
    final item = result.entities['item'] ?? '';
    if (item.isEmpty) {
      await _tts.speak('Please tell me which item to forget.');
      return;
    }
    final bResult = await _belongings.forget(item);
    await _tts.speak(bResult.message);
    _setStatus(bResult.message, isSuccess: bResult.success);
  }

  /// Handles face enrolment — asks for name, confirms, then opens camera.
  Future<void> _handleEnrollFace(IntentResult result) async {
    String name = result.entities['name'] ?? '';

    if (name.isEmpty) {
      await _tts.speak(
        'Who would you like to enroll? Please say the person\'s name.',
      );
      final nameCompleter = Completer<String>();
      _stt.setCallbacks(
        onResult: (text) {
          if (!nameCompleter.isCompleted) nameCompleter.complete(text.trim());
        },
        onError: (_) {
          if (!nameCompleter.isCompleted) nameCompleter.complete('');
        },
        onStateChange: null,
      );
      await _stt.startListening(listenFor: const Duration(seconds: 8));
      name = await nameCompleter.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => '',
      );
      // Restore normal callbacks
      _stt.setCallbacks(
        onResult: _handleVoiceResult,
        onError: (err) {
          _setStatus(err, isError: true);
          _tts.speak(err);
          Future.delayed(const Duration(seconds: 1), _restartListening);
        },
        onStateChange: (state) {
          if (!mounted) return;
          setState(() => _isListening = state == SpeechState.listening);
          if (state == SpeechState.idle && !_isProcessing) {
            Future.delayed(const Duration(milliseconds: 800), _restartListening);
          }
        },
      );
    }

    if (name.isEmpty) {
      await _tts.speak('I didn\'t catch a name. Please try again.');
      return;
    }

    // Capitalise each word
    name = name
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');

    // ── Confirmation step ────────────────────────────────────────────────
    await _tts.speak(
      'I heard the name $name. Say yes to confirm, or say the name again to correct it.',
    );

    final confirmCompleter = Completer<String>();
    _stt.setCallbacks(
      onResult: (text) {
        if (!confirmCompleter.isCompleted) {
          confirmCompleter.complete(text.trim().toLowerCase());
        }
      },
      onError: (_) {
        if (!confirmCompleter.isCompleted) confirmCompleter.complete('yes');
      },
      onStateChange: null,
    );
    await _stt.startListening(listenFor: const Duration(seconds: 6));
    final confirmation = await confirmCompleter.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => 'yes',
    );

    // Restore normal callbacks
    _stt.setCallbacks(
      onResult: _handleVoiceResult,
      onError: (err) {
        _setStatus(err, isError: true);
        _tts.speak(err);
        Future.delayed(const Duration(seconds: 1), _restartListening);
      },
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _isListening = state == SpeechState.listening);
        if (state == SpeechState.idle && !_isProcessing) {
          Future.delayed(const Duration(milliseconds: 800), _restartListening);
        }
      },
    );

    // If they said something other than yes/confirm/ok, treat it as a new name
    if (!_matchesConfirmation(confirmation)) {
      // Treat the response as a corrected name
      final correctedName = confirmation.split(' ')
          .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
          .join(' ');
      if (correctedName.length >= 2) {
        name = correctedName;
        await _tts.speak('Got it. Using the name $name.');
      } else {
        await _tts.speak('Enrollment cancelled. Please try again.');
        return;
      }
    }

    await _tts.speak(
      'Enrolling $name. Please point the camera at $name\'s face. '
      'Hold the phone about 30 centimetres away, ensure good lighting, '
      'and say capture photo.',
    );

    await _runCameraFeature(
      featureName: 'Enroll Face',
      instruction:
          'Point at $name\'s face. Keep the face centred and well lit.',
      processImage: (file) async {
        _setStatus('Enrolling $name…');
        await _tts.speak('Processing face. Please wait.');
        final enrollResult = await _faceService.enroll(file, name);
        if (enrollResult.success) {
          await _tts.speak('Successfully enrolled $name. I will recognise them next time.');
        } else {
          await _tts.speak(enrollResult.message);
        }
        _setStatus(enrollResult.message, isSuccess: enrollResult.success);
        return enrollResult.message;
      },
      activityType: ActivityType.faceEnrollment,
      query: result.originalText,
      skipQualityCheck: true, // face photos fail blur check — skip it
    );
  }

  bool _matchesConfirmation(String text) {
    return text.contains('yes') ||
        text.contains('ok') ||
        text.contains('correct') ||
        text.contains('confirm') ||
        text.contains('right') ||
        text.contains('sure') ||
        text.contains('yep') ||
        text.contains('yeah');
  }

  /// Speaks long text sentence by sentence to avoid TTS cutoff on Android.
  /// Android TTS has a character limit per speak() call (~4000 chars).
  /// Splitting by sentence ensures natural pauses and no truncation.
  Future<void> _speakInSentences(String text) async {
    if (text.trim().isEmpty) return;
    // Split on sentence-ending punctuation
    final sentences = text
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (sentences.length <= 2) {
      // Short response — speak all at once
      await _tts.speak(text);
      return;
    }

    // Speak in groups of 2 sentences to maintain flow
    for (int i = 0; i < sentences.length; i += 2) {
      final chunk = sentences.length > i + 1
          ? '${sentences[i]} ${sentences[i + 1]}'
          : sentences[i];
      await _tts.speak(chunk);
      // Small pause between chunks
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }

  void _setStatus(String message, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _hasError = isError;
      _hasSuccess = isSuccess;
    });
  }

  // ignore: use_build_context_synchronously
  Future<void> _navigateTo(BuildContext ctx, Widget screen) async {
    await _stt.stopListening();
    // ignore: use_build_context_synchronously
    final navigator = Navigator.of(ctx); // captured before any await — safe
    await navigator.push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _restartListening();
  }

  @override
  void dispose() {
    _stt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vision Verse'),
        actions: [
          Semantics(
            label: 'Recent activity',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.history),
              tooltip: 'Activity',
              onPressed: () => _navigateTo(context, const ActivityScreen()),
            ),
          ),
          Semantics(
            label: 'Settings',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'Settings',
              onPressed: () => _navigateTo(context, const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Semantics(
        // Double-tap anywhere on the body to toggle voice listening.
        // This is the primary accessibility interaction method.
        label: 'Main screen. Double-tap anywhere to start or stop listening.',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleBodyTap,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Double-tap hint
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Double-tap anywhere to start/stop listening',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white54,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                // Voice button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      VoiceButton(
                        isListening: _isListening,
                        onPressed: _toggleListening,
                        size: 100,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _isListening ? 'Listening…' : 'Tap to speak',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),

                // Status
                StatusBanner(
                  message: _statusMessage,
                  isError: _hasError,
                  isSuccess: _hasSuccess,
                ),
                const SizedBox(height: 16),

                // Feature cards
                ..._buildFeatureCards(),

                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFeatureCards() {
    final features = [
      _FeatureDef(
        title: 'Describe Surroundings',
        subtitle: 'See objects and describe the scene',
        icon: Icons.visibility,
        color: Colors.blue,
        command: 'describe surroundings',
      ),
      _FeatureDef(
        title: 'Read Text',
        subtitle: 'OCR for signs, documents, labels',
        icon: Icons.text_fields,
        color: Colors.green,
        command: 'read text',
      ),
      _FeatureDef(
        title: 'Identify Currency',
        subtitle: 'Recognize Indian banknotes',
        icon: Icons.currency_rupee,
        color: Colors.orange,
        command: 'identify currency',
      ),
      _FeatureDef(
        title: 'Belongings Memory',
        subtitle: 'Remember where you kept your items',
        icon: Icons.folder,
        color: Colors.teal,
        isNav: true,
      ),
      _FeatureDef(
        title: 'Obstacle Check',
        subtitle: 'Experimental — detect objects ahead',
        icon: Icons.warning_amber,
        color: Colors.amber,
        command: 'check obstacles',
      ),
      _FeatureDef(
        title: 'Enroll Face',
        subtitle: 'Remember a person\'s face by name',
        icon: Icons.person_add,
        color: Colors.indigo,
        command: 'enroll face',
      ),
      _FeatureDef(
        title: 'Recognize Person',
        subtitle: 'Identify an enrolled person',
        icon: Icons.face,
        color: Colors.deepPurple,
        command: 'who is this',
      ),
      _FeatureDef(
        title: 'Ask Anything',
        subtitle: 'General knowledge Q&A powered by Wikipedia',
        icon: Icons.psychology,
        color: Colors.lightBlue,
        isNav: true,
        isAssistant: true,
      ),
      _FeatureDef(
        title: 'Help',
        subtitle: 'Available voice commands',
        icon: Icons.help_outline,
        color: Colors.cyan,
        isNav: true,
        isHelp: true,
      ),
    ];

    return features.map((f) {
      return FeatureCard(
        title: f.title,
        subtitle: f.subtitle,
        icon: f.icon,
        color: f.color,
        onTap: () async {
          if (f.isHelp) {
            if (mounted) await _navigateTo(context, const HelpScreen());
          } else if (f.isAssistant) {
            if (mounted) await _navigateTo(context, const GeneralAssistantScreen());
          } else if (f.isNav && f.title == 'Belongings Memory') {
            if (mounted) await _navigateTo(context, const BelongingsScreen());
          } else if (f.command != null) {
            final intentResult = _intent.recognize(f.command!);
            setState(() => _isProcessing = true);
            await _routeIntent(intentResult);
            if (mounted) setState(() => _isProcessing = false);
          }
        },
      );
    }).toList();
  }
}

class _FeatureDef {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? command;
  final bool isNav;
  final bool isHelp;
  final bool isAssistant;

  _FeatureDef({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.command,
    this.isNav = false,
    this.isHelp = false,
    this.isAssistant = false,
  });
}
