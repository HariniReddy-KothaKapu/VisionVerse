import 'package:flutter_test/flutter_test.dart';
import 'package:vision_verse/services/intent_service.dart';

void main() {
  late IntentService service;

  setUp(() {
    service = IntentService();
  });

  group('IntentService — camera features', () {
    test('recognizes describe scene', () {
      expect(service.recognize('describe surroundings').intent, AppIntent.describeScene);
      expect(service.recognize('what is in front of me').intent, AppIntent.describeScene);
      expect(service.recognize('look around').intent, AppIntent.describeScene);
    });

    test('recognizes identify object', () {
      expect(service.recognize('identify object').intent, AppIntent.identifyObject);
      expect(service.recognize('what is this').intent, AppIntent.identifyObject);
      expect(service.recognize('what am i holding').intent, AppIntent.identifyObject);
    });

    test('recognizes read text', () {
      expect(service.recognize('read text').intent, AppIntent.readText);
      expect(service.recognize('read this').intent, AppIntent.readText);
      expect(service.recognize('what does it say').intent, AppIntent.readText);
    });

    test('recognizes identify currency', () {
      expect(service.recognize('identify currency').intent, AppIntent.identifyCurrency);
      expect(service.recognize('what note is this').intent, AppIntent.identifyCurrency);
      expect(service.recognize('identify rupee').intent, AppIntent.identifyCurrency);
    });

    test('recognizes read bus display', () {
      expect(service.recognize('read bus number').intent, AppIntent.readBusDisplay);
      expect(service.recognize('which bus').intent, AppIntent.readBusDisplay);
      expect(service.recognize('read bus display').intent, AppIntent.readBusDisplay);
    });

    test('recognizes read medicine label', () {
      expect(service.recognize('read medicine label').intent, AppIntent.readMedicineLabel);
      expect(service.recognize('read tablet').intent, AppIntent.readMedicineLabel);
      expect(service.recognize('medicine').intent, AppIntent.readMedicineLabel);
    });

    test('recognizes check obstacles', () {
      expect(service.recognize('check obstacles').intent, AppIntent.checkObstacles);
      expect(service.recognize('look for obstacles').intent, AppIntent.checkObstacles);
    });
  });

  group('IntentService — camera controls', () {
    test('recognizes capture photo', () {
      expect(service.recognize('capture photo').intent, AppIntent.capturePhoto);
      expect(service.recognize('take photo').intent, AppIntent.capturePhoto);
      expect(service.recognize('capture now').intent, AppIntent.capturePhoto);
    });

    test('recognizes retake photo', () {
      expect(service.recognize('retake photo').intent, AppIntent.retakePhoto);
      expect(service.recognize('try again').intent, AppIntent.retakePhoto);
    });
  });

  group('IntentService — navigation', () {
    test('recognizes help', () {
      expect(service.recognize('help').intent, AppIntent.help);
      expect(service.recognize('what can you do').intent, AppIntent.help);
    });

    test('recognizes go home', () {
      expect(service.recognize('go home').intent, AppIntent.goHome);
      expect(service.recognize('home').intent, AppIntent.goHome);
    });

    test('recognizes repeat', () {
      expect(service.recognize('repeat').intent, AppIntent.repeat);
      expect(service.recognize('say again').intent, AppIntent.repeat);
    });

    test('recognizes cancel', () {
      expect(service.recognize('cancel').intent, AppIntent.cancel);
      expect(service.recognize('never mind').intent, AppIntent.cancel);
    });

    test('recognizes stop speaking', () {
      expect(service.recognize('stop speaking').intent, AppIntent.stopSpeaking);
      expect(service.recognize('quiet').intent, AppIntent.stopSpeaking);
    });
  });

  group('IntentService — belonging memory', () {
    test('recognizes remember', () {
      final result = service.recognize('my keys are in the top drawer');
      expect(result.intent, AppIntent.rememberBelonging);
    });

    test('recognizes find', () {
      final result = service.recognize('where are my keys');
      expect(result.intent, AppIntent.findBelonging);
    });

    test('recognizes forget', () {
      final result = service.recognize('forget the old charger');
      expect(result.intent, AppIntent.forgetBelonging);
    });

    test('recognizes list', () {
      expect(service.recognize('list all items').intent, AppIntent.listBelongings);
    });
  });

  group('IntentService — unknown', () {
    test('returns unknown for random text', () {
      expect(service.recognize('banana hammock').intent, AppIntent.unknown);
      expect(service.recognize('').intent, AppIntent.unknown);
    });
  });
}
