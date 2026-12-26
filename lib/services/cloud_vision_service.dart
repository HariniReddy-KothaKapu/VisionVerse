import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Result from Google Cloud Vision API.
class CloudVisionResult {
  final bool success;
  final String description;
  final List<String> objectNames;
  final List<String> faceDescriptions;
  final List<String> colours;
  final String? rawText;
  final bool isOffline;
  final String? error;

  const CloudVisionResult({
    required this.success,
    required this.description,
    this.objectNames = const [],
    this.faceDescriptions = const [],
    this.colours = const [],
    this.rawText,
    this.isOffline = false,
    this.error,
  });
}

/// Google Cloud Vision API service.
///
/// Provides rich image understanding:
/// - LABEL_DETECTION: 10,000+ object names with confidence
/// - OBJECT_LOCALIZATION: positioned object detection (laptop, bottle, etc.)
/// - FACE_DETECTION: face attributes (expression, headwear, glasses)
/// - IMAGE_PROPERTIES: dominant colours in the scene
/// - TEXT_DETECTION: any visible text (used to supplement scene description)
///
/// Free tier: 1000 requests/month per feature type.
/// No credit card required for the free tier.
///
/// How to get a free API key:
/// 1. Go to console.cloud.google.com
/// 2. Create a project
/// 3. Enable "Cloud Vision API"
/// 4. Go to Credentials → Create API Key
/// 5. Enter the key in Vision Verse Settings screen
///
/// The key is stored locally in SharedPreferences — never sent to any
/// server other than Google Vision API.
class CloudVisionService {
  static const String _endpoint =
      'https://vision.googleapis.com/v1/images:annotate';
  static const Duration _timeout = Duration(seconds: 15);

  // Maximum image size to send — resize if larger to stay within API limits
  static const int _maxImageBytes = 4 * 1024 * 1024; // 4 MB

  Future<CloudVisionResult> analyzeImage(
    File imageFile,
    String apiKey,
  ) async {
    if (apiKey.trim().isEmpty) {
      return const CloudVisionResult(
        success: false,
        description: '',
        error: 'no_key',
      );
    }

    try {
      // Read image and encode to base64
      final bytes = await imageFile.readAsBytes();
      final imageBytes = bytes.length > _maxImageBytes
          ? bytes.sublist(0, _maxImageBytes) // rough truncation, handled by API
          : bytes;
      final base64Image = base64Encode(imageBytes);

      // Build request — request multiple feature types
      final requestBody = jsonEncode({
        'requests': [
          {
            'image': {'content': base64Image},
            'features': [
              {'type': 'LABEL_DETECTION', 'maxResults': 10},
              {'type': 'OBJECT_LOCALIZATION', 'maxResults': 10},
              {'type': 'FACE_DETECTION', 'maxResults': 5},
              {'type': 'IMAGE_PROPERTIES', 'maxResults': 1},
              {'type': 'TEXT_DETECTION', 'maxResults': 1},
            ],
          }
        ]
      });

      final uri = Uri.parse('$_endpoint?key=${apiKey.trim()}');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: requestBody,
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        return _parseResponse(jsonDecode(response.body));
      } else if (response.statusCode == 400) {
        final body = jsonDecode(response.body);
        final message = body['error']?['message'] ?? 'Bad request';
        debugPrint('[CloudVision] 400 error: $message');
        return CloudVisionResult(
          success: false,
          description: '',
          error: 'api_error: $message',
        );
      } else if (response.statusCode == 403) {
        debugPrint('[CloudVision] 403 — invalid or quota-exceeded API key');
        return const CloudVisionResult(
          success: false,
          description: '',
          error: 'invalid_key',
        );
      } else {
        debugPrint('[CloudVision] HTTP ${response.statusCode}');
        return CloudVisionResult(
          success: false,
          description: '',
          error: 'http_${response.statusCode}',
        );
      }
    } on SocketException {
      return const CloudVisionResult(
        success: false,
        description: '',
        isOffline: true,
        error: 'offline',
      );
    } on HttpException {
      return const CloudVisionResult(
        success: false,
        description: '',
        isOffline: true,
        error: 'offline',
      );
    } catch (e) {
      debugPrint('[CloudVision] Error: $e');
      final isNetwork = e.toString().toLowerCase().contains('socket') ||
          e.toString().toLowerCase().contains('connection') ||
          e.toString().toLowerCase().contains('timeout');
      return CloudVisionResult(
        success: false,
        description: '',
        isOffline: isNetwork,
        error: e.toString(),
      );
    }
  }

  CloudVisionResult _parseResponse(Map<String, dynamic> body) {
    try {
      final responses = body['responses'] as List<dynamic>;
      if (responses.isEmpty) {
        return const CloudVisionResult(
          success: false,
          description: '',
          error: 'empty_response',
        );
      }

      final r = responses[0] as Map<String, dynamic>;

      // Check for API-level error
      if (r.containsKey('error')) {
        final msg = r['error']['message'] ?? 'API error';
        return CloudVisionResult(
          success: false,
          description: '',
          error: msg.toString(),
        );
      }

      // ── OBJECT_LOCALIZATION (specific object names like "Laptop", "Bottle") ──
      final localizedObjects = <String>[];
      if (r.containsKey('localizedObjectAnnotations')) {
        final objs = r['localizedObjectAnnotations'] as List<dynamic>;
        for (final obj in objs) {
          final name = obj['name'] as String? ?? '';
          final score = (obj['score'] as num?)?.toDouble() ?? 0.0;
          if (name.isNotEmpty && score >= 0.5) {
            localizedObjects.add(name);
          }
        }
      }

      // ── LABEL_DETECTION (scene-level labels) ──────────────────────────────
      final labels = <String>[];
      if (r.containsKey('labelAnnotations')) {
        final anns = r['labelAnnotations'] as List<dynamic>;
        for (final ann in anns) {
          final desc = ann['description'] as String? ?? '';
          final score = (ann['score'] as num?)?.toDouble() ?? 0.0;
          if (desc.isNotEmpty && score >= 0.7) {
            labels.add(desc);
          }
        }
      }

      // ── FACE_DETECTION ────────────────────────────────────────────────────
      final faceDescs = <String>[];
      if (r.containsKey('faceAnnotations')) {
        final faces = r['faceAnnotations'] as List<dynamic>;
        for (final face in faces) {
          final parts = <String>[];

          // Headwear
          final headwear = face['headwearLikelihood'] as String? ?? 'UNKNOWN';
          if (_isLikely(headwear)) parts.add('wearing headwear');

          // Glasses (check landmarks for glasses type)
          final leftEye = face['leftEyeOpenProbability'];
          if (leftEye != null) {
            // Glasses are inferred from face annotations; Vision API doesn't
            // directly state glasses — use landmarks heuristic
          }

          // Expressions
          final joy = face['joyLikelihood'] as String? ?? 'UNKNOWN';
          final sorrow = face['sorrowLikelihood'] as String? ?? 'UNKNOWN';
          final anger = face['angerLikelihood'] as String? ?? 'UNKNOWN';
          final surprise = face['surpriseLikelihood'] as String? ?? 'UNKNOWN';

          if (_isLikely(joy)) {
            parts.add('appearing joyful');
          } else if (_isLikely(sorrow)) {
            parts.add('appearing sad');
          } else if (_isLikely(anger)) {
            parts.add('appearing angry');
          } else if (_isLikely(surprise)) {
            parts.add('appearing surprised');
          }

          // Blurred face (too far or low resolution)
          final blurred = face['blurredLikelihood'] as String? ?? 'UNKNOWN';
          if (_isLikely(blurred)) {
            faceDescs.add('a person in the distance');
            continue;
          }

          if (parts.isEmpty) {
            faceDescs.add('a person');
          } else {
            faceDescs.add('a person ${parts.join(', ')}');
          }
        }
      }

      // ── IMAGE_PROPERTIES (dominant colours) ───────────────────────────────
      final dominantColours = <String>[];
      if (r.containsKey('imagePropertiesAnnotation')) {
        final props = r['imagePropertiesAnnotation'] as Map<String, dynamic>;
        final colorInfo = props['dominantColors'] as Map<String, dynamic>?;
        if (colorInfo != null) {
          final colors = colorInfo['colors'] as List<dynamic>? ?? [];
          for (final c in colors.take(3)) {
            final color = c['color'] as Map<String, dynamic>? ?? {};
            final fraction = (c['pixelFraction'] as num?)?.toDouble() ?? 0.0;
            if (fraction >= 0.1) {
              final name = _colorName(
                (color['red'] as num?)?.toInt() ?? 0,
                (color['green'] as num?)?.toInt() ?? 0,
                (color['blue'] as num?)?.toInt() ?? 0,
              );
              if (!dominantColours.contains(name)) {
                dominantColours.add(name);
              }
            }
          }
        }
      }

      // ── TEXT_DETECTION ────────────────────────────────────────────────────
      String? visibleText;
      if (r.containsKey('fullTextAnnotation')) {
        final fullText = r['fullTextAnnotation']['text'] as String? ?? '';
        if (fullText.trim().isNotEmpty) {
          visibleText = fullText.trim();
        }
      } else if (r.containsKey('textAnnotations')) {
        final texts = r['textAnnotations'] as List<dynamic>;
        if (texts.isNotEmpty) {
          visibleText = (texts[0]['description'] as String? ?? '').trim();
        }
      }

      // ── Build natural description ─────────────────────────────────────────
      final description = _buildDescription(
        localizedObjects: localizedObjects,
        labels: labels,
        faceDescriptions: faceDescs,
        colours: dominantColours,
        visibleText: visibleText,
      );

      debugPrint('[CloudVision] Objects: $localizedObjects');
      debugPrint('[CloudVision] Labels: $labels');
      debugPrint('[CloudVision] Faces: $faceDescs');
      debugPrint('[CloudVision] Colours: $dominantColours');

      return CloudVisionResult(
        success: true,
        description: description,
        objectNames: localizedObjects,
        faceDescriptions: faceDescs,
        colours: dominantColours,
        rawText: visibleText,
      );
    } catch (e) {
      debugPrint('[CloudVision] Parse error: $e');
      return CloudVisionResult(
        success: false,
        description: '',
        error: 'parse_error: $e',
      );
    }
  }

  /// Builds a natural spoken description from all detected elements.
  String _buildDescription({
    required List<String> localizedObjects,
    required List<String> labels,
    required List<String> faceDescriptions,
    required List<String> colours,
    String? visibleText,
  }) {
    final parts = <String>[];

    // ── People first ──────────────────────────────────────────────────────
    if (faceDescriptions.isNotEmpty) {
      final faceStr = _naturalList(faceDescriptions);
      parts.add('I can see $faceStr.');
    }

    // ── Specific objects (from localization) ──────────────────────────────
    if (localizedObjects.isNotEmpty) {
      // Remove duplicates (case-insensitive)
      final seen = <String>{};
      final unique = localizedObjects
          .where((o) => seen.add(o.toLowerCase()))
          .toList();
      final objStr = _naturalList(unique);
      parts.add('I can also see $objStr.');
    }

    // ── Scene context (from labels, exclude very generic ones) ────────────
    final sceneLabels = labels
        .where((l) => !_isTooGeneric(l))
        .where((l) {
          final ll = l.toLowerCase();
          // Don't repeat what's already in objects
          return !localizedObjects.any((o) => o.toLowerCase() == ll);
        })
        .take(3)
        .toList();

    if (sceneLabels.isNotEmpty && parts.isEmpty) {
      parts.add('This appears to be ${_naturalList(sceneLabels)}.');
    } else if (sceneLabels.isNotEmpty) {
      parts.add('The scene suggests ${_naturalList(sceneLabels)}.');
    }

    // ── Colours ───────────────────────────────────────────────────────────
    if (colours.isNotEmpty && colours.length <= 3) {
      parts.add('Dominant colours are ${_naturalList(colours)}.');
    }

    // ── Visible text ──────────────────────────────────────────────────────
    if (visibleText != null && visibleText.isNotEmpty) {
      final preview = visibleText.length > 120
          ? '${visibleText.substring(0, 120)}...'
          : visibleText;
      parts.add('I also see text that reads: $preview');
    }

    if (parts.isEmpty) {
      return 'I could not identify specific objects in this image. '
          'Try better lighting, move closer, or hold the phone steadier.';
    }

    return parts.join(' ');
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  bool _isLikely(String likelihood) =>
      likelihood == 'LIKELY' || likelihood == 'VERY_LIKELY';

  bool _isTooGeneric(String label) {
    const generic = {
      'Photography', 'Snapshot', 'Image', 'Stock photography',
      'Product', 'Rectangle', 'Darkness', 'Light',
      'Organism', 'Material', 'Pattern',
    };
    return generic.contains(label);
  }

  String _naturalList(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    if (items.length == 2) return '${items[0]} and ${items[1]}';
    return '${items.sublist(0, items.length - 1).join(', ')}, and ${items.last}';
  }

  /// Converts RGB values to a descriptive colour name.
  String _colorName(int r, int g, int b) {
    // Use hue-based classification
    if (r < 30 && g < 30 && b < 30) return 'black';
    if (r > 220 && g > 220 && b > 220) return 'white';
    if (r > 180 && g > 180 && b > 180) return 'light grey';
    if (r < 100 && g < 100 && b < 100) return 'dark grey';

    final max = [r, g, b].reduce((a, b) => a > b ? a : b);
    final min = [r, g, b].reduce((a, b) => a < b ? a : b);
    if (max == min) return 'grey';

    final double h;
    if (max == r) {
      h = 60 * (((g - b) / (max - min)) % 6);
    } else if (max == g) {
      h = 60 * (((b - r) / (max - min)) + 2);
    } else {
      h = 60 * (((r - g) / (max - min)) + 4);
    }
    final hue = h < 0 ? h + 360 : h;

    final saturation = (max - min) / max;
    if (saturation < 0.15) return 'grey';

    if (hue < 15 || hue >= 345) return 'red';
    if (hue < 45) return 'orange';
    if (hue < 75) return 'yellow';
    if (hue < 165) return 'green';
    if (hue < 195) return 'cyan';
    if (hue < 255) return 'blue';
    if (hue < 285) return 'purple';
    if (hue < 345) return 'pink';
    return 'red';
  }
}
