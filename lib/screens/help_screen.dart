import 'package:flutter/material.dart';
import '../services/text_to_speech_service.dart';
import '../theme/app_theme.dart';

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final TextToSpeechService _tts = TextToSpeechService();

  static const String _fullHelpText =
      'Vision Verse — available voice commands. '
      'Camera features: Say Describe surroundings to describe the scene. '
      'Say Identify object or What is this to identify objects. '
      'Say Read text to extract and read text from signs or documents. '
      'Say Identify currency to recognize Indian banknotes. '
      'Say Check obstacles to check what is ahead. '
      'Face features: Say Enroll face to register a person by name. '
      'Say Who is this to recognize an enrolled person. '
      'Say List people to hear enrolled names. '
      'Say Forget person followed by the name to remove them. '
      'General Assistant: Say Ask anything or open assistant to enter the general Q and A mode. '
      'Or just ask a question directly like: What is artificial intelligence, or What is 25 times 4. '
      'Belongings: Say Remember my keys are in the drawer to store a location. '
      'Say Where are my keys to find a stored item. '
      'Say Forget my charger to delete a record. '
      'Say List all items to hear everything stored. '
      'Camera controls: Say Capture photo to take a picture. '
      'Say Retake photo to try again. '
      'Say Cancel to exit. '
      'General: Say Help to hear commands. '
      'Say Repeat to hear the last result again. '
      'Say Stop speaking to stop speech. '
      'Say Go home to return to the home screen. '
      'Tip: Double-tap anywhere on the home screen to start or stop listening.';

  @override
  void initState() {
    super.initState();
    _tts.speak(_fullHelpText);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Commands'),
        actions: [
          Semantics(
            label: 'Read help aloud',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.volume_up),
              onPressed: () => _tts.speak(_fullHelpText),
              tooltip: 'Read aloud',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _HelpSection(
            title: '📷 Camera Features',
            commands: [
              '"Describe surroundings" — Describe the scene in detail',
              '"Identify object" / "What is this?" — Identify objects',
              '"Read text" — OCR from signs, pages, labels',
              '"Identify currency" — Recognize Indian banknotes',
              '"Check obstacles" — Experimental obstacle detection',
            ],
          ),
          _HelpSection(
            title: '👤 Face Recognition',
            commands: [
              '"Enroll face" — Register a new person by name',
              '"Enroll face John" — Register John directly',
              '"Who is this?" — Identify an enrolled person',
              '"List people" — Hear all enrolled names',
              '"Forget person John" — Remove John\'s face data',
            ],
          ),
          _HelpSection(
            title: '🤖 General Assistant',
            commands: [
              '"Ask anything" or "Open assistant" — Enter Q&A mode',
              '"What is artificial intelligence?"',
              '"What is 45 times 12?"',
              '"Convert 100 km to miles"',
              '"Tell me about the solar system"',
              '"What time is it?" / "What is today\'s date?"',
              '"Repeat" — Hear the last answer again',
              '"Stop" — Stop speaking',
              '"Go home" — Return to main screen',
              'Or just ask any question directly from the home screen!',
            ],
          ),
          _HelpSection(
            title: '🗂️ Belongings Memory',
            commands: [
              '"Remember my keys are in the drawer"',
              '"Where are my keys?"',
              '"Update my glasses location to bedside table"',
              '"Forget my charger"',
              '"List all items"',
            ],
          ),
          _HelpSection(
            title: '📷 Camera Controls',
            commands: [
              '"Capture photo" — Take a picture',
              '"Retake photo" — Try again',
              '"Cancel" — Exit the camera',
            ],
          ),
          _HelpSection(
            title: '🔊 Speech Controls',
            commands: [
              '"Repeat" — Hear the last result again',
              '"Stop speaking" — Stop speech immediately',
              '"Pause" — Pause speech',
              '"Resume" — Continue speech',
            ],
          ),
          _HelpSection(
            title: '🏠 Navigation',
            commands: [
              '"Go home" — Return to home screen',
              '"Help" — Hear this list',
              '"Cancel" — Cancel current operation',
              'Double-tap anywhere on home screen — Start or stop listening',
            ],
          ),
          SizedBox(height: 16),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '⚠️ Obstacle Check Limitation',
                    style: TextStyle(
                      color: AppTheme.warning,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'The obstacle check feature is experimental. It uses single-frame '
                    'object detection and cannot guarantee a safe path. '
                    'Always use your cane or guide dog for safe navigation.',
                    style: TextStyle(color: AppTheme.onSurface),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '💊 Medicine Label Note',
                    style: TextStyle(
                      color: AppTheme.error,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'This feature reads text from medicine labels. '
                    'It does not provide medical advice. '
                    'Always confirm with a doctor or pharmacist.',
                    style: TextStyle(color: AppTheme.onSurface),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpSection extends StatelessWidget {
  final String title;
  final List<String> commands;

  const _HelpSection({required this.title, required this.commands});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.accent,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...commands.map((cmd) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                label: cmd,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: AppTheme.primary, fontSize: 16)),
                    Expanded(
                      child: Text(
                        cmd,
                        style: const TextStyle(color: AppTheme.onSurface, fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }
}
