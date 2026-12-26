import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'ocr_service.dart';

/// Currency recognition status
enum CurrencyStatus {
  recognized,
  uncertain,
  notCurrency,
  modelUnavailable,
  error,
}

class CurrencyResult {
  final CurrencyStatus status;
  final String? denomination;
  final double? confidence;
  final String message;
  final bool usedOcrFallback;

  const CurrencyResult({
    required this.status,
    required this.message,
    this.denomination,
    this.confidence,
    this.usedOcrFallback = false,
  });
}

/// Currency recognition service.
///
/// Primary approach: A fine-tuned TFLite classifier for Indian banknotes.
/// Model file: assets/models/currency_model.tflite
/// Labels file: assets/models/currency_labels.txt
///
/// IMPORTANT — Model setup:
/// The model file is NOT bundled in this repository because no freely
/// redistributable, production-ready Indian currency TFLite model was
/// available at development time.
///
/// To integrate a real model:
/// 1. Obtain a suitable model. Options include:
///    - Train your own using TensorFlow + Indian banknote dataset
///    - Use Google's AutoML Vision
///    - Adapt the IIIT-D Indian Currency dataset model
/// 2. Export to TFLite with input shape [1, 224, 224, 3] (MobileNet-compatible)
/// 3. Place the .tflite file at: assets/models/currency_model.tflite
/// 4. Place labels (one per line: ₹10, ₹20, ₹50, ₹100, ₹200, ₹500) at:
///    assets/models/currency_labels.txt
/// 5. Enable the tflite_flutter dependency and uncomment the inference block.
///
/// Fallback: OCR-based denomination extraction
/// When the TFLite model is not available, OCR scans the banknote for
/// denomination text ("₹500", "500", "FIVE HUNDRED RUPEES", etc.).
/// This is less reliable than a trained classifier — it depends on the
/// denomination text being visible and legible.
class CurrencyRecognitionService {
  static final CurrencyRecognitionService _instance =
      CurrencyRecognitionService._internal();
  factory CurrencyRecognitionService() => _instance;
  CurrencyRecognitionService._internal();

  final OcrService _ocr = OcrService();
  bool _modelAvailable = false;

  static const List<String> _supportedDenominations = [
    '₹10', '₹20', '₹50', '₹100', '₹200', '₹500',
  ];

  Future<void> initialize() async {
    // Check if the model asset exists
    try {
      await rootBundle.load('assets/models/currency_model.tflite');
      _modelAvailable = true;
      debugPrint('Currency model found.');
    } catch (_) {
      _modelAvailable = false;
      debugPrint('Currency model not found — OCR fallback will be used.');
    }
  }

  Future<CurrencyResult> recognize(File imageFile) async {
    try {
      // ── TFLite inference (when model is available) ──────────────────────
      // TODO: Uncomment and complete when currency_model.tflite is available.
      //
      // if (_modelAvailable) {
      //   final interpreter = await Interpreter.fromAsset('assets/models/currency_model.tflite');
      //   final labels = await _loadLabels();
      //   final input = await _preprocessImage(imageFile);
      //   final output = List.filled(labels.length, 0.0).reshape([1, labels.length]);
      //   interpreter.run(input, output);
      //   interpreter.close();
      //   final scores = output[0] as List<double>;
      //   final maxScore = scores.reduce(math.max);
      //   final maxIdx = scores.indexOf(maxScore);
      //   if (maxScore >= 0.70) {
      //     return CurrencyResult(
      //       status: CurrencyStatus.recognized,
      //       denomination: labels[maxIdx],
      //       confidence: maxScore,
      //       message: 'I detected a ${labels[maxIdx]} note with '
      //           '${(maxScore * 100).toStringAsFixed(0)}% confidence.',
      //     );
      //   } else {
      //     return CurrencyResult(
      //       status: CurrencyStatus.uncertain,
      //       message: 'I detected a possible Indian banknote but could not '
      //           'confirm the denomination. Please retake in better lighting.',
      //     );
      //   }
      // }

      // ── OCR fallback ────────────────────────────────────────────────────
      return await _recognizeWithOcr(imageFile);
    } catch (e) {
      debugPrint('Currency recognition error: $e');
      return const CurrencyResult(
        status: CurrencyStatus.error,
        message: 'Recognition failed. Please try again.',
      );
    }
  }

  Future<CurrencyResult> _recognizeWithOcr(File imageFile) async {
    final ocrResult = await _ocr.recognizeFromFile(imageFile);
    if (ocrResult.isEmpty) {
      return const CurrencyResult(
        status: CurrencyStatus.notCurrency,
        message: 'I could not read any text on this image. '
            'Place the note flat under good light and try again.',
        usedOcrFallback: true,
      );
    }

    final text = ocrResult.fullText.toUpperCase();
    debugPrint('Currency OCR: $text');

    // Check for denomination text patterns
    final denomination = _extractDenomination(text);
    if (denomination != null) {
      return CurrencyResult(
        status: CurrencyStatus.recognized,
        denomination: denomination,
        message: 'Based on the visible text, this appears to be a '
            '$denomination note. '
            'Note: OCR-based recognition — confirm manually when possible.',
        usedOcrFallback: true,
      );
    }

    // Check for "RESERVE BANK OF INDIA" to at least confirm it's a banknote
    final isBanknote = text.contains('RESERVE BANK') ||
        text.contains('BHARAT') ||
        text.contains('INDIA') ||
        text.contains('RUPEE') ||
        text.contains('₹');
    if (isBanknote) {
      return const CurrencyResult(
        status: CurrencyStatus.uncertain,
        message: 'This appears to be an Indian banknote, but I could not '
            'determine the denomination. Try placing the note flat with '
            'the denomination clearly visible.',
        usedOcrFallback: true,
      );
    }

    return const CurrencyResult(
      status: CurrencyStatus.notCurrency,
      message: 'I could not identify an Indian banknote in this image. '
          'Make sure the note fills most of the frame.',
      usedOcrFallback: true,
    );
  }

  String? _extractDenomination(String text) {
    // Match "₹500", "500", "FIVE HUNDRED", etc.
    final patterns = {
      '₹500': [RegExp(r'500'), RegExp(r'FIVE.HUNDRED'), RegExp(r'₹\s*500')],
      '₹200': [RegExp(r'200'), RegExp(r'TWO.HUNDRED'), RegExp(r'₹\s*200')],
      '₹100': [RegExp(r'100'), RegExp(r'ONE.HUNDRED'), RegExp(r'₹\s*100')],
      '₹50': [RegExp(r'\b50\b'), RegExp(r'FIFTY'), RegExp(r'₹\s*50')],
      '₹20': [RegExp(r'\b20\b'), RegExp(r'TWENTY'), RegExp(r'₹\s*20')],
      '₹10': [RegExp(r'\b10\b'), RegExp(r'TEN'), RegExp(r'₹\s*10')],
    };

    for (final entry in patterns.entries) {
      for (final pattern in entry.value) {
        if (pattern.hasMatch(text)) return entry.key;
      }
    }
    return null;
  }

  // ignore: unused_element
  Future<List<String>> _loadLabels() async {
    try {
      final labelsData = await rootBundle.loadString('assets/models/currency_labels.txt');
      return labelsData
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
    } catch (_) {
      return _supportedDenominations;
    }
  }

  bool get isModelAvailable => _modelAvailable;
  List<String> get supportedDenominations => _supportedDenominations;
}
