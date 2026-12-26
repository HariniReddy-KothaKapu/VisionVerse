/// Identifies the user's intent from a spoken command string.
enum AppIntent {
  // Navigation
  goHome,
  help,
  repeat,
  cancel,
  stopSpeaking,

  // Camera features
  describeScene,
  identifyObject,
  readText,
  identifyCurrency,
  readBusDisplay,
  readMedicineLabel,
  checkObstacles,

  // Face features
  enrollFace,
  recognizeFace,
  listFaces,
  forgetFace,

  // General assistant
  askAssistant,

  // Belonging memory
  rememberBelonging,
  findBelonging,
  updateBelonging,
  forgetBelonging,
  listBelongings,

  // Camera controls
  capturePhoto,
  retakePhoto,

  // TTS controls
  pauseSpeech,
  resumeSpeech,

  // Misc
  unknown,
}

class IntentResult {
  final AppIntent intent;
  final String originalText;
  final Map<String, String> entities;

  IntentResult({
    required this.intent,
    required this.originalText,
    this.entities = const {},
  });

  @override
  String toString() => 'IntentResult(intent: $intent, text: $originalText)';
}

class IntentService {
  static final IntentService _instance = IntentService._internal();
  factory IntentService() => _instance;
  IntentService._internal();

  IntentResult recognize(String text) {
    final t = text.trim().toLowerCase();

    // Camera controls — retake must come BEFORE capture to avoid 'retake photo' matching 'take photo'
    if (_matchesAny(t, ['retake', 'try again', 'redo', 'another photo', 'retake photo'])) {
      return IntentResult(intent: AppIntent.retakePhoto, originalText: text);
    }
    if (_matchesAny(t, ['capture photo', 'capture now', 'take photo', 'take picture',
                         'shoot photo', 'take the photo', 'snap photo'])
        || (t.contains('capture') && !t.contains('retake'))
        || (t == 'shoot')) {
      return IntentResult(intent: AppIntent.capturePhoto, originalText: text);
    }

    // Navigation / controls — stopSpeaking before cancel to avoid 'stop' matching cancel
    if (_matchesAny(t, ['stop speaking', 'stop talking', 'quiet', 'silence', 'mute'])) {
      return IntentResult(intent: AppIntent.stopSpeaking, originalText: text);
    }
    if (_matchesAny(t, ['go home', 'home', 'main menu', 'go back', 'back to home'])) {
      return IntentResult(intent: AppIntent.goHome, originalText: text);
    }
    if (_matchesAny(t, ['help', 'what can you do', 'commands', 'show commands', 'available commands'])) {
      return IntentResult(intent: AppIntent.help, originalText: text);
    }
    if (_matchesAny(t, ['repeat', 'say again', 'say that again', 'repeat that', 'what did you say'])) {
      return IntentResult(intent: AppIntent.repeat, originalText: text);
    }
    if (_matchesAny(t, ['cancel', 'stop', 'never mind', 'exit', 'abort'])) {
      return IntentResult(intent: AppIntent.cancel, originalText: text);
    }
    if (_matchesAny(t, ['pause', 'pause speech', 'hold on'])) {
      return IntentResult(intent: AppIntent.pauseSpeech, originalText: text);
    }
    if (_matchesAny(t, ['resume', 'continue', 'continue speaking', 'resume speech'])) {
      return IntentResult(intent: AppIntent.resumeSpeech, originalText: text);
    }

    // Currency — before generic object identify to prevent 'what note' matching 'what is this'
    if (_matchesAny(t, [
      'currency', 'identify currency', 'what currency', 'what note',
      'identify note', 'which note', 'rupee', 'money', 'cash', 'banknote',
      'how much is this note', 'identify rupee', 'read currency'
    ])) {
      return IntentResult(intent: AppIntent.identifyCurrency, originalText: text);
    }

    // Scene / object features
    if (_matchesAny(t, [
      'describe', 'describe scene', 'describe surroundings', 'what is around me',
      'what do you see', 'look around', 'scan surroundings', 'describe what you see',
      'what is in front of me', 'what is around', 'surroundings'
    ])) {
      return IntentResult(intent: AppIntent.describeScene, originalText: text);
    }
    if (_matchesAny(t, [
      'identify', 'identify object', 'what is this', 'what is that',
      'identify this', 'what object', 'detect object', 'object detection',
      'what am i holding', 'what is in my hand', 'identify objects'
    ])) {
      return IntentResult(intent: AppIntent.identifyObject, originalText: text);
    }

    // OCR / text
    if (_matchesAny(t, [
      'read text', 'read this', 'ocr', 'read the text', 'what does it say',
      'read aloud', 'read sign', 'read document', 'scan text', 'read page',
      'read this text', 'extract text', 'what is written'
    ])) {
      return IntentResult(intent: AppIntent.readText, originalText: text);
    }

    // Bus
    if (_matchesAny(t, [
      'bus', 'bus number', 'read bus', 'read bus display', 'read bus number',
      'which bus', 'bus route', 'bus display', 'what bus', 'bus board'
    ])) {
      return IntentResult(intent: AppIntent.readBusDisplay, originalText: text);
    }

    // Medicine
    if (_matchesAny(t, [
      'medicine', 'medicine label', 'read medicine', 'read label', 'medicine name',
      'read tablet', 'read pill', 'read medication', 'what medicine', 'drug label',
      'pill label', 'read medicine label', 'tablet name'
    ])) {
      return IntentResult(intent: AppIntent.readMedicineLabel, originalText: text);
    }

    // Obstacles
    if (_matchesAny(t, [
      'obstacle', 'check obstacles', 'check surroundings', 'look for obstacles',
      'is anything in front', 'is the path clear', 'detect obstacles', 'obstacle check'
    ])) {
      return IntentResult(intent: AppIntent.checkObstacles, originalText: text);
    }

    // Face features — enroll first (more specific)
    if (_matchesAny(t, [
      'enroll face', 'enroll person', 'register face', 'remember face',
      'add person', 'save face', 'capture face', 'learn face',
      'remember this person', 'who is this person',
    ])) {
      return IntentResult(
        intent: AppIntent.enrollFace,
        originalText: text,
        entities: _extractFaceName(t),
      );
    }
    if (_matchesAny(t, ['who is this', 'recognize face', 'identify person',
        'who am i looking at', 'who is in front of me', 'recognise face',
        'identify face', 'who is this person'])) {
      return IntentResult(intent: AppIntent.recognizeFace, originalText: text);
    }
    if (_matchesAny(t, ['list people', 'show enrolled', 'who have i enrolled',
        'list faces', 'show people', 'enrolled people'])) {
      return IntentResult(intent: AppIntent.listFaces, originalText: text);
    }
    if (_matchesAny(t, ['forget person', 'remove person', 'delete person',
        'forget face', 'remove face'])) {
      return IntentResult(
        intent: AppIntent.forgetFace,
        originalText: text,
        entities: _extractFaceName(t),
      );
    }

    // Belonging memory — remember
    if (_matchesRemember(t)) {
      final entities = _extractBelongingEntities(t);
      return IntentResult(
        intent: AppIntent.rememberBelonging,
        originalText: text,
        entities: entities,
      );
    }

    // Belonging memory — find / where
    if (_matchesFind(t)) {
      final entities = _extractFindEntities(t);
      return IntentResult(
        intent: AppIntent.findBelonging,
        originalText: text,
        entities: entities,
      );
    }

    // Belonging memory — update
    if (_matchesAny(t, ['update', 'move', 'change location', 'update location of', 'i moved'])) {
      final entities = _extractBelongingEntities(t);
      return IntentResult(
        intent: AppIntent.updateBelonging,
        originalText: text,
        entities: entities,
      );
    }

    // Belonging memory — forget / delete
    if (_matchesAny(t, ['forget', 'delete', 'remove record', 'forget the', 'delete record of'])) {
      final entities = _extractFindEntities(t);
      return IntentResult(
        intent: AppIntent.forgetBelonging,
        originalText: text,
        entities: entities,
      );
    }

    // Belonging memory — list
    if (_matchesAny(t, ['list items', 'list all', 'show all items', 'what have i stored', 'my items'])) {
      return IntentResult(intent: AppIntent.listBelongings, originalText: text);
    }

    // General assistant — explicit triggers
    if (_matchesAny(t, [
      'ask assistant', 'open assistant', 'general question',
      'ask a question', 'i have a question', 'open general assistant',
    ])) {
      return IntentResult(intent: AppIntent.askAssistant, originalText: text);
    }

    // General assistant — question words that weren't matched by any specific feature
    // Only trigger if the text looks like a genuine question
    if (_looksLikeGeneralQuestion(t)) {
      return IntentResult(intent: AppIntent.askAssistant, originalText: text);
    }

    return IntentResult(intent: AppIntent.unknown, originalText: text);
  }

  bool _matchesAny(String text, List<String> patterns) {
    return patterns.any((p) => text.contains(p));
  }

  bool _matchesRemember(String text) {
    return text.contains('remember') ||
        text.contains('i kept') ||
        text.contains('i put') ||
        text.contains('i placed') ||
        text.contains('i left') ||
        text.contains('save') ||
        text.contains('store') ||
        // Patterns like "my keys are in the drawer" or "wallet is on the table"
        (RegExp(r'\b(is|are)\s+(in|on|at|inside|under|near|by)\b').hasMatch(text) &&
            !text.contains('where') && !text.contains('find'));
  }

  bool _matchesFind(String text) {
    return text.contains('where') ||
        text.contains('find my') ||
        text.contains('where is') ||
        text.contains('where are') ||
        text.contains('where did i') ||
        text.contains('what happened to') ||
        text.contains('locate my');
  }

  Map<String, String> _extractBelongingEntities(String text) {
    final entities = <String, String>{};
    // Try to extract item and location from patterns like:
    // "my keys are in the drawer"
    // "i kept my wallet in my bag"
    // "remember that my phone is on the table"
    final pattern = RegExp(
      r'(?:my|the)?\s*([a-z\s]+?)\s+(?:is|are|in|on|at|inside|under|near)\s+(?:the|my|a)?\s*([a-z\s]+)',
    );
    final match = pattern.firstMatch(text);
    if (match != null) {
      entities['item'] = match.group(1)?.trim() ?? '';
      entities['location'] = match.group(2)?.trim() ?? '';
    }
    return entities;
  }

  Map<String, String> _extractFindEntities(String text) {    final entities = <String, String>{};
    // "where are my keys" -> item = keys
    // "where did i put my wallet" -> item = wallet
    final pattern = RegExp(r'(?:my|the)?\s*([a-z\s]+)(?:\?|$)');
    final cleaned = text
        .replaceAll(RegExp(r'where (is|are|did i put|did i keep|did i leave)'), '')
        .replaceAll('my', '')
        .trim();
    final match = pattern.firstMatch(cleaned);
    if (match != null) {
      entities['item'] = match.group(1)?.trim() ?? cleaned;
    } else {
      entities['item'] = cleaned;
    }
    return entities;
  }

  /// Extract a person's name from face commands like "enroll John" or "forget Sarah"
  Map<String, String> _extractFaceName(String text) {
    final entities = <String, String>{};
    final stopWords = [
      'enroll', 'register', 'remember', 'add', 'save', 'capture', 'learn',
      'forget', 'remove', 'delete', 'face', 'person', 'this', 'that', 'the',
      'a', 'an', 'my', 'is', 'as',
    ];
    final tokens = text
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty && !stopWords.contains(t))
        .toList();
    if (tokens.isNotEmpty) {
      // Capitalise first letter of each word for a proper name
      entities['name'] = tokens
          .map((t) => t[0].toUpperCase() + t.substring(1))
          .join(' ');
    }
    return entities;
  }

  /// Returns true when the text looks like a general knowledge question
  /// that should be routed to the General Assistant instead of returning unknown.
  ///
  /// Only triggers if the text is NOT already matched by a specific app feature,
  /// and contains genuine question signals.
  bool _looksLikeGeneralQuestion(String text) {
    // Must contain a question indicator
    final hasQuestionWord = text.contains('what ') ||
        text.contains('who ') ||
        text.contains('how ') ||
        text.contains('why ') ||
        text.contains('when ') ||
        text.contains('explain ') ||
        text.contains('tell me about') ||
        text.contains('define ') ||
        text.contains('meaning of') ||
        text.contains('what are ') ||
        text.contains('who was ') ||
        text.contains('who is ') ||
        text.endsWith('?');

    if (!hasQuestionWord) return false;

    // Must be at least 4 words (avoids very short mismatches)
    final wordCount = text.split(RegExp(r'\s+')).length;
    if (wordCount < 4) return false;

    // Exclude texts that contain camera/feature-specific keywords
    // so they don't accidentally route to assistant
    final excludeKeywords = [
      'surroundings', 'camera', 'capture', 'photo', 'image',
      'currency', 'rupee', 'banknote', 'bus', 'medicine', 'tablet',
      'obstacle', 'enroll', 'face', 'keys', 'wallet', 'drawer',
    ];
    if (excludeKeywords.any((k) => text.contains(k))) return false;

    return true;
  }
}
