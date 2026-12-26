import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_verse/services/belongings_service.dart';

/// Mock path_provider so the service can write JSON files during tests.
class _MockPathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  late Directory _tempDir;

  void setTempDir(Directory dir) => _tempDir = dir;

  @override
  Future<String?> getApplicationDocumentsPath() async => _tempDir.path;

  @override
  Future<String?> getTemporaryPath() async => _tempDir.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BelongingsService service;
  late Directory tempDir;
  late _MockPathProvider mockPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('vv_test_');
    mockPath = _MockPathProvider();
    mockPath.setTempDir(tempDir);
    PathProviderPlatform.instance = mockPath;
    service = BelongingsService();
    await service.clearAll();
  });

  tearDown(() async {
    try { await tempDir.delete(recursive: true); } catch (_) {}
  });

  group('BelongingsService', () {
    test('remember saves an item', () async {
      final result = await service.remember('keys', 'top drawer');
      expect(result.success, isTrue);
      expect(result.message, contains('keys'));
      expect(result.message, contains('top drawer'));
    });

    test('find returns correct location', () async {
      await service.remember('wallet', 'backpack');
      final result = await service.find('wallet');
      expect(result.success, isTrue);
      expect(result.message, contains('backpack'));
    });

    test('find returns not-found message for unknown item', () async {
      final result = await service.find('nonexistent item');
      expect(result.success, isFalse);
      expect(result.message.toLowerCase(), contains("don't have a record"));
    });

    test('remember updates existing item', () async {
      await service.remember('keys', 'top drawer');
      await service.remember('keys', 'bedside table');
      // Should have updated, not duplicated
      final listResult = await service.listAll();
      expect(listResult.matches?.length, equals(1));
    });

    test('forget removes an item', () async {
      await service.remember('glasses', 'shelf');
      final forgot = await service.forget('glasses');
      expect(forgot.success, isTrue);
      final found = await service.find('glasses');
      expect(found.success, isFalse);
    });

    test('list all returns stored items', () async {
      await service.remember('phone', 'table');
      await service.remember('charger', 'drawer');
      final result = await service.listAll();
      expect(result.success, isTrue);
      expect(result.matches?.length, equals(2));
    });

    test('list all returns empty message when no items', () async {
      final result = await service.listAll();
      expect(result.success, isTrue);
      expect(result.message.toLowerCase(), contains("haven't stored"));
    });

    test('empty item returns error', () async {
      final result = await service.remember('', 'somewhere');
      expect(result.success, isFalse);
    });

    test('empty location returns error', () async {
      final result = await service.remember('keys', '');
      expect(result.success, isFalse);
    });
  });
}
