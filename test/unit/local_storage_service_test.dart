import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_verse/models/app_settings.dart';
import 'package:vision_verse/services/local_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    service = LocalStorageService();
  });

  group('LocalStorageService — settings', () {
    test('returns defaults when nothing saved', () async {
      final settings = await service.loadSettings();
      expect(settings.speechRate, equals(0.5));
      expect(settings.speechPitch, equals(1.0));
      expect(settings.onboardingCompleted, isFalse);
    });

    test('saves and reloads settings', () async {
      const updated = AppSettings(
        speechRate: 0.7,
        speechPitch: 1.2,
        onboardingCompleted: true,
      );
      await service.saveSettings(updated);
      final loaded = await service.loadSettings();
      expect(loaded.speechRate, closeTo(0.7, 0.01));
      expect(loaded.speechPitch, closeTo(1.2, 0.01));
      expect(loaded.onboardingCompleted, isTrue);
    });
  });
}
