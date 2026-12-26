import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

/// Google Gemini Vision Service.
///
/// Uses Gemini API for image understanding.
/// Free tier: 15 requests/minute, 1500 requests/day.
/// Get key from: https://aistudio.google.com/apikey
class GeminiVisionService {
  static const List<String> _models = [
    'gemini-3.8-flash',       // current free tier (Nov 2026)
    'gemini-3.6-flash',       // current free tier
    'gemini-3.5-flash-lite',  // current free tier
    'gemini-2.5-flash',       // older but may still work
    'gemini-1.5-flash',       // legacy fallback
  ];
  static const Duration _timeout = Duration(seconds: 45);
  String? _workingModel;

  Future<String> describeScene(File imageFile, String apiKey) async {
    return _askGemini(imageFile, apiKey, _scenePrompt);
  }

  Future<String> checkObstacles(File imageFile, String apiKey) async {
    return _askGemini(imageFile, apiKey, _obstaclePrompt);
  }

  Future<String> identifyObject(File imageFile, String apiKey) async {
    return _askGemini(imageFile, apiKey, _identifyPrompt);
  }

  /// Send a custom prompt — used by medicine reader and other services.
  Future<String> analyzeWithPrompt(
      File imageFile, String apiKey, String customPrompt) async {
    return _askGemini(imageFile, apiKey, customPrompt);
  }

  static const String _scenePrompt =
      'You are an AI assistant for a visually impaired person. Describe '
      'everything you see in this image in detail. Include: '
      '1. What is directly in front, with approximate distance. '
      '2. For people: clothing colour and type, glasses, posture, accessories. '
      '3. The setting: indoors or outdoors, room type, wall colours, lighting. '
      '4. Objects to the left, right, and background. '
      '5. Identify every object by its specific real name. '
      '6. Describe colours of significant objects and clothing. '
      'Speak naturally as if talking to someone who cannot see. '
      'Be thorough but factual. Do not guess or invent details.';

  static const String _obstaclePrompt =
      'You are helping a blind person check for obstacles. Describe what is '
      'directly in front. List any objects that could block their path. '
      'For each obstacle, state what it is and its position (left, right, '
      'ahead, floor level, head level). Mention if the path appears clear. '
      'End with: "Caution: Always use your cane or guide dog."';

  static const String _identifyPrompt =
      'A visually impaired person wants to know what object is in this image. '
      'Identify the main object by its specific name. Describe its colour, '
      'shape, material, and any visible text. Be factual and concise. '
      'If you cannot identify it, say "I could not identify this object."';

  Future<String> _askGemini(File imageFile, String apiKey, String prompt) async {
    if (apiKey.trim().isEmpty) {
      return 'No API key configured. Open Settings to add your free Gemini API key.';
    }

    String base64Image;
    try {
      // ── Compress image in background isolate ──────────────────────────
      final rawBytes = await imageFile.readAsBytes();
      debugPrint('[Gemini] Raw image: ${rawBytes.length} bytes');

      final compressed = await compute(_compressIsolate, rawBytes);
      base64Image = base64Encode(compressed);

      debugPrint('[Gemini] Compressed: ${compressed.length} bytes, '
          'base64: ${base64Image.length} chars');
    } catch (e) {
      debugPrint('[Gemini] Compression failed: $e');
      // Fall back to raw bytes (might be large but better than failing)
      try {
        final rawBytes = await imageFile.readAsBytes();
        base64Image = base64Encode(rawBytes);
        debugPrint('[Gemini] Using raw image: ${base64Image.length} chars');
      } catch (e2) {
        return 'Could not read the captured image. Please try again.';
      }
    }

    final requestBody = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inline_data': {
                'mime_type': 'image/jpeg',
                'data': base64Image,
              }
            },
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.4,
        'maxOutputTokens': 500,
      },
    });

    // ── Try models in order ────────────────────────────────────────────────
    final modelsToTry = _workingModel != null
        ? [_workingModel!, ..._models.where((m) => m != _workingModel)]
        : _models;

    String? lastError;

    for (final model in modelsToTry) {
      final url =
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${apiKey.trim()}';

      debugPrint('[Gemini] Trying: $model');

      try {
        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: requestBody,
            )
            .timeout(_timeout);

        debugPrint('[Gemini] $model → HTTP ${response.statusCode}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final candidates = data['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates[0]['content'] as Map<String, dynamic>?;
            if (content != null) {
              final parts = content['parts'] as List<dynamic>?;
              if (parts != null && parts.isNotEmpty) {
                final text = parts[0]['text'] as String? ?? '';
                final cleaned = text.trim().replaceAll(RegExp(r'\*'), '');
                if (cleaned.isNotEmpty) {
                  _workingModel = model;
                  debugPrint('[Gemini] Success with: $model');
                  return cleaned;
                }
              }
            }
          }
          lastError = 'Empty response';
        } else if (response.statusCode == 404) {
          lastError = 'Model $model not found';
          continue;
        } else if (response.statusCode == 400) {
          try {
            final body = jsonDecode(response.body);
            final msg = body['error']?['message'] ?? 'Unknown';
            if (msg.toLowerCase().contains('model') ||
                msg.toLowerCase().contains('not found')) {
              lastError = msg;
              continue;
            }
            return 'API error: $msg';
          } catch (_) {
            return 'Bad request. Check your API key.';
          }
        } else if (response.statusCode == 403) {
          return 'API key invalid. Get a free key from aistudio.google.com/apikey';
        } else if (response.statusCode == 429) {
          return 'Rate limit (15/min). Wait a moment and try again.';
        } else if (response.statusCode >= 500) {
          debugPrint('[Gemini] Server error 500 with $model, retrying...');
          debugPrint('[Gemini] Response body: ${response.body}');
          // Check if error body contains useful info
          try {
            final errBody = jsonDecode(response.body);
            final errMsg = errBody['error']?['message'] as String? ?? '';
            if (errMsg.isNotEmpty) {
              debugPrint('[Gemini] 500 error message: $errMsg');
            }
          } catch (_) {}
          // Wait 2 seconds and retry this model once
          await Future.delayed(const Duration(seconds: 2));
          try {
            final retry = await http
                .post(Uri.parse(url),
                    headers: {'Content-Type': 'application/json'},
                    body: requestBody)
                .timeout(_timeout);
            if (retry.statusCode == 200) {
              final data = jsonDecode(retry.body);
              final candidates = data['candidates'] as List<dynamic>?;
              if (candidates != null && candidates.isNotEmpty) {
                final content = candidates[0]['content'] as Map<String, dynamic>?;
                if (content != null) {
                  final parts = content['parts'] as List<dynamic>?;
                  if (parts != null && parts.isNotEmpty) {
                    final text = parts[0]['text'] as String? ?? '';
                    final cleaned = text.trim().replaceAll(RegExp(r'\*'), '');
                    if (cleaned.isNotEmpty) {
                      _workingModel = model;
                      return cleaned;
                    }
                  }
                }
              }
            }
          } catch (_) {}
          lastError = 'Server error 500 on $model';
          continue;
        } else {
          lastError = 'HTTP ${response.statusCode}';
          continue;
        }
      } on SocketException catch (e) {
        debugPrint('[Gemini] Socket error: $e');
        return 'Cannot reach Google servers. Check your internet connection.';
      } catch (e) {
        debugPrint('[Gemini] Error with $model: $e');
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('timeout')) {
          lastError = 'Request timed out';
        } else if (errStr.contains('socket') || errStr.contains('connection')) {
          return 'Network error. Check your internet connection.';
        } else {
          lastError = e.toString();
        }
        continue;
      }
    }

    return 'Could not connect to Gemini. $lastError. '
        'Please check your internet and try again.';
  }
}

/// Runs in a background isolate — compresses image to small JPEG.
/// Resizes to max 384px and JPEG quality 60 for fast API upload (~30-50 KB).
Uint8List _compressIsolate(List<int> rawBytes) {
  try {
    final decoded = img.decodeImage(Uint8List.fromList(rawBytes));
    if (decoded == null) return Uint8List.fromList(rawBytes);

    // Target: 384px max dimension, quality 60 → ~30-50 KB output
    const maxDim = 384;
    var image = decoded;
    if (decoded.width > maxDim || decoded.height > maxDim) {
      if (decoded.width >= decoded.height) {
        image = img.copyResize(decoded, width: maxDim);
      } else {
        image = img.copyResize(decoded, height: maxDim);
      }
    }

    final compressed = img.encodeJpg(image, quality: 60);
    return Uint8List.fromList(compressed);
  } catch (_) {
    return Uint8List.fromList(rawBytes);
  }
}
