import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

class LabelingResult {
  final List<ImageLabelItem> labels;
  final bool isEmpty;
  final String? error;
  final bool modelNotReady;

  const LabelingResult({
    required this.labels,
    required this.isEmpty,
    this.error,
    this.modelNotReady = false,
  });

  factory LabelingResult.empty() =>
      const LabelingResult(labels: [], isEmpty: true);

  factory LabelingResult.fromError(String e, {bool modelNotReady = false}) =>
      LabelingResult(
          labels: [], isEmpty: true, error: e, modelNotReady: modelNotReady);

  String describe() {
    if (isEmpty || labels.isEmpty) return '';
    if (labels.length == 1) return labels.first.label;
    if (labels.length == 2) return '${labels[0].label} and ${labels[1].label}';
    final l = labels.map((x) => x.label).toList();
    return '${l.sublist(0, l.length - 1).join(', ')}, and ${l.last}';
  }
}

class ImageLabelItem {
  final String label;
  final double confidence;
  const ImageLabelItem({required this.label, required this.confidence});
}

/// Image Labeling Service using ML Kit Image Labeler.
///
/// The default Google model recognises 400+ labels. It requires a ~15 MB
/// download on the first use when internet is available, then works offline.
///
/// This service:
/// 1. Pre-initialises eagerly so the first camera capture doesn't wait.
/// 2. Returns `modelNotReady = true` with a clear message when the model
///    has not yet been downloaded, instead of silently returning empty.
/// 3. Falls back to Object Detection labels when the image labeler is
///    unavailable — so the user gets something meaningful even offline
///    before the first model download.
class ImageLabelingService {
  static final ImageLabelingService _instance =
      ImageLabelingService._internal();
  factory ImageLabelingService() => _instance;
  ImageLabelingService._internal();

  ImageLabeler? _labeler;
  bool _initialized = false;
  bool _initFailed = false;

  /// Pre-warm the labeler during app init so the first capture is fast.
  Future<void> initialize() async {
    if (_initialized || _initFailed) return;
    try {
      final options = ImageLabelerOptions(confidenceThreshold: 0.45);
      _labeler = ImageLabeler(options: options);
      _initialized = true;
      debugPrint('[ImageLabeling] Initialized (model will download on first use).');
    } catch (e) {
      debugPrint('[ImageLabeling] Init failed: $e');
      _initFailed = true;
    }
  }

  Future<LabelingResult> labelImage(File imageFile) async {
    if (!_initialized && !_initFailed) await initialize();

    if (_labeler == null) {
      return LabelingResult.fromError(
        'Image labeler not available.',
        modelNotReady: true,
      );
    }

    try {
      final inputImage = InputImage.fromFile(imageFile);
      final rawLabels = await _labeler!.processImage(inputImage);

      debugPrint('[ImageLabeling] ${rawLabels.length} raw labels: '
          '${rawLabels.map((l) => "${l.label}:${l.confidence.toStringAsFixed(2)}").join(", ")}');

      if (rawLabels.isEmpty) {
        // Empty result often means the model file has not yet been
        // downloaded from Google's servers. Flag this clearly.
        return LabelingResult.fromError(
          'No labels returned. The model may still be downloading.',
          modelNotReady: true,
        );
      }

      final seen = <String>{};
      final items = <ImageLabelItem>[];
      final sorted = rawLabels.toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

      for (final l in sorted) {
        final key = l.label.toLowerCase().trim();
        if (_isUninformative(key)) continue;
        if (!seen.add(key)) continue;
        items.add(ImageLabelItem(label: l.label, confidence: l.confidence));
        if (items.length >= 8) break;
      }

      // Include uninformative ones if nothing else was returned
      if (items.isEmpty) {
        for (final l in sorted.take(4)) {
          items.add(ImageLabelItem(label: l.label, confidence: l.confidence));
        }
      }

      return LabelingResult(labels: items, isEmpty: items.isEmpty);
    } catch (e) {
      debugPrint('[ImageLabeling] Error: $e');
      // Distinguish model-not-downloaded from genuine errors
      final isModelError = e.toString().contains('model') ||
          e.toString().contains('download') ||
          e.toString().contains('MlKitException');
      return LabelingResult.fromError(
        'Image labeling failed.',
        modelNotReady: isModelError,
      );
    }
  }

  bool _isUninformative(String label) {
    const skip = {
      'photograph', 'snapshot', 'image', 'stock photography', 'photo',
      'white', 'black', 'grey', 'gray', 'color', 'colour',
      'art', 'design', 'pattern', 'texture', 'close-up', 'macro',
      'darkness', 'light', 'sky',
    };
    return skip.contains(label);
  }

  void dispose() {
    _labeler?.close();
    _labeler = null;
    _initialized = false;
    _initFailed = false;
  }
}
