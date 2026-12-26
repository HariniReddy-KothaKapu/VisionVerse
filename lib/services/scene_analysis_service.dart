import 'dart:io';
import 'gemini_vision_service.dart';
import 'local_storage_service.dart';

/// Scene Analysis Service — uses Google Gemini API for accurate descriptions.
///
/// Gemini 1.5 Flash can:
/// - Identify specific objects by name (mosquito bat, laptop, keyboard)
/// - Describe people's appearance, clothing, glasses, posture
/// - Describe colours, positions, scene context
/// - Generate natural language descriptions
///
/// Free tier: 15 requests/minute, 1500 requests/day.
/// Get key from: https://aistudio.google.com/apikey (no 2SV needed, no GCP project)
class SceneAnalysisService {
  static final SceneAnalysisService _instance =
      SceneAnalysisService._internal();
  factory SceneAnalysisService() => _instance;
  SceneAnalysisService._internal();

  final GeminiVisionService _gemini = GeminiVisionService();
  final LocalStorageService _storage = LocalStorageService();

  Future<String> describeScene(File imageFile) async {
    final settings = await _storage.loadSettings();
    final apiKey = settings.visionApiKey.trim();

    if (apiKey.isEmpty) {
      return 'No API key configured. Open Settings, go to Scene Description, '
          'and paste your free Gemini API key from aistudio.google.com/apikey';
    }

    return await _gemini.describeScene(imageFile, apiKey);
  }

  Future<String> identifyObject(File imageFile) async {
    final settings = await _storage.loadSettings();
    final apiKey = settings.visionApiKey.trim();

    if (apiKey.isEmpty) {
      return 'No API key configured. Open Settings to add your free Gemini API key.';
    }

    return await _gemini.identifyObject(imageFile, apiKey);
  }

  Future<String> checkObstacles(File imageFile) async {
    final settings = await _storage.loadSettings();
    final apiKey = settings.visionApiKey.trim();

    if (apiKey.isEmpty) {
      return 'No API key configured. Open Settings to add your free Gemini API key.';
    }

    return await _gemini.checkObstacles(imageFile, apiKey);
  }

  Future<String> answerQuestion(File imageFile, String question) async {
    // For question mode, just run full scene description
    return await describeScene(imageFile);
  }
}
