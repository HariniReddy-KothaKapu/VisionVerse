import 'package:flutter/material.dart';
import '../services/text_to_speech_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

/// Full-screen onboarding shown on first launch.
/// Speaks welcome instructions and guides the user through permissions.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextToSpeechService _tts = TextToSpeechService();
  final LocalStorageService _storage = LocalStorageService();
  int _step = 0;

  static const List<_OnboardingStep> _steps = [
    _OnboardingStep(
      emoji: '👋',
      title: 'Welcome to Vision Verse',
      body:
          'Vision Verse helps you understand your surroundings, read text, '
          'identify Indian currency, and remember where you kept your belongings — '
          'all controlled entirely by voice.',
      speech:
          'Welcome to Vision Verse. This app helps blind and visually impaired '
          'users understand their surroundings through voice.',
    ),
    _OnboardingStep(
      emoji: '🎙️',
      title: 'Voice First',
      body:
          'Tap the microphone or say a command. Try:\n\n'
          '• "Describe surroundings"\n'
          '• "Read text"\n'
          '• "Identify currency"\n'
          '• "Read bus number"\n'
          '• "Where are my keys?"\n\n'
          'Say "Help" at any time to hear all commands.',
      speech:
          'Everything is controlled by voice. Tap the microphone and say a command. '
          'For example: describe surroundings, read text, or identify currency. '
          'Say help at any time.',
    ),
    _OnboardingStep(
      emoji: '📷',
      title: 'Camera Features',
      body:
          'For image features, the camera opens automatically.\n\n'
          'Say "Capture photo" to take the picture — no need to tap the screen.\n\n'
          'The app will guide you with spoken instructions on positioning.',
      speech:
          'For image features the camera opens automatically. '
          'Say capture photo to take the picture. '
          'The app will give you spoken instructions to help you position the phone.',
    ),
    _OnboardingStep(
      emoji: '🔒',
      title: 'Permissions',
      body:
          'Vision Verse needs:\n\n'
          '• Camera — for all image features\n'
          '• Microphone — for voice commands\n\n'
          'You will be asked when you first use each feature. '
          'The app works without permissions but features will be limited.',
      speech:
          'Vision Verse needs camera permission for image features and microphone '
          'permission for voice commands. You will be asked when you first use each '
          'feature.',
    ),
    _OnboardingStep(
      emoji: '✅',
      title: 'Ready to Go',
      body:
          'That\'s it! The app is ready.\n\n'
          'Tap "Get Started" or say "Go home" to begin.',
      speech:
          'That\'s it. The app is ready. Tap get started or say go home to begin.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tts.initialize().then((_) => _speakStep(0));
  }

  Future<void> _speakStep(int index) async {
    if (index < _steps.length) {
      await _tts.speak(_steps[index].speech);
    }
  }

  void _next() {
    if (_step < _steps.length - 1) {
      setState(() => _step++);
      _speakStep(_step);
    } else {
      _finish();
    }
  }

  void _previous() {
    if (_step > 0) {
      setState(() => _step--);
      _speakStep(_step);
    }
  }

  Future<void> _finish() async {
    final settings = await _storage.loadSettings();
    await _storage.saveSettings(settings.copyWith(onboardingCompleted: true));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final isLast = _step == _steps.length - 1;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // Progress dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_steps.length, (i) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _step ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _step ? AppTheme.accent : AppTheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const Spacer(),

              // Emoji
              Text(step.emoji, style: const TextStyle(fontSize: 80)),
              const SizedBox(height: 24),

              // Title
              Text(
                step.title,
                style: Theme.of(context).textTheme.displayMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              // Body
              Text(
                step.body,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const Spacer(),

              // Replay speech
              Semantics(
                label: 'Replay this step',
                button: true,
                child: TextButton.icon(
                  onPressed: () => _speakStep(_step),
                  icon: const Icon(Icons.volume_up, color: AppTheme.accent),
                  label: const Text(
                    'Replay',
                    style: TextStyle(color: AppTheme.accent, fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Navigation buttons
              Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: Semantics(
                        label: 'Previous step',
                        button: true,
                        child: OutlinedButton(
                          onPressed: _previous,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.onSurface,
                            side: const BorderSide(color: AppTheme.surfaceVariant),
                            minimumSize: const Size(0, 60),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Back', style: TextStyle(fontSize: 18)),
                        ),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Semantics(
                      label: isLast ? 'Get started' : 'Next step',
                      button: true,
                      child: ElevatedButton(
                        onPressed: _next,
                        child: Text(
                          isLast ? 'Get Started' : 'Next',
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Skip
              if (!isLast)
                Semantics(
                  label: 'Skip onboarding',
                  button: true,
                  child: TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: AppTheme.onSurface, fontSize: 16),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingStep {
  final String emoji;
  final String title;
  final String body;
  final String speech;
  const _OnboardingStep({
    required this.emoji,
    required this.title,
    required this.body,
    required this.speech,
  });
}
