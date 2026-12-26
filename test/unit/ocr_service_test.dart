import 'package:flutter_test/flutter_test.dart';
import 'package:vision_verse/services/ocr_service.dart';

void main() {
  late OcrService service;

  setUp(() {
    service = OcrService();
  });

  group('OcrService — bus number extraction', () {
    test('extracts simple route number', () {
      expect(service.extractBusNumber('21B'), equals('21B'));
    });

    test('extracts number from longer text', () {
      final num = service.extractBusNumber('Route 310 to City Center');
      expect(num, isNotNull);
    });

    test('returns null for empty text', () {
      expect(service.extractBusNumber(''), isNull);
    });

    test('handles alphabetic prefix routes', () {
      final num = service.extractBusNumber('A15 Express');
      expect(num, isNotNull);
    });
  });

  group('OcrService — medicine label parsing', () {
    test('extracts name from first line', () {
      const text = 'Paracetamol 500mg\nTablets\nTake 1 twice daily';
      final parsed = service.parseMedicineLabel(text);
      expect(parsed['name'], isNotNull);
    });

    test('extracts strength information', () {
      const text = 'Medicine\n500mg Tablets\nExp 12/2026';
      final parsed = service.parseMedicineLabel(text);
      // Should find something with mg/tab
      expect(parsed['strength_or_form'] != null || parsed['expiry'] != null, isTrue);
    });

    test('returns empty map for empty text', () {
      final parsed = service.parseMedicineLabel('');
      expect(parsed, isEmpty);
    });

    test('extracts expiry from label', () {
      const text = 'Drug Name\nExpiry: 06/2027\nBatch: AB1234';
      final parsed = service.parseMedicineLabel(text);
      expect(parsed['expiry'], isNotNull);
    });
  });
}
