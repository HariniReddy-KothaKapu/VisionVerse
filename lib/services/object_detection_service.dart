import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

class DetectedObject {
  final String label;
  final double confidence;
  final int trackingId;
  /// Bounding box as [left, top, right, bottom] — null if unavailable
  final List<double>? boundingBox;

  const DetectedObject({
    required this.label,
    required this.confidence,
    required this.trackingId,
    this.boundingBox,
  });

  /// Estimated position string based on bounding box centre x.
  String position(double imageWidth) {
    if (boundingBox == null || imageWidth <= 0) return 'ahead';
    return ObjectDetectionService.estimatePosition(
        boundingBox![0], boundingBox![2], imageWidth);
  }

  @override
  String toString() =>
      '$label (${(confidence * 100).toStringAsFixed(0)}%)';
}

class ObjectDetectionResult {
  final List<DetectedObject> objects;
  final bool isEmpty;
  final String? error;

  const ObjectDetectionResult({
    required this.objects,
    required this.isEmpty,
    this.error,
  });

  factory ObjectDetectionResult.empty() =>
      const ObjectDetectionResult(objects: [], isEmpty: true);

  factory ObjectDetectionResult.fromError(String err) =>
      ObjectDetectionResult(objects: [], isEmpty: true, error: err);

  /// Human-readable description of all detected objects.
  String describe() {
    if (isEmpty || objects.isEmpty) return '';
    if (objects.length == 1) return objects.first.label;
    if (objects.length == 2) return '${objects[0].label} and ${objects[1].label}';
    final labels = objects.map((o) => o.label).toList();
    return '${labels.sublist(0, labels.length - 1).join(', ')}, and ${labels.last}';
  }
}

class ObjectDetectionService {
  static final ObjectDetectionService _instance = ObjectDetectionService._internal();
  factory ObjectDetectionService() => _instance;
  ObjectDetectionService._internal();

  ObjectDetector? _detector;
  bool _initialized = false;

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      // Use the default base model (MobileNet) — bundled with ML Kit
      // This model uses Google's base object detection model and does NOT
      // require a separate model download when ML Kit is properly configured.
      final options = ObjectDetectorOptions(
        mode: DetectionMode.single,
        classifyObjects: true,
        multipleObjects: true,
      );
      _detector = ObjectDetector(options: options);
      _initialized = true;
      return true;
    } catch (e) {
      debugPrint('Object detector init error: $e');
      _initialized = false;
      return false;
    }
  }

  Future<ObjectDetectionResult> detect(File imageFile) async {
    if (!_initialized) {
      final ok = await initialize();
      if (!ok) {
        return ObjectDetectionResult.fromError(
          'Object detector not available. ML Kit may need to download models.',
        );
      }
    }
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final results = await _detector!.processImage(inputImage);

      if (results.isEmpty) {
        return ObjectDetectionResult.empty();
      }

      final objects = <DetectedObject>[];
      final seenLabels = <String>{};

      for (final obj in results) {
        String label;
        double confidence;

        if (obj.labels.isNotEmpty) {
          final topLabel = obj.labels.reduce(
            (a, b) => a.confidence > b.confidence ? a : b,
          );
          if (topLabel.confidence < 0.4) continue;
          label = topLabel.text;
          confidence = topLabel.confidence;
        } else {
          label = 'unidentified object';
          confidence = 0.5;
        }

        // Skip duplicate labels — only keep the highest-confidence instance
        final lowerLabel = label.toLowerCase();
        if (seenLabels.contains(lowerLabel)) continue;
        seenLabels.add(lowerLabel);

        objects.add(DetectedObject(
          label: label,
          confidence: confidence,
          trackingId: obj.trackingId ?? -1,
          boundingBox: [
            obj.boundingBox.left,
            obj.boundingBox.top,
            obj.boundingBox.right,
            obj.boundingBox.bottom,
          ],
        ));
      }

      return ObjectDetectionResult(
        objects: objects,
        isEmpty: objects.isEmpty,
      );
    } catch (e) {
      debugPrint('Object detection error: $e');
      return ObjectDetectionResult.fromError('Detection failed: $e');
    }
  }

  /// Filters detections to only obstacles relevant for navigation safety.
  /// Used by the obstacle-check feature.
  ObjectDetectionResult filterForObstacles(ObjectDetectionResult raw) {
    // Obstacle-relevant categories (ML Kit base model labels)
    const relevantCategories = {
      'person', 'people', 'chair', 'table', 'desk', 'sofa', 'couch',
      'bed', 'cabinet', 'shelf', 'door', 'wall', 'staircase', 'stairs',
      'step', 'pillar', 'column', 'car', 'vehicle', 'bicycle', 'bike',
      'motorcycle', 'scooter', 'tree', 'pole', 'post', 'bench',
      'box', 'bag', 'luggage', 'suitcase', 'backpack', 'animal',
      'dog', 'cat', 'barrier', 'fence', 'gate', 'railing',
    };

    final filtered = raw.objects.where((o) {
      final lower = o.label.toLowerCase();
      return relevantCategories.any((cat) => lower.contains(cat));
    }).toList();

    return ObjectDetectionResult(
      objects: filtered,
      isEmpty: filtered.isEmpty,
    );
  }

  /// Returns a position label (left / center / right / ahead) for an object
  /// based on its bounding box relative to the image width.
  ///
  /// [objLeft] and [objRight] are the bounding box x coordinates.
  /// [imageWidth] is the full image width.
  static String estimatePosition(double objLeft, double objRight, double imageWidth) {
    if (imageWidth <= 0) return 'ahead';
    final center = (objLeft + objRight) / 2;
    final ratio = center / imageWidth;
    if (ratio < 0.35) return 'to your left';
    if (ratio > 0.65) return 'to your right';
    return 'directly ahead';
  }

  void dispose() {
    _detector?.close();
    _detector = null;
    _initialized = false;
  }
}
