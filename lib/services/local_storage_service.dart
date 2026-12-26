import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import '../models/belonging.dart';
import '../models/activity_item.dart';
import '../models/app_settings.dart';
import '../models/face_person.dart';

class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  factory LocalStorageService() => _instance;
  LocalStorageService._internal();

  static const String _belongingsFile = 'belongings.json';
  static const String _activityFile = 'activity.json';
  static const String _facePersonsFile = 'face_persons.json';
  static const int _maxActivityItems = 50;

  // ── Settings ───────────────────────────────────────────────────────────────

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppSettings(
        speechRate: prefs.getDouble('speechRate') ?? 0.5,
        speechPitch: prefs.getDouble('speechPitch') ?? 1.0,
        speechVolume: prefs.getDouble('speechVolume') ?? 1.0,
        speechLanguage: prefs.getString('speechLanguage') ?? 'en-IN',
        autoCapture: prefs.getBool('autoCapture') ?? false,
        continuousListening: prefs.getBool('continuousListening') ?? false,
        vibrationFeedback: prefs.getBool('vibrationFeedback') ?? true,
        onboardingCompleted: prefs.getBool('onboardingCompleted') ?? false,
        visionApiKey: prefs.getString('visionApiKey') ?? '',
      );
    } catch (e) {
      debugPrint('Load settings error: $e');
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('speechRate', settings.speechRate);
      await prefs.setDouble('speechPitch', settings.speechPitch);
      await prefs.setDouble('speechVolume', settings.speechVolume);
      await prefs.setString('speechLanguage', settings.speechLanguage);
      await prefs.setBool('autoCapture', settings.autoCapture);
      await prefs.setBool('continuousListening', settings.continuousListening);
      await prefs.setBool('vibrationFeedback', settings.vibrationFeedback);
      await prefs.setBool('onboardingCompleted', settings.onboardingCompleted);
      await prefs.setString('visionApiKey', settings.visionApiKey);
    } catch (e) {
      debugPrint('Save settings error: $e');
    }
  }

  // ── Belongings ─────────────────────────────────────────────────────────────

  Future<List<Belonging>> loadBelongings() async {
    try {
      final file = await _getFile(_belongingsFile);
      if (!await file.exists()) return [];
      final contents = await file.readAsString();
      return Belonging.listFromJson(contents);
    } catch (e) {
      debugPrint('Load belongings error: $e');
      return [];
    }
  }

  Future<void> saveBelongings(List<Belonging> items) async {
    try {
      final file = await _getFile(_belongingsFile);
      await file.writeAsString(Belonging.listToJson(items));
    } catch (e) {
      debugPrint('Save belongings error: $e');
    }
  }

  Future<void> clearBelongings() async {
    try {
      final file = await _getFile(_belongingsFile);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Clear belongings error: $e');
    }
  }

  // ── Activity ───────────────────────────────────────────────────────────────

  Future<List<ActivityItem>> loadActivity() async {
    try {
      final file = await _getFile(_activityFile);
      if (!await file.exists()) return [];
      final contents = await file.readAsString();
      return ActivityItem.listFromJson(contents);
    } catch (e) {
      debugPrint('Load activity error: $e');
      return [];
    }
  }

  Future<void> addActivity(ActivityItem item) async {
    try {
      final items = await loadActivity();
      items.insert(0, item);
      if (items.length > _maxActivityItems) {
        items.removeRange(_maxActivityItems, items.length);
      }
      final file = await _getFile(_activityFile);
      await file.writeAsString(ActivityItem.listToJson(items));
    } catch (e) {
      debugPrint('Add activity error: $e');
    }
  }

  Future<void> clearActivity() async {
    try {
      final file = await _getFile(_activityFile);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Clear activity error: $e');
    }
  }

  Future<void> clearAllData() async {
    await clearBelongings();
    await clearActivity();
    await clearFacePersons();
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString('speechLanguage');
      await prefs.clear();
      if (lang != null) await prefs.setString('speechLanguage', lang);
    } catch (e) {
      debugPrint('Clear all data error: $e');
    }
  }

  // ── Face Persons ───────────────────────────────────────────────────────────

  Future<List<FacePerson>> loadFacePersons() async {
    try {
      final file = await _getFile(_facePersonsFile);
      if (!await file.exists()) return [];
      final contents = await file.readAsString();
      return FacePerson.listFromJson(contents);
    } catch (e) {
      debugPrint('Load face persons error: $e');
      return [];
    }
  }

  Future<void> saveFacePersons(List<FacePerson> persons) async {
    try {
      final file = await _getFile(_facePersonsFile);
      await file.writeAsString(FacePerson.listToJson(persons));
    } catch (e) {
      debugPrint('Save face persons error: $e');
    }
  }

  Future<void> clearFacePersons() async {
    try {
      final file = await _getFile(_facePersonsFile);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Clear face persons error: $e');
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Future<File> _getFile(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  Future<String> getStorageInfo() async {
    try {
      final belongings = await loadBelongings();
      final activity = await loadActivity();
      return '${belongings.length} items stored. ${activity.length} activity records.';
    } catch (e) {
      return 'Storage unavailable.';
    }
  }
}
