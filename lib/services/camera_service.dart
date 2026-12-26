import 'dart:io';
import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

enum CameraState { uninitialized, initializing, ready, capturing, disposed, error }

class CameraService {
  static final CameraService _instance = CameraService._internal();
  factory CameraService() => _instance;
  CameraService._internal();

  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  CameraState _state = CameraState.uninitialized;
  String? _errorMessage;

  CameraState get state => _state;
  CameraController? get controller => _controller;
  bool get isReady => _state == CameraState.ready;
  String? get errorMessage => _errorMessage;

  Future<bool> initialize() async {
    try {
      _state = CameraState.initializing;
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        _state = CameraState.error;
        _errorMessage = 'No cameras found on this device.';
        return false;
      }
      // Prefer back camera
      final camera = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );
      await _initController(camera);
      return _state == CameraState.ready;
    } catch (e) {
      debugPrint('Camera init error: $e');
      _state = CameraState.error;
      _errorMessage = 'Camera initialization failed: $e';
      return false;
    }
  }

  Future<void> _initController(CameraDescription camera) async {
    await disposeController();
    try {
      _controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await _controller!.initialize();
      _state = CameraState.ready;
      _errorMessage = null;
    } catch (e) {
      debugPrint('Controller init error: $e');
      _state = CameraState.error;
      _errorMessage = 'Failed to open camera: $e';
    }
  }

  Future<File?> captureImage() async {
    if (_controller == null || !isReady) {
      debugPrint('Camera not ready for capture');
      return null;
    }
    try {
      _state = CameraState.capturing;
      final xFile = await _controller!.takePicture();
      _state = CameraState.ready;
      return File(xFile.path);
    } catch (e) {
      debugPrint('Capture error: $e');
      _state = CameraState.error;
      _errorMessage = 'Failed to capture image: $e';
      // Try to recover
      await _recoverCamera();
      return null;
    }
  }

  Future<void> _recoverCamera() async {
    try {
      if (_cameras.isNotEmpty) {
        final camera = _cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => _cameras.first,
        );
        await _initController(camera);
      }
    } catch (e) {
      debugPrint('Camera recovery error: $e');
    }
  }

  /// Starts streaming frames for preview analysis.
  Future<void> startImageStream(void Function(CameraImage image) onImage) async {
    try {
      if (isReady && !(_controller?.value.isStreamingImages ?? false)) {
        await _controller?.startImageStream(onImage);
      }
    } catch (e) {
      debugPrint('Start stream error: $e');
    }
  }

  /// Stops the frame stream.
  Future<void> stopImageStream() async {
    try {
      if (_controller?.value.isStreamingImages ?? false) {
        await _controller?.stopImageStream();
      }
    } catch (e) {
      debugPrint('Stop stream error: $e');
    }
  }

  Future<void> disposeController() async {
    try {
      if (_controller != null) {
        if (_controller!.value.isStreamingImages) {
          await _controller!.stopImageStream();
        }
        await _controller!.dispose();
        _controller = null;
      }
    } catch (e) {
      debugPrint('Dispose error: $e');
    }
    _state = CameraState.disposed;
  }

  /// Clean up temporary image file.
  Future<void> deleteImage(File? file) async {
    try {
      if (file != null && await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Delete image error: $e');
    }
  }
}
