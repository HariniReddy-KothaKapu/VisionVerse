import 'package:flutter_test/flutter_test.dart';
import 'package:vision_verse/services/general_assistant_service.dart';

void main() {
  late GeneralAssistantService service;

  setUp(() {
    service = GeneralAssistantService();
    service.clearHistory();
  });

  group('GeneralAssistantService — local answers (no internet)', () {
    test('returns current time', () async {
      final result = await service.answer('what is the time');
      expect(result.answer.toLowerCase(), contains('time'));
      expect(result.sourceLabel, equals('Local'));
    });

    test('returns current date', () async {
      final result = await service.answer('what is today\'s date');
      expect(result.answer.toLowerCase(), anyOf(
        contains('monday'), contains('tuesday'), contains('wednesday'),
        contains('thursday'), contains('friday'), contains('saturday'),
        contains('sunday'),
      ));
      expect(result.sourceLabel, equals('Local'));
    });

    test('handles basic addition', () async {
      final result = await service.answer('what is 10 plus 5');
      expect(result.answer, contains('15'));
      expect(result.sourceLabel, equals('Maths'));
    });

    test('handles multiplication', () async {
      final result = await service.answer('what is 6 times 7');
      expect(result.answer, contains('42'));
      expect(result.sourceLabel, equals('Maths'));
    });

    test('handles subtraction', () async {
      final result = await service.answer('what is 20 minus 8');
      expect(result.answer, contains('12'));
    });

    test('handles division', () async {
      final result = await service.answer('what is 100 divided by 4');
      expect(result.answer, contains('25'));
    });

    test('handles division by zero', () async {
      final result = await service.answer('what is 5 divided by 0');
      expect(result.answer.toLowerCase(), contains('undefined'));
    });

    test('handles square root', () async {
      final result = await service.answer('what is the square root of 144');
      expect(result.answer, contains('12'));
    });

    test('handles km to miles conversion', () async {
      final result = await service.answer('100 km to miles');
      expect(result.answer, contains('62'));
      expect(result.sourceLabel, equals('Conversion'));
    });

    test('handles celsius to fahrenheit', () async {
      final result = await service.answer('0 celsius to fahrenheit');
      expect(result.answer, contains('32'));
    });

    test('returns AI definition locally', () async {
      final result = await service.answer('what is artificial intelligence');
      expect(result.answer.toLowerCase(), contains('artificial intelligence'));
      expect(result.sourceLabel, equals('Local'));
    });

    test('returns machine learning definition locally', () async {
      final result = await service.answer('what is machine learning');
      expect(result.answer.toLowerCase(), contains('machine learning'));
    });

    test('handles weather question gracefully', () async {
      final result = await service.answer('what is the weather today');
      expect(result.answer.toLowerCase(), contains('weather'));
      expect(result.sourceLabel, equals('Local'));
    });

    test('handles app capability question', () async {
      final result = await service.answer('what can you do');
      expect(result.answer.toLowerCase(), contains('vision verse'));
    });

    test('repeat returns last answer', () async {
      await service.answer('what is 3 plus 3');
      final repeat = await service.answer('repeat');
      expect(repeat.answer, contains('6'));
    });

    test('handles empty input', () async {
      final result = await service.answer('');
      expect(result.answer, isNotEmpty);
    });
  });

  group('GeneralAssistantService — intent routing', () {
    test('does not confuse math with camera commands', () async {
      // A math question should NOT trigger camera features
      final result = await service.answer('what is 50 times 2');
      expect(result.answer, contains('100'));
      expect(result.sourceLabel, equals('Maths'));
    });

    test('conversion handles kg to pounds', () async {
      final result = await service.answer('10 kg to pounds');
      // 10kg ≈ 22.04 pounds
      expect(result.answer, contains('22'));
      expect(result.sourceLabel, equals('Conversion'));
    });
  });
}
