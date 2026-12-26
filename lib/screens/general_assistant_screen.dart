import 'dart:async';
import 'package:flutter/material.dart';
import '../services/general_assistant_service.dart';
import '../services/text_to_speech_service.dart';
import '../services/speech_to_text_service.dart';
import '../theme/app_theme.dart';
import '../widgets/voice_button.dart';
import '../widgets/status_banner.dart';

/// A conversation entry shown in the chat list.
class _ConversationEntry {
  final String text;
  final bool isUser;
  final String? sourceLabel;

  const _ConversationEntry({
    required this.text,
    required this.isUser,
    this.sourceLabel,
  });
}

/// General Voice Assistant screen — voice-first conversational Q&A.
///
/// The user speaks a question; the service answers and speaks the response.
/// All navigation and control commands (Repeat, Stop, Go home, Continue)
/// work from within this screen.
class GeneralAssistantScreen extends StatefulWidget {
  const GeneralAssistantScreen({super.key});

  @override
  State<GeneralAssistantScreen> createState() => _GeneralAssistantScreenState();
}

class _GeneralAssistantScreenState extends State<GeneralAssistantScreen> {
  final TextToSpeechService _tts = TextToSpeechService();
  final SpeechToTextService _stt = SpeechToTextService();
  final GeneralAssistantService _assistant = GeneralAssistantService();

  final List<_ConversationEntry> _conversation = [];
  final ScrollController _scrollCtrl = ScrollController();

  bool _isListening = false;
  bool _isThinking = false;
  String _statusMessage = 'Ask me anything. Double-tap or press the microphone.';
  bool _hasError = false;

  // Double-tap detection
  DateTime? _lastTap;
  static const Duration _doubleTapWindow = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _stt.setCallbacks(
      onResult: _handleQuestion,
      onError: (err) {
        _setStatus('Microphone error. Tap to try again.', isError: true);
        Future.delayed(const Duration(seconds: 1), _restartListening);
      },
      onStateChange: (state) {
        if (!mounted) return;
        setState(() => _isListening = state == SpeechState.listening);
        if (state == SpeechState.idle && !_isThinking) {
          Future.delayed(const Duration(milliseconds: 700), _restartListening);
        }
      },
    );

    await _tts.speak(
      'General Assistant ready. Ask me anything — about science, history, '
      'maths, technology, or any topic you\'re curious about. '
      'I will search Wikipedia when needed. '
      'Say Go home to return to the main screen.',
    );
    _restartListening();
  }

  void _restartListening() {
    if (!mounted || _isThinking || _isListening) return;
    _stt.startListening();
  }

  Future<void> _handleQuestion(String text) async {
    if (!mounted) return;
    final q = text.trim();
    if (q.isEmpty) return;

    // ── In-screen control commands ─────────────────────────────────────────
    final lower = q.toLowerCase();

    if (_matchesAny(lower, ['go home', 'home', 'exit', 'back', 'close'])) {
      await _tts.speak('Returning to home screen.');
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (_matchesAny(lower, ['stop', 'stop speaking', 'quiet', 'silence', 'mute'])) {
      await _tts.stop();
      _setStatus('Stopped.');
      _restartListening();
      return;
    }
    if (_matchesAny(lower, ['repeat', 'say again', 'say that again'])) {
      await _tts.repeatLast();
      _restartListening();
      return;
    }
    if (_matchesAny(lower, ['continue', 'go on', 'resume'])) {
      // Re-speak last answer
      final last = _assistant.lastAnswer;
      if (last.isNotEmpty) {
        await _tts.speak(last);
      } else {
        await _tts.speak('Nothing to continue. Please ask a question.');
      }
      _restartListening();
      return;
    }

    // ── Actual question ────────────────────────────────────────────────────
    setState(() {
      _isThinking = true;
      _conversation.add(_ConversationEntry(text: q, isUser: true));
      _statusMessage = 'Thinking…';
      _hasError = false;
    });
    _scrollToBottom();

    // Announce we are processing
    await _tts.speak('Searching…', interrupt: false);

    final result = await _assistant.answer(q);

    if (!mounted) return;

    setState(() {
      _isThinking = false;
      _conversation.add(_ConversationEntry(
        text: result.answer,
        isUser: false,
        sourceLabel: result.sourceLabel,
      ));
      _statusMessage = result.isOfflineMessage
          ? 'Offline — limited answers available.'
          : 'Ask a follow-up or a new question.';
      _hasError = result.isOfflineMessage;
    });
    _scrollToBottom();

    await _tts.speak(result.answer);
    if (result.usedInternet) {
      await _tts.speak('From Wikipedia.', interrupt: false);
    }

    _restartListening();
  }

  void _setStatus(String msg, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = msg;
      _hasError = isError;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool _matchesAny(String text, List<String> patterns) =>
      patterns.any((p) => text.contains(p));

  void _handleBodyTap() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) <= _doubleTapWindow) {
      _lastTap = null;
      if (_isListening) {
        _stt.stopListening();
      } else {
        _restartListening();
      }
    } else {
      _lastTap = now;
    }
  }

  @override
  void dispose() {
    _stt.stopListening();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ask Anything'),
        leading: Semantics(
          label: 'Go back to home screen',
          button: true,
          child: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _tts.speak('Returning home.');
              Navigator.of(context).pop();
            },
          ),
        ),
        actions: [
          Semantics(
            label: 'Clear conversation history',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Clear',
              onPressed: () {
                _assistant.clearHistory();
                setState(() => _conversation.clear());
                _tts.speak('Conversation cleared.');
              },
            ),
          ),
        ],
      ),
      body: Semantics(
        label: 'General assistant screen. Double-tap to toggle listening.',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleBodyTap,
          child: Column(
            children: [
              // Conversation list
              Expanded(
                child: _conversation.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(12),
                        itemCount: _conversation.length,
                        itemBuilder: (_, i) => _buildBubble(_conversation[i]),
                      ),
              ),

              // Thinking indicator
              if (_isThinking)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.accent,
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Searching…',
                        style: TextStyle(color: AppTheme.accent, fontSize: 15),
                      ),
                    ],
                  ),
                ),

              // Status
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: StatusBanner(
                  message: _statusMessage,
                  isError: _hasError,
                ),
              ),

              // Voice button
              Padding(
                padding: const EdgeInsets.only(bottom: 20, top: 8),
                child: Column(
                  children: [
                    VoiceButton(
                      isListening: _isListening,
                      onPressed: () {
                        if (_isListening) {
                          _stt.stopListening();
                        } else {
                          _restartListening();
                        }
                      },
                      size: 80,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isListening ? 'Listening…' : 'Tap to ask',
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Double-tap anywhere to toggle',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.help_outline, size: 72, color: AppTheme.accent),
            const SizedBox(height: 20),
            Text(
              'Ask me anything',
              style: Theme.of(context).textTheme.displayMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(
              'Examples:\n'
              '"What is artificial intelligence?"\n'
              '"What is 45 times 12?"\n'
              '"Convert 100 km to miles"\n'
              '"Tell me about the solar system"\n'
              '"What time is it?"',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.onSurface, fontSize: 16, height: 1.7),
            ),
            const SizedBox(height: 16),
            const Text(
              'Say "Go home" to return.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBubble(_ConversationEntry entry) {
    final isUser = entry.isUser;
    return Semantics(
      label: isUser ? 'You asked: ${entry.text}' : 'Answer: ${entry.text}',
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82,
          ),
          decoration: BoxDecoration(
            color: isUser ? AppTheme.primary : AppTheme.surfaceVariant,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isUser ? 16 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.text,
                style: TextStyle(
                  color: isUser ? Colors.white : AppTheme.onSurface,
                  fontSize: 16,
                  height: 1.4,
                ),
              ),
              if (!isUser && entry.sourceLabel != null) ...[
                const SizedBox(height: 6),
                Text(
                  entry.sourceLabel!,
                  style: const TextStyle(
                    color: AppTheme.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
