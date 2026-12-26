import 'package:flutter/material.dart';
import '../models/belonging.dart';
import '../services/belongings_service.dart';
import '../services/text_to_speech_service.dart';
import '../services/speech_to_text_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/voice_button.dart';
import '../widgets/status_banner.dart';

class BelongingsScreen extends StatefulWidget {
  const BelongingsScreen({super.key});

  @override
  State<BelongingsScreen> createState() => _BelongingsScreenState();
}

class _BelongingsScreenState extends State<BelongingsScreen> {
  final BelongingsService _service = BelongingsService();
  final TextToSpeechService _tts = TextToSpeechService();
  final SpeechToTextService _stt = SpeechToTextService();
  final LocalStorageService _storage = LocalStorageService();

  List<Belonging> _items = [];
  bool _isListening = false;
  String _statusMessage = 'Say "where are my keys" or "remember my wallet is in my bag."';
  bool _hasError = false;
  bool _hasSuccess = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadItems();
    _stt.setCallbacks(
      onResult: _handleVoiceResult,
      onError: (e) {
        _setStatus(e, isError: true);
        Future.delayed(const Duration(seconds: 1), _restartListening);
      },
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _isListening = state == SpeechState.listening);
        if (state == SpeechState.idle) {
          Future.delayed(const Duration(milliseconds: 800), _restartListening);
        }
      },
    );
    await _tts.speak(
      'Belongings memory. You have ${_items.length} item${_items.length == 1 ? '' : 's'} stored. '
      'Say where are my keys, or remember my phone is on the table.',
    );
    _restartListening();
  }

  Future<void> _loadItems() async {
    final items = await _storage.loadBelongings();
    if (mounted) setState(() => _items = items);
  }

  void _restartListening() {
    if (!mounted || _isListening) return;
    _stt.startListening();
  }

  Future<void> _handleVoiceResult(String text) async {
    final t = text.toLowerCase().trim();

    // Find
    if (t.contains('where') || t.contains('find') || t.contains('locate')) {
      final item = t
          .replaceAll(RegExp(r'\b(where|is|are|my|find|locate|did i put|did i keep)\b'), '')
          .trim();
      final result = await _service.find(item.isEmpty ? t : item);
      await _tts.speak(result.message);
      _setStatus(result.message, isSuccess: result.success, isError: !result.success);
      return;
    }

    // Remember / update
    if (t.contains('remember') || t.contains('kept') || t.contains('put') ||
        t.contains('placed') || t.contains('left') || t.contains('update') ||
        t.contains('move')) {
      await _parseAndRemember(t, text);
      return;
    }

    // Forget
    if (t.contains('forget') || t.contains('delete') || t.contains('remove')) {
      final item = t
          .replaceAll(RegExp(r'\b(forget|delete|remove|record|of|the|my)\b'), '')
          .trim();
      final result = await _service.forget(item);
      await _tts.speak(result.message);
      _setStatus(result.message, isSuccess: result.success);
      await _loadItems();
      return;
    }

    // List
    if (t.contains('list') || t.contains('all items') || t.contains('show all')) {
      final result = await _service.listAll();
      await _tts.speak(result.message);
      _setStatus(result.message, isSuccess: true);
      return;
    }

    // Help
    if (t.contains('help')) {
      await _tts.speak(
        'You can say: where are my keys, '
        'remember my wallet is in my bag, '
        'forget my charger, or list all items.',
      );
      return;
    }

    await _tts.speak(
      'I didn\'t understand. Try: where are my keys, or remember my glasses are on the table.',
    );
  }

  Future<void> _parseAndRemember(String lower, String original) async {
    // Try to extract item and location
    // Pattern: "[item] is/are/in/on [location]"
    String item = '';
    String location = '';

    final pattern = RegExp(
      r'(?:my|the)?\s*([a-z\s]+?)\s+(?:is|are|in|on|at|inside|near|under)\s+(?:the|my|a)?\s*([a-z\s]+)',
    );
    final match = pattern.firstMatch(lower);
    if (match != null) {
      item = match.group(1)?.trim() ?? '';
      location = match.group(2)?.trim() ?? '';
    }

    if (item.isEmpty || location.isEmpty) {
      await _tts.speak(
        'I need both the item and where you kept it. '
        'For example: my keys are in the top drawer.',
      );
      _setStatus('Please specify item and location.', isError: true);
      return;
    }

    final result = await _service.remember(item, location);
    await _tts.speak(result.message);
    _setStatus(result.message, isSuccess: result.success);
    await _loadItems();
  }

  void _setStatus(String msg, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = msg;
      _hasError = isError;
      _hasSuccess = isSuccess;
    });
  }

  Future<void> _showAddDialog() async {
    final itemCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Add Item', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: itemCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Item name',
                labelStyle: TextStyle(color: AppTheme.onSurface),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: locCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Location',
                labelStyle: TextStyle(color: AppTheme.onSurface),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              if (itemCtrl.text.isNotEmpty && locCtrl.text.isNotEmpty) {
                final result = await _service.remember(itemCtrl.text, locCtrl.text);
                _setStatus(result.message, isSuccess: result.success);
                await _tts.speak(result.message);
                await _loadItems();
              }
            },
            child: const Text('Save', style: TextStyle(color: AppTheme.accent)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stt.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Belongings Memory'),
        actions: [
          Semantics(
            label: 'Add item',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.add),
              onPressed: _showAddDialog,
              tooltip: 'Add item',
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                VoiceButton(
                  isListening: _isListening,
                  onPressed: _isListening ? _stt.stopListening : _restartListening,
                ),
                const SizedBox(height: 12),
                StatusBanner(
                  message: _statusMessage,
                  isError: _hasError,
                  isSuccess: _hasSuccess,
                ),
              ],
            ),
          ),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.folder_open, size: 64, color: Colors.white38),
                        const SizedBox(height: 16),
                        Text(
                          'No items stored yet.\nSay "remember my keys are in the drawer."',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _items.length,
                    itemBuilder: (ctx, i) {
                      final b = _items[i];
                      return Semantics(
                        label: '${b.item} is in ${b.location}',
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.location_on, color: AppTheme.accent),
                            title: Text(b.item, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            subtitle: Text(b.location, style: const TextStyle(color: AppTheme.onSurface)),
                            trailing: Semantics(
                              label: 'Delete ${b.item}',
                              button: true,
                              child: IconButton(
                                icon: const Icon(Icons.delete_outline, color: AppTheme.error),
                                onPressed: () async {
                                  final result = await _service.forget(b.item);
                                  _setStatus(result.message, isSuccess: result.success);
                                  await _tts.speak(result.message);
                                  await _loadItems();
                                },
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
