import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/activity_item.dart';
import '../services/local_storage_service.dart';
import '../services/text_to_speech_service.dart';
import '../theme/app_theme.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final LocalStorageService _storage = LocalStorageService();
  final TextToSpeechService _tts = TextToSpeechService();
  List<ActivityItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _storage.loadActivity();
    if (mounted) {
      setState(() {
        _items = items;
        _loading = false;
      });
    }
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Clear Activity', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Delete all activity history?',
          style: TextStyle(color: AppTheme.onSurface),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _storage.clearActivity();
      await _tts.speak('Activity history cleared.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recent Activity'),
        actions: [
          if (_items.isNotEmpty)
            Semantics(
              label: 'Clear all activity',
              button: true,
              child: IconButton(
                icon: const Icon(Icons.delete_sweep),
                onPressed: _clearAll,
                tooltip: 'Clear all',
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.history, size: 64, color: Colors.white38),
                      const SizedBox(height: 16),
                      Text(
                        'No activity yet.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: Colors.white54),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _items.length,
                  itemBuilder: (ctx, i) {
                    final item = _items[i];
                    return Semantics(
                      label: '${item.type.label}: ${item.result}',
                      child: Card(
                        child: ListTile(
                          leading: Text(
                            item.type.icon,
                            style: const TextStyle(fontSize: 28),
                          ),
                          title: Text(
                            item.type.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.result.length > 100
                                    ? '${item.result.substring(0, 100)}…'
                                    : item.result,
                                style: const TextStyle(color: AppTheme.onSurface),
                              ),
                              Text(
                                DateFormat('MMM d, h:mm a').format(item.timestamp),
                                style: TextStyle(
                                  color: AppTheme.onSurface.withOpacity(0.6),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          isThreeLine: true,
                          trailing: Semantics(
                            label: 'Speak result',
                            button: true,
                            child: IconButton(
                              icon: const Icon(Icons.volume_up, color: AppTheme.accent),
                              onPressed: () => _tts.speak(item.result),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
