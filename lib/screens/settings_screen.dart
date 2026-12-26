import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/local_storage_service.dart';
import '../services/text_to_speech_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocalStorageService _storage = LocalStorageService();
  final TextToSpeechService _tts = TextToSpeechService();
  final _apiKeyController = TextEditingController();

  AppSettings _settings = const AppSettings();
  bool _loading = true;
  bool _apiKeyVisible = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await _storage.loadSettings();
    if (mounted) {
      setState(() {
        _settings = s;
        _apiKeyController.text = s.visionApiKey;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    await _storage.saveSettings(_settings);
    await _tts.updateSettings(
      rate: _settings.speechRate,
      pitch: _settings.speechPitch,
      volume: _settings.speechVolume,
      language: _settings.speechLanguage,
    );
  }

  void _saveApiKey(String key) {
    _update(_settings.copyWith(visionApiKey: key.trim()));
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Clear All Data', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will delete all stored belongings, activity history and settings. Are you sure?',
          style: TextStyle(color: AppTheme.onSurface),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _storage.clearAllData();
      await _tts.speak('All data cleared.');
      await _load();
    }
  }

  Future<void> _testSpeech() async {
    await _tts.speak(
      'Speech test. Rate: ${(_settings.speechRate * 10).round() / 10}. '
      'Pitch: ${(_settings.speechPitch * 10).round() / 10}. '
      'Volume: ${(_settings.speechVolume * 10).round() / 10}.',
    );
  }

  void _update(AppSettings updated) {
    setState(() => _settings = updated);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Scene Description (Cloud Vision API) ────────────────────────
          _sectionHeader('Scene Description'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Google Gemini API Key',
                    style: TextStyle(color: Colors.white, fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enter your free Gemini API key for accurate scene '
                    'descriptions. Gemini can identify specific objects like '
                    'laptops, keyboards, mosquito bats and describe people, '
                    'colours and positions.\n\n'
                    'Free tier: 15 requests/minute, 1500 requests/day.\n'
                    'No credit card needed. No 2-step verification needed.',
                    style: TextStyle(color: AppTheme.onSurface, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: 'Google Cloud Vision API key input field',
                    child: TextField(
                      controller: _apiKeyController,
                      obscureText: !_apiKeyVisible,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'Paste API key here',
                        hintStyle: const TextStyle(color: Colors.white38),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: _settings.visionApiKey.isNotEmpty
                                ? AppTheme.success
                                : Colors.white38,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: AppTheme.accent),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                _apiKeyVisible
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: Colors.white54,
                              ),
                              onPressed: () =>
                                  setState(() => _apiKeyVisible = !_apiKeyVisible),
                              tooltip: _apiKeyVisible ? 'Hide key' : 'Show key',
                            ),
                            if (_settings.visionApiKey.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear, color: AppTheme.error),
                                onPressed: () {
                                  _apiKeyController.clear();
                                  _saveApiKey('');
                                },
                                tooltip: 'Clear key',
                              ),
                          ],
                        ),
                      ),
                      onChanged: _saveApiKey,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        _settings.visionApiKey.isNotEmpty
                            ? Icons.check_circle
                            : Icons.info_outline,
                        color: _settings.visionApiKey.isNotEmpty
                            ? AppTheme.success
                            : Colors.white38,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _settings.visionApiKey.isNotEmpty
                              ? 'API key saved. Rich scene descriptions enabled.'
                              : 'No API key — using offline model (limited accuracy).',
                          style: TextStyle(
                            color: _settings.visionApiKey.isNotEmpty
                                ? AppTheme.success
                                : Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // How to get key instructions
                  const ExpansionTile(
                    title: Text(
                      'How to get a free API key (2 minutes)',
                      style: TextStyle(color: AppTheme.accent, fontSize: 14),
                    ),
                    iconColor: AppTheme.accent,
                    collapsedIconColor: AppTheme.accent,
                    children: const [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          '1. Open this link in your browser:\n'
                          '   aistudio.google.com/apikey\n\n'
                          '2. Sign in with any Google account\n'
                          '3. Click "Create API Key"\n'
                          '4. Copy the key (starts with AIza...)\n'
                          '5. Paste it in the box above\n\n'
                          'That\'s it! No credit card, no 2-step\n'
                          'verification, no project setup needed.\n\n'
                          'Free: 1500 requests per day.',
                          style: TextStyle(color: AppTheme.onSurface, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Speech ────────────────────────────────────────────────────────
          _sectionHeader('Speech'),
          _sliderTile(
            label: 'Speech Rate',
            value: _settings.speechRate,
            min: 0.1, max: 1.0, divisions: 9,
            semanticLabel: 'Speech rate: ${(_settings.speechRate * 10).round() / 10}',
            onChanged: (v) => _update(_settings.copyWith(speechRate: v)),
          ),
          _sliderTile(
            label: 'Speech Pitch',
            value: _settings.speechPitch,
            min: 0.5, max: 2.0, divisions: 15,
            semanticLabel: 'Speech pitch: ${(_settings.speechPitch * 10).round() / 10}',
            onChanged: (v) => _update(_settings.copyWith(speechPitch: v)),
          ),
          _sliderTile(
            label: 'Volume',
            value: _settings.speechVolume,
            min: 0.1, max: 1.0, divisions: 9,
            semanticLabel: 'Speech volume: ${(_settings.speechVolume * 10).round() / 10}',
            onChanged: (v) => _update(_settings.copyWith(speechVolume: v)),
          ),
          Semantics(
            label: 'Test speech button',
            button: true,
            child: ElevatedButton.icon(
              onPressed: _testSpeech,
              icon: const Icon(Icons.volume_up),
              label: const Text('Test Speech'),
            ),
          ),
          const SizedBox(height: 8),

          // ── Camera ────────────────────────────────────────────────────────
          _sectionHeader('Camera'),
          Semantics(
            label: 'Auto capture toggle. ${_settings.autoCapture ? "On" : "Off"}',
            child: SwitchListTile(
              title: const Text('Auto Capture', style: TextStyle(color: Colors.white)),
              subtitle: const Text(
                'Automatically capture when image quality is good',
                style: TextStyle(color: AppTheme.onSurface),
              ),
              value: _settings.autoCapture,
              activeColor: AppTheme.primary,
              onChanged: (v) => _update(_settings.copyWith(autoCapture: v)),
            ),
          ),

          // ── Privacy ───────────────────────────────────────────────────────
          _sectionHeader('Privacy & Data'),
          Semantics(
            label: 'Clear all data button',
            button: true,
            child: ElevatedButton.icon(
              onPressed: _clearAllData,
              icon: const Icon(Icons.delete_forever),
              label: const Text('Clear All Stored Data'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Replay onboarding tutorial',
            button: true,
            child: OutlinedButton.icon(
              onPressed: () async {
                _update(_settings.copyWith(onboardingCompleted: false));
                await _tts.speak('Onboarding will play on the next app launch.');
              },
              icon: const Icon(Icons.replay),
              label: const Text('Replay Onboarding'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.accent,
                side: const BorderSide(color: AppTheme.accent),
                minimumSize: const Size(double.infinity, 56),
              ),
            ),
          ),

          // ── About ─────────────────────────────────────────────────────────
          _sectionHeader('About'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Vision Verse',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(
                    'Voice-first AI assistant for blind and visually impaired users.\n'
                    'Version 1.0.0\n\n'
                    'Scene description uses Google Cloud Vision API (when key configured) '
                    'or ML Kit on-device models (offline fallback).',
                    style: TextStyle(color: AppTheme.onSurface),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(title, style: Theme.of(context).textTheme.labelLarge),
    );
  }

  Widget _sliderTile({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String semanticLabel,
    required ValueChanged<double> onChanged,
  }) {
    return Semantics(
      label: semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: const TextStyle(color: Colors.white)),
                Text(
                  value.toStringAsFixed(1),
                  style: const TextStyle(color: AppTheme.accent),
                ),
              ],
            ),
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: AppTheme.primary,
            inactiveColor: AppTheme.surfaceVariant,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
