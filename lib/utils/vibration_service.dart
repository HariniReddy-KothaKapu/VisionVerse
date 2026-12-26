import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// Simple vibration feedback helper.
/// Uses HapticFeedback (no extra plugin needed).
class VibrationService {
  VibrationService._();

  /// Short tap — confirms a successful capture or action.
  static Future<void> light() async {
    try {
      await HapticFeedback.lightImpact();
    } catch (e) {
      debugPrint('Haptic light error: $e');
    }
  }

  /// Medium — used when starting a voice recording session.
  static Future<void> medium() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('Haptic medium error: $e');
    }
  }

  /// Heavy — used for errors or warnings.
  static Future<void> heavy() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (e) {
      debugPrint('Haptic heavy error: $e');
    }
  }

  /// Selection click — used for list item navigation.
  static Future<void> selection() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (e) {
      debugPrint('Haptic selection error: $e');
    }
  }
}
