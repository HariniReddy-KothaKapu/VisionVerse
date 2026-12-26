import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Result from the General Assistant.
class AssistantResult {
  final String answer;
  final String? sourceLabel; // e.g. "Wikipedia", "Local", "Math"
  final bool usedInternet;
  final bool isOfflineMessage;

  const AssistantResult({
    required this.answer,
    this.sourceLabel,
    this.usedInternet = false,
    this.isOfflineMessage = false,
  });
}

/// General Voice Assistant Service.
///
/// Strategy (no paid APIs, no keys):
///
/// 1. LOCAL LAYER — handles instantly offline:
///    - Basic maths (e.g. "what is 24 times 7")
///    - Current date/time
///    - Unit conversions (km to miles, Celsius to Fahrenheit, etc.)
///    - Simple definitions stored locally (AI, ML, etc.)
///    - App self-awareness ("what can you do")
///
/// 2. WIKIPEDIA API (free, no key) — for general knowledge:
///    Endpoint: https://en.wikipedia.org/api/rest_v1/page/summary/{topic}
///    Returns a plain-text extract of 1–3 sentences.
///    Falls back gracefully when offline or topic not found.
///
/// 3. CONVERSATION CONTEXT — last question/answer stored for follow-ups
///    like "tell me more", "repeat", "what did you say".
///
/// Weather: The service clearly explains it cannot give live weather without
/// a weather API, and guides the user to ask a smart speaker instead.
class GeneralAssistantService {
  static final GeneralAssistantService _instance =
      GeneralAssistantService._internal();
  factory GeneralAssistantService() => _instance;
  GeneralAssistantService._internal();

  static const Duration _httpTimeout = Duration(seconds: 8);

  // Conversation context
  String _lastQuestion = '';
  String _lastAnswer = '';
  List<String> _conversationHistory = [];
  static const int _maxHistory = 10;

  String get lastAnswer => _lastAnswer;

  // ── Main entry point ────────────────────────────────────────────────────

  Future<AssistantResult> answer(String question) async {
    final q = question.trim();
    if (q.isEmpty) {
      return const AssistantResult(
        answer: 'I didn\'t catch that. Please ask your question again.',
      );
    }

    _lastQuestion = q;

    // 1. Follow-up / conversation commands
    final followUp = _handleFollowUp(q);
    if (followUp != null) return followUp;

    // 2. Local instant answers (no internet needed)
    final local = _handleLocally(q);
    if (local != null) {
      _storeAnswer(q, local.answer);
      return local;
    }

    // 3. Wikipedia for knowledge questions
    return await _askWikipedia(q);
  }

  // ── Follow-up handling ───────────────────────────────────────────────────

  AssistantResult? _handleFollowUp(String q) {
    final lower = q.toLowerCase();

    if (_matchesAny(lower, ['repeat', 'say again', 'what did you say'])) {
      if (_lastAnswer.isNotEmpty) {
        return AssistantResult(answer: _lastAnswer, sourceLabel: 'Repeat');
      }
      return const AssistantResult(
          answer: 'I haven\'t answered anything yet. Please ask a question.');
    }

    if (_matchesAny(lower, ['tell me more', 'more details', 'explain more',
        'continue', 'go on', 'elaborate'])) {
      if (_lastQuestion.isNotEmpty) {
        // Re-query Wikipedia for a fuller extract
        return null; // fall through to Wikipedia
      }
      return const AssistantResult(
          answer: 'Please ask a question first and I\'ll give you more details.');
    }

    return null;
  }

  // ── Local instant answers ────────────────────────────────────────────────

  AssistantResult? _handleLocally(String q) {
    final lower = q.toLowerCase();

    // App capability question
    if (_matchesAny(lower, ['what can you do', 'your features', 'help me',
        'how do you work', 'what are your features'])) {
      return const AssistantResult(
        answer: 'I am Vision Verse, a voice assistant for visually impaired users. '
            'I can describe your surroundings, read text, identify Indian currency, '
            'read bus displays, read medicine labels, recognize faces, '
            'remember where you kept your belongings, check for obstacles, '
            'and answer general knowledge questions. '
            'Say Help to hear all commands.',
        sourceLabel: 'App',
      );
    }

    // What time / date
    if (_matchesAny(lower, ['what time', 'current time', 'what is the time'])) {
      final now = DateTime.now();
      final hour = now.hour > 12 ? now.hour - 12 : (now.hour == 0 ? 12 : now.hour);
      final min = now.minute.toString().padLeft(2, '0');
      final ampm = now.hour >= 12 ? 'PM' : 'AM';
      return AssistantResult(
        answer: 'The current time is $hour:$min $ampm.',
        sourceLabel: 'Local',
      );
    }

    if (_matchesAny(lower, ['what date', 'today\'s date', 'what is today',
        'what day is it', 'what is the date'])) {
      final now = DateTime.now();
      const months = ['January','February','March','April','May','June',
          'July','August','September','October','November','December'];
      const days = ['Sunday','Monday','Tuesday','Wednesday',
          'Thursday','Friday','Saturday'];
      return AssistantResult(
        answer: 'Today is ${days[now.weekday % 7]}, '
            '${months[now.month - 1]} ${now.day}, ${now.year}.',
        sourceLabel: 'Local',
      );
    }

    // Weather — be honest
    if (_matchesAny(lower, ['weather', 'temperature outside', 'will it rain',
        'is it hot', 'forecast'])) {
      return const AssistantResult(
        answer: 'I don\'t have access to live weather data. '
            'For current weather, please ask Google Assistant, Alexa, or Siri, '
            'or check a weather app. I can answer general knowledge questions instead.',
        sourceLabel: 'Local',
      );
    }

    // Maths
    final mathResult = _tryMath(lower);
    if (mathResult != null) return mathResult;

    // Unit conversions
    final convResult = _tryConversion(lower);
    if (convResult != null) return convResult;

    // Common quick definitions
    final def = _tryQuickDefinition(lower);
    if (def != null) return def;

    return null; // not handled locally
  }

  // ── Maths ────────────────────────────────────────────────────────────────

  AssistantResult? _tryMath(String q) {
    // Supports: "what is X plus/minus/times/divided by Y"
    //           "what is X + Y"  etc.
    const numPattern = r'(\d+(?:\.\d+)?)';
    final ops = {
      r'plus|\+': (double a, double b) => a + b,
      r'minus|\-': (double a, double b) => a - b,
      r'times|multiplied by|\*|x': (double a, double b) => a * b,
      r'divided by|÷|\/': (double a, double b) => b != 0 ? a / b : double.nan,
      r'percent of': (double a, double b) => (a / 100) * b,
      r'squared': null, // handled separately
    };

    // Square
    final squareRe = RegExp(r'(\d+(?:\.\d+)?)\s*squared');
    final sqMatch = squareRe.firstMatch(q);
    if (sqMatch != null) {
      final n = double.tryParse(sqMatch.group(1)!);
      if (n != null) {
        final result = n * n;
        return AssistantResult(
          answer: '${_fmt(n)} squared is ${_fmt(result)}.',
          sourceLabel: 'Maths',
        );
      }
    }

    // Square root
    final sqrtRe = RegExp(r'square root of\s*(\d+(?:\.\d+)?)');
    final sqrtMatch = sqrtRe.firstMatch(q);
    if (sqrtMatch != null) {
      final n = double.tryParse(sqrtMatch.group(1)!);
      if (n != null && n >= 0) {
        return AssistantResult(
          answer: 'The square root of ${_fmt(n)} is ${_fmt(math.sqrt(n))}.',
          sourceLabel: 'Maths',
        );
      }
    }

    for (final entry in ops.entries) {
      if (entry.value == null) continue;
      final re = RegExp('$numPattern\\s*(?:${entry.key})\\s*$numPattern');
      final m = re.firstMatch(q);
      if (m != null) {
        final a = double.tryParse(m.group(1)!);
        final b = double.tryParse(m.group(2)!);
        if (a != null && b != null) {
          final result = entry.value!(a, b);
          if (result.isNaN) {
            return const AssistantResult(
              answer: 'Division by zero is undefined.',
              sourceLabel: 'Maths',
            );
          }
          return AssistantResult(
            answer: '${_fmt(a)} ${_opName(entry.key)} ${_fmt(b)} equals ${_fmt(result)}.',
            sourceLabel: 'Maths',
          );
        }
      }
    }
    return null;
  }

  String _fmt(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(4);

  String _opName(String opPattern) {
    if (opPattern.contains('plus')) return 'plus';
    if (opPattern.contains('minus')) return 'minus';
    if (opPattern.contains('times')) return 'times';
    if (opPattern.contains('divided')) return 'divided by';
    if (opPattern.contains('percent')) return 'percent of';
    return 'operated on';
  }

  // ── Unit conversions ─────────────────────────────────────────────────────

  AssistantResult? _tryConversion(String q) {
    // km to miles
    var m = RegExp(r'(\d+(?:\.\d+)?)\s*(?:km|kilometers?|kilometres?)\s+(?:to|in)\s+miles').firstMatch(q);
    if (m != null) {
      final km = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(km)} kilometres is ${_fmt(km * 0.621371)} miles.', sourceLabel: 'Conversion');
    }
    // miles to km
    m = RegExp(r'(\d+(?:\.\d+)?)\s*miles?\s+(?:to|in)\s+(?:km|kilometers?|kilometres?)').firstMatch(q);
    if (m != null) {
      final mi = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(mi)} miles is ${_fmt(mi * 1.60934)} kilometres.', sourceLabel: 'Conversion');
    }
    // Celsius to Fahrenheit
    m = RegExp(r'(\d+(?:\.\d+)?)\s*(?:degrees?\s*)?(?:celsius|centigrade|°c)\s+(?:to|in)\s+fahrenheit').firstMatch(q);
    if (m != null) {
      final c = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(c)}°C is ${_fmt(c * 9 / 5 + 32)}°F.', sourceLabel: 'Conversion');
    }
    // Fahrenheit to Celsius
    m = RegExp(r'(\d+(?:\.\d+)?)\s*(?:degrees?\s*)?(?:fahrenheit|°f)\s+(?:to|in)\s+celsius').firstMatch(q);
    if (m != null) {
      final f = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(f)}°F is ${_fmt((f - 32) * 5 / 9)}°C.', sourceLabel: 'Conversion');
    }
    // kg to pounds
    m = RegExp(r'(\d+(?:\.\d+)?)\s*(?:kg|kilograms?)\s+(?:to|in)\s+(?:pounds?|lbs?)').firstMatch(q);
    if (m != null) {
      final kg = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(kg)} kilograms is ${_fmt(kg * 2.20462)} pounds.', sourceLabel: 'Conversion');
    }
    // metres to feet
    m = RegExp(r'(\d+(?:\.\d+)?)\s*(?:m|meters?|metres?)\s+(?:to|in)\s+(?:feet|foot|ft)').firstMatch(q);
    if (m != null) {
      final mt = double.parse(m.group(1)!);
      return AssistantResult(answer: '${_fmt(mt)} metres is ${_fmt(mt * 3.28084)} feet.', sourceLabel: 'Conversion');
    }
    return null;
  }

  // ── Quick local definitions ───────────────────────────────────────────────

  static const Map<String, String> _localDefs = {
    'artificial intelligence': 'Artificial Intelligence, or AI, is the simulation of human intelligence by computers. It includes machine learning, speech recognition, computer vision, and natural language processing.',
    'machine learning': 'Machine learning is a branch of AI where computers learn from data to make predictions or decisions without being explicitly programmed for each task.',
    'deep learning': 'Deep learning is a type of machine learning that uses neural networks with many layers to learn complex patterns from large amounts of data.',
    'neural network': 'A neural network is a computing system inspired by the human brain. It consists of connected layers of nodes that process information to recognise patterns.',
    'internet of things': 'The Internet of Things, or IoT, refers to everyday devices connected to the internet, like smart home appliances, that can collect and share data.',
    'blockchain': 'A blockchain is a digital ledger that records transactions across many computers in a way that cannot be altered. It is the technology behind cryptocurrencies like Bitcoin.',
    'cloud computing': 'Cloud computing means storing and accessing data and programs over the internet instead of a local computer or server.',
    'talkback': 'TalkBack is Android\'s built-in screen reader. It speaks aloud everything on the screen to help blind and visually impaired users navigate their phone.',
    'ocr': 'OCR stands for Optical Character Recognition. It is technology that converts images of text into readable digital text.',
    'vision verse': 'Vision Verse is a voice-first Android app designed for blind and visually impaired users. It can describe surroundings, read text, identify currency, recognize faces, and answer questions.',
  };

  AssistantResult? _tryQuickDefinition(String q) {
    for (final entry in _localDefs.entries) {
      if (q.contains(entry.key) ||
          q.contains('what is ${entry.key}') ||
          q.contains('define ${entry.key}') ||
          q.contains('explain ${entry.key}')) {
        return AssistantResult(
          answer: entry.value,
          sourceLabel: 'Local',
        );
      }
    }
    return null;
  }

  // ── Wikipedia API ────────────────────────────────────────────────────────

  Future<AssistantResult> _askWikipedia(String question) async {
    final topic = _extractTopic(question);
    if (topic.isEmpty) {
      return const AssistantResult(
        answer: 'I\'m not sure what you\'re asking about. '
            'Try asking like: "What is photosynthesis?" or '
            '"Tell me about the solar system."',
      );
    }

    try {
      final encoded = Uri.encodeComponent(topic);
      final url = Uri.parse(
          'https://en.wikipedia.org/api/rest_v1/page/summary/$encoded');
      final response = await http.get(
        url,
        headers: {'Accept': 'application/json'},
      ).timeout(_httpTimeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final type = data['type'] as String? ?? '';

        // Disambiguation page — not useful
        if (type == 'disambiguation') {
          return AssistantResult(
            answer: '$topic refers to multiple things. '
                'Could you be more specific? For example, say '
                '"What is $topic in science" or "What is $topic in history."',
            sourceLabel: 'Wikipedia',
            usedInternet: true,
          );
        }

        final extract = data['extract'] as String? ?? '';
        if (extract.trim().isEmpty) {
          return _noResult(topic);
        }

        // Take the first 2–3 sentences to keep TTS concise
        final sentences = _firstNSentences(extract, 3);
        final answer = sentences.trim();
        _storeAnswer(question, answer);
        return AssistantResult(
          answer: answer,
          sourceLabel: 'Wikipedia',
          usedInternet: true,
        );
      } else if (response.statusCode == 404) {
        // Try a search-based fallback
        return await _wikipediaSearch(question, topic);
      } else {
        return _noResult(topic);
      }
    } on TimeoutException {
      return const AssistantResult(
        answer: 'The request timed out. '
            'Please check your internet connection and try again. '
            'I can still answer maths, conversions, and offline questions.',
        isOfflineMessage: true,
      );
    } catch (e) {
      debugPrint('Wikipedia error: $e');
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        return const AssistantResult(
          answer: 'I\'m offline right now and can\'t look that up. '
              'I can answer maths, unit conversions, and the current time without internet. '
              'Please connect to Wi-Fi to ask general knowledge questions.',
          isOfflineMessage: true,
        );
      }
      return _noResult(topic);
    }
  }

  /// Fallback: use Wikipedia search API when exact-title lookup fails.
  Future<AssistantResult> _wikipediaSearch(String question, String topic) async {
    try {
      final encoded = Uri.encodeComponent(topic);
      final url = Uri.parse(
          'https://en.wikipedia.org/w/api.php'
          '?action=opensearch&search=$encoded&limit=1&format=json');
      final response = await http.get(url).timeout(_httpTimeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List<dynamic>;
        final titles = data[1] as List<dynamic>;
        if (titles.isNotEmpty) {
          final firstTitle = titles[0] as String;
          // Recurse once with the found title
          final encoded2 = Uri.encodeComponent(firstTitle);
          final url2 = Uri.parse(
              'https://en.wikipedia.org/api/rest_v1/page/summary/$encoded2');
          final resp2 = await http.get(url2,
              headers: {'Accept': 'application/json'}).timeout(_httpTimeout);
          if (resp2.statusCode == 200) {
            final d2 = jsonDecode(resp2.body) as Map<String, dynamic>;
            final extract = d2['extract'] as String? ?? '';
            if (extract.isNotEmpty) {
              final answer = _firstNSentences(extract, 3).trim();
              _storeAnswer(question, answer);
              return AssistantResult(
                answer: answer,
                sourceLabel: 'Wikipedia',
                usedInternet: true,
              );
            }
          }
        }
      }
    } catch (_) {}
    return _noResult(topic);
  }

  AssistantResult _noResult(String topic) {
    return AssistantResult(
      answer: 'I couldn\'t find information about "$topic". '
          'Try rephrasing, or ask something like "What is $topic?"',
    );
  }

  // ── Topic extraction ─────────────────────────────────────────────────────

  /// Strips question words and filler to extract a search-able topic.
  String _extractTopic(String question) {
    var q = question.toLowerCase().trim();

    // Remove trailing punctuation
    q = q.replaceAll(RegExp(r'[?!.]+$'), '').trim();

    // Strip common question prefixes
    final prefixes = [
      'what is a ', 'what is an ', 'what is the ', 'what is ',
      'what are ', 'who is ', 'who was ', 'who are ',
      'tell me about ', 'explain ', 'define ',
      'describe ', 'how does ', 'how do ', 'how is ',
      'can you explain ', 'please explain ',
      'i want to know about ', 'give me information about ',
      'what do you know about ', 'information about ',
    ];

    for (final prefix in prefixes) {
      if (q.startsWith(prefix)) {
        q = q.substring(prefix.length).trim();
        break;
      }
    }

    // Remove trailing filler
    q = q.replaceAll(RegExp(r'\s*(please|thanks|thank you)$'), '').trim();

    return q;
  }

  /// Returns the first N sentences of text.
  String _firstNSentences(String text, int n) {
    // Split on sentence-ending punctuation followed by whitespace
    final sentenceRe = RegExp(r'(?<=[.!?])\s+');
    final sentences = text.split(sentenceRe).where((s) => s.trim().isNotEmpty).toList();
    if (sentences.length <= n) return text;
    return sentences.take(n).join(' ');
  }

  bool _matchesAny(String text, List<String> patterns) =>
      patterns.any((p) => text.contains(p));

  void _storeAnswer(String question, String answer) {
    _lastAnswer = answer;
    _conversationHistory.add('Q: $question');
    _conversationHistory.add('A: $answer');
    if (_conversationHistory.length > _maxHistory * 2) {
      _conversationHistory = _conversationHistory
          .sublist(_conversationHistory.length - _maxHistory * 2);
    }
  }

  void clearHistory() {
    _conversationHistory.clear();
    _lastQuestion = '';
    _lastAnswer = '';
  }
}
