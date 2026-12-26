import 'dart:io';
import 'package:flutter/foundation.dart';
import 'ocr_service.dart';

class BusRecognitionResult {
  final String? routeNumber;
  final String? destination;
  final String fullText;
  final bool success;
  final String message;

  const BusRecognitionResult({
    required this.fullText,
    required this.success,
    required this.message,
    this.routeNumber,
    this.destination,
  });
}

/// Bus display recognition service.
/// Improvements:
///   - Route number extraction uses stricter patterns so noise tokens like
///     "1" or single letters are not reported as bus numbers.
///   - Only speaks actual route number and destination; does not read out
///     every piece of OCR text.
///   - Falls back to reading all text only when no route pattern is found.
class BusRecognitionService {
  static final BusRecognitionService _instance =
      BusRecognitionService._internal();
  factory BusRecognitionService() => _instance;
  BusRecognitionService._internal();

  final OcrService _ocr = OcrService();

  Future<BusRecognitionResult> recognize(File imageFile) async {
    try {
      final ocrResult = await _ocr.recognizeFromFile(imageFile);
      if (ocrResult.isEmpty || ocrResult.fullText.trim().isEmpty) {
        return const BusRecognitionResult(
          fullText: '',
          success: false,
          message: 'I could not read any text from the bus display. '
              'Hold the phone steadily and ensure the display is well lit.',
        );
      }

      final text = ocrResult.fullText;
      debugPrint('Bus OCR: $text');

      final routeNumber = _extractBusRoute(text);
      final destination = _extractDestination(ocrResult.blocks, routeNumber);

      if (routeNumber == null && destination == null) {
        // Nothing structured found — just read the text
        return BusRecognitionResult(
          fullText: text,
          success: true,
          message: 'The bus display reads: $text',
        );
      }

      final sb = StringBuffer();
      if (routeNumber != null) sb.write('Bus number $routeNumber');
      if (destination != null) {
        if (sb.isNotEmpty) {
          sb.write(', going to $destination');
        } else {
          sb.write('Destination: $destination');
        }
      }
      sb.write('.');

      return BusRecognitionResult(
        fullText: text,
        routeNumber: routeNumber,
        destination: destination,
        success: true,
        message: sb.toString(),
      );
    } catch (e) {
      debugPrint('Bus recognition error: $e');
      return const BusRecognitionResult(
        fullText: '',
        success: false,
        message: 'Bus display recognition failed. Please try again.',
      );
    }
  }

  /// Extracts a bus route number.
  /// Requires at least 2 digits (possibly followed by 1 letter) to avoid
  /// false positives from single-digit noise.
  String? _extractBusRoute(String text) {
    // Patterns: 21B, 210C, 47A, 310, 10A — at least 2 digits
    final strictPatterns = [
      RegExp(r'\b(\d{2,4}[A-Za-z]?)\b'),          // 21, 210, 21B, 210C
      RegExp(r'\b([A-Za-z]\d{2,3}[A-Za-z]?)\b'),   // B21, AC210
    ];
    for (final p in strictPatterns) {
      final match = p.firstMatch(text);
      if (match != null) return match.group(1);
    }
    return null;
  }

  /// Extracts the likely destination from OCR blocks.
  /// Skips the block that contains the route number.
  String? _extractDestination(List<String> blocks, String? routeNumber) {
    for (final block in blocks) {
      final b = block.trim();
      // Skip very short blocks
      if (b.length < 4) continue;
      // Skip if this block IS the route number
      if (routeNumber != null && b == routeNumber) continue;
      // Skip blocks that are purely numeric or route-number-like
      if (RegExp(r'^\d+[A-Za-z]?$').hasMatch(b)) continue;
      // Skip blocks that are only symbols/punctuation
      if (RegExp(r'^[\W\d]+$').hasMatch(b)) continue;
      // Must contain letters (a destination name)
      if (!RegExp(r'[A-Za-z]{3,}').hasMatch(b)) continue;
      return b;
    }
    return null;
  }
}
