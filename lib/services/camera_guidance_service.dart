import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

enum GuidanceState {
  noTarget,
  tooBlurry,
  tooDark,
  tooBright,
  toFarOrSmall,
  good,
  unknown,
}

class GuidanceResult {
  final GuidanceState state;
  final String message;
  final bool canCapture;

  const GuidanceResult({
    required this.state,
    required this.message,
    required this.canCapture,
  });
}

class CameraGuidanceService {
  static final CameraGuidanceService _instance = CameraGuidanceService._internal();
  factory CameraGuidanceService() => _instance;
  CameraGuidanceService._internal();

  // Throttle guidance to avoid overwhelming the user
  DateTime _lastGuidance = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _guidanceCooldown = Duration(seconds: 3);
  GuidanceState _lastState = GuidanceState.unknown;

  /// Analyze a camera preview frame for image quality guidance.
  /// Returns null if within cooldown and state hasn't changed.
  Future<GuidanceResult?> analyzeFrame(CameraImage frame) async {
    try {
      final result = await compute(_analyzeFrameIsolate, _FrameData(
        planes: frame.planes.map((p) => p.bytes).toList(),
        width: frame.width,
        height: frame.height,
        format: frame.format.group,
      ));

      final now = DateTime.now();
      final cooldownExpired = now.difference(_lastGuidance) > _guidanceCooldown;
      final stateChanged = result.state != _lastState;

      if (stateChanged || cooldownExpired) {
        _lastGuidance = now;
        _lastState = result.state;
        return result;
      }
      return null;
    } catch (e) {
      debugPrint('Frame analysis error: $e');
      return null;
    }
  }

  /// Analyze a captured image file for quality.
  Future<GuidanceResult> analyzeImageQuality(List<int> imageBytes) async {
    try {
      final result = await compute(_analyzeImageIsolate, imageBytes);
      return result;
    } catch (e) {
      debugPrint('Image quality analysis error: $e');
      return const GuidanceResult(
        state: GuidanceState.unknown,
        message: 'Image quality could not be assessed.',
        canCapture: true,
      );
    }
  }

  void reset() {
    _lastGuidance = DateTime.fromMillisecondsSinceEpoch(0);
    _lastState = GuidanceState.unknown;
  }
}

class _FrameData {
  final List<Uint8List> planes;
  final int width;
  final int height;
  final ImageFormatGroup format;

  _FrameData({
    required this.planes,
    required this.width,
    required this.height,
    required this.format,
  });
}

GuidanceResult _analyzeFrameIsolate(_FrameData data) {
  try {
    if (data.planes.isEmpty) {
      return const GuidanceResult(
        state: GuidanceState.unknown,
        message: 'Hold the phone steady.',
        canCapture: true,
      );
    }
    // Use Y plane (luminance) for quick brightness assessment
    final yPlane = data.planes[0];
    return _assessLuminance(yPlane, data.width, data.height);
  } catch (e) {
    return const GuidanceResult(
      state: GuidanceState.unknown,
      message: 'Hold the phone steady.',
      canCapture: true,
    );
  }
}

GuidanceResult _analyzeImageIsolate(List<int> bytes) {
  try {
    final image = img.decodeImage(Uint8List.fromList(bytes));
    if (image == null) {
      return const GuidanceResult(
        state: GuidanceState.unknown,
        message: 'Could not read the captured image.',
        canCapture: false,
      );
    }

    // Sample brightness
    double totalLuminance = 0;
    int samples = 0;
    final stepX = math.max(1, image.width ~/ 20);
    final stepY = math.max(1, image.height ~/ 20);
    for (int y = 0; y < image.height; y += stepY) {
      for (int x = 0; x < image.width; x += stepX) {
        final pixel = image.getPixel(x, y);
        final r = pixel.r;
        final g = pixel.g;
        final b = pixel.b;
        totalLuminance += (0.299 * r + 0.587 * g + 0.114 * b);
        samples++;
      }
    }
    if (samples == 0) {
      return const GuidanceResult(
        state: GuidanceState.good,
        message: 'Image looks good.',
        canCapture: true,
      );
    }
    final avgLuminance = totalLuminance / samples;

    if (avgLuminance < 25) {
      return const GuidanceResult(
        state: GuidanceState.tooDark,
        message: 'The image appears too dark. Move to a brighter area or use a light source.',
        canCapture: false,
      );
    }
    if (avgLuminance > 235) {
      return const GuidanceResult(
        state: GuidanceState.tooBright,
        message: 'The image appears overexposed. Reduce the light or move slightly.',
        canCapture: false,
      );
    }

    // Laplacian-based blur estimate on downsampled image
    // Threshold lowered from 8.0 to 3.0 — real-world scenes with texture
    // legitimately score below 8.0 and were being rejected incorrectly.
    final blurScore = _estimateBlur(image);
    if (blurScore < 3.0) {
      return const GuidanceResult(
        state: GuidanceState.tooBlurry,
        message: 'The image is very blurry. Hold the phone steady and try again.',
        canCapture: false,
      );
    }

    return const GuidanceResult(
      state: GuidanceState.good,
      message: 'Image looks good.',
      canCapture: true,
    );
  } catch (e) {
    return const GuidanceResult(
      state: GuidanceState.unknown,
      message: 'Image analysis failed. Proceeding with capture.',
      canCapture: true,
    );
  }
}

GuidanceResult _assessLuminance(Uint8List yPlane, int width, int height) {
  double totalLum = 0;
  int samples = 0;
  final step = math.max(1, (width * height) ~/ 400);
  for (int i = 0; i < yPlane.length; i += step) {
    totalLum += yPlane[i];
    samples++;
  }
  if (samples == 0) {
    return const GuidanceResult(
      state: GuidanceState.unknown,
      message: 'Hold the phone steady.',
      canCapture: true,
    );
  }
  final avg = totalLum / samples;
  if (avg < 25) {
    return const GuidanceResult(
      state: GuidanceState.tooDark,
      message: 'The area appears too dark. Move to better lighting.',
      canCapture: false,
    );
  }
  if (avg > 235) {
    return const GuidanceResult(
      state: GuidanceState.tooBright,
      message: 'Too much glare. Move away from direct light.',
      canCapture: false,
    );
  }
  return const GuidanceResult(
    state: GuidanceState.good,
    message: 'Lighting looks good. Say Capture photo when ready.',
    canCapture: true,
  );
}

double _estimateBlur(img.Image image) {
  // Laplacian variance on grayscale thumbnail
  final small = img.copyResize(image, width: 100, height: 100);
  final gray = img.grayscale(small);
  double sumSq = 0;
  int count = 0;
  for (int y = 1; y < gray.height - 1; y++) {
    for (int x = 1; x < gray.width - 1; x++) {
      final center = gray.getPixel(x, y).r.toDouble();
      final top = gray.getPixel(x, y - 1).r.toDouble();
      final bottom = gray.getPixel(x, y + 1).r.toDouble();
      final left = gray.getPixel(x - 1, y).r.toDouble();
      final right = gray.getPixel(x + 1, y).r.toDouble();
      final lap = (4 * center - top - bottom - left - right).abs();
      sumSq += lap * lap;
      count++;
    }
  }
  return count > 0 ? math.sqrt(sumSq / count) : 0.0;
}
