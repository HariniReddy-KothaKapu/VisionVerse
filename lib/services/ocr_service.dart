import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter/foundation.dart';

class OcrResult {
  /// Text formatted for on-screen display (preserves line breaks).
  final String fullText;
  /// Text cleaned for TTS — newlines replaced with pauses, no stray symbols.
  final String spokenText;
  final List<String> blocks;
  final bool isEmpty;
  final String? error;

  const OcrResult({
    required this.fullText,
    required this.spokenText,
    required this.blocks,
    required this.isEmpty,
    this.error,
  });

  factory OcrResult.empty() => const OcrResult(
        fullText: '',
        spokenText: '',
        blocks: [],
        isEmpty: true,
      );

  factory OcrResult.fromError(String error) => OcrResult(
        fullText: '',
        spokenText: '',
        blocks: [],
        isEmpty: true,
        error: error,
      );
}

class OcrService {
  static final OcrService _instance = OcrService._internal();
  factory OcrService() => _instance;
  OcrService._internal();

  TextRecognizer? _recognizer;

  void _ensureInitialized() {
    _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
  }

  /// Extract text from a File using ML Kit on-device OCR.
  ///
  /// Spatial ordering fix:
  /// ML Kit bounding boxes are in image pixels.  For a typical phone photo
  /// (2000–4000px tall), a fixed 20px band tolerance was grouping unrelated
  /// lines together.  The tolerance is now 2 % of estimated image height,
  /// derived from the tallest block bounding box bottom coordinate.
  ///
  /// TTS fix:
  /// Flutter TTS on Android does not treat \n as a speech pause on all
  /// devices.  The `spokenText` field replaces paragraph breaks with ". "
  /// so TTS reads naturally.
  Future<OcrResult> recognizeFromFile(File imageFile) async {
    try {
      _ensureInitialized();
      final inputImage = InputImage.fromFile(imageFile);
      final result = await _recognizer!.processImage(inputImage);

      if (result.text.trim().isEmpty) {
        return OcrResult.empty();
      }

      // ── Estimate image height from bounding boxes ──────────────────────
      // Used to set a proportional vertical-band tolerance.
      double maxBottom = 0;
      for (final block in result.blocks) {
        if (block.boundingBox.bottom > maxBottom) {
          maxBottom = block.boundingBox.bottom.toDouble();
        }
      }
      // Use 2% of image height as band tolerance (min 15px, max 80px)
      final bandTolerance = (maxBottom * 0.02).clamp(15.0, 80.0);

      // ── Sort blocks: top-to-bottom, left-to-right within bands ─────────
      final sortedBlocks = result.blocks.toList()
        ..sort((a, b) {
          final aTop = a.boundingBox.top.toDouble();
          final bTop = b.boundingBox.top.toDouble();
          final verticalDiff = (aTop - bTop).abs();
          if (verticalDiff > bandTolerance) return aTop.compareTo(bTop);
          return a.boundingBox.left.compareTo(b.boundingBox.left);
        });

      // ── Build ordered text ─────────────────────────────────────────────
      final orderedTexts = <String>[];
      for (final block in sortedBlocks) {
        // Sort lines within each block
        final sortedLines = block.lines.toList()
          ..sort((a, b) {
            final aTop = a.boundingBox.top.toDouble();
            final bTop = b.boundingBox.top.toDouble();
            final vertDiff = (aTop - bTop).abs();
            if (vertDiff > bandTolerance * 0.5) {
              return aTop.compareTo(bTop);
            }
            return a.boundingBox.left.compareTo(b.boundingBox.left);
          });

        // Within each line, sort elements (words) left-to-right
        final lineTexts = <String>[];
        for (final line in sortedLines) {
          final sortedElements = line.elements.toList()
            ..sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
          final lineText = sortedElements
              .map((e) => e.text.trim())
              .where((t) => t.isNotEmpty)
              .join(' ');
          if (lineText.isNotEmpty) lineTexts.add(lineText);
        }

        final blockText = lineTexts.join('\n');
        if (blockText.trim().isNotEmpty) orderedTexts.add(blockText.trim());
      }

      if (orderedTexts.isEmpty) return OcrResult.empty();

      // Display text — preserve block breaks as blank lines for readability
      final fullText = orderedTexts.join('\n\n').trim();

      // Spoken text — build a version TTS reads naturally.
      // Rules:
      //   - Each block becomes one spoken segment.
      //   - Lines within a block are joined with a space (they form one paragraph).
      //   - Blocks are separated by ". " so TTS pauses between paragraphs.
      //   - Blocks that already end in sentence-ending punctuation don't get
      //     an extra dot.
      //   - Collapse runs of whitespace and multiple punctuation.
      final segments = orderedTexts.map((block) {
        // Join internal newlines with a space
        final flat = block.replaceAll('\n', ' ').trim();
        return flat;
      }).where((s) => s.isNotEmpty).toList();

      String spokenText;
      if (segments.isEmpty) {
        spokenText = '';
      } else if (segments.length == 1) {
        spokenText = segments.first;
      } else {
        final buffer = StringBuffer();
        for (int i = 0; i < segments.length; i++) {
          buffer.write(segments[i]);
          if (i < segments.length - 1) {
            // Add '. ' between segments unless the current one already ends
            // with sentence-ending punctuation
            final last = segments[i].trimRight();
            if (last.isNotEmpty &&
                !'.!?'.contains(last[last.length - 1])) {
              buffer.write('. ');
            } else {
              buffer.write(' ');
            }
          }
        }
        spokenText = buffer.toString();
      }

      // Final cleanup
      spokenText = spokenText
          .replaceAll(RegExp(r'\.{2,}'), '.')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();

      return OcrResult(
        fullText: fullText,
        spokenText: spokenText,
        blocks: orderedTexts,
        isEmpty: false,
      );
    } catch (e) {
      debugPrint('OCR error: $e');
      return OcrResult.fromError('Text recognition failed: $e');
    }
  }

  /// Extracts potential bus/route numbers from OCR text.
  String? extractBusNumber(String ocrText) {
    if (ocrText.trim().isEmpty) return null;
    final patterns = [
      RegExp(r'\b\d{2,4}[A-Za-z]?\b'),   // require at least 2 digits
      RegExp(r'\b[A-Za-z]\d{2,3}[A-Za-z]?\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(ocrText);
      if (match != null) return match.group(0);
    }
    final tokens = ocrText.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    return tokens.isNotEmpty ? tokens.first : null;
  }

  /// Parses medicine label text into structured fields.
  Map<String, String> parseMedicineLabel(String text) {
    final result = <String, String>{};
    if (text.trim().isEmpty) return result;
    final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (lower.contains('mg') || lower.contains('ml') || lower.contains('tab') ||
          lower.contains('cap') || lower.contains('syrup') || lower.contains('injection')) {
        result['strength_or_form'] = ('${result['strength_or_form'] ?? ''} $line').trim();
      } else if (lower.contains('exp') || lower.contains('expiry') || lower.contains('use before')) {
        result['expiry'] = line;
      } else if (lower.contains('batch') || lower.contains('lot no') || lower.contains('b.no')) {
        result['batch'] = line;
      } else if (lower.contains('mfg') || lower.contains('manufactured') || lower.contains('pharma')) {
        result['manufacturer'] = line;
      } else if (lower.contains('take') || lower.contains('dose') || lower.contains('twice') ||
                 lower.contains('once') || lower.contains('daily') || lower.contains('oral')) {
        result['instructions'] = ('${result['instructions'] ?? ''} $line').trim();
      }
    }
    if (lines.isNotEmpty && !result.containsKey('name')) {
      result['name'] = lines.first;
    }
    return result;
  }

  void dispose() {
    _recognizer?.close();
    _recognizer = null;
  }
}
