/// Centralised spoken response templates.
/// All user-facing strings that are spoken aloud should come from here so they
/// are easy to update or localise without touching business logic.
class ResponseTemplates {
  ResponseTemplates._();

  // ── Camera guidance ───────────────────────────────────────────────────────
  static String cameraReady(String featureName) =>
      'Camera open for $featureName. ';

  static const String capturePrompt =
      'Say capture photo when ready, or tap the capture button.';

  static const String captureFailed =
      'Photo capture failed. Make sure the camera is pointing at the subject '
      'and try again.';

  static const String retakePrompt =
      'Ready for retake. Say capture photo when ready.';

  // ── Image quality ─────────────────────────────────────────────────────────
  static const String tooDark =
      'The image appears too dark. Move to a brighter area or use a light source.';

  static const String tooBright =
      'Too much glare. Move away from direct light.';

  static const String tooBlurry =
      'The image is blurry. Hold the phone steady and try again.';

  static const String imageLooksGood =
      'Image looks good. Say capture photo when ready.';

  // ── Processing ────────────────────────────────────────────────────────────
  static const String processing = 'Processing. Please wait.';
  static const String analyzingScene = 'Analyzing the scene. Please wait.';
  static const String identifyingObjects = 'Identifying objects. Please wait.';
  static const String readingText = 'Reading text. Please wait.';
  static const String analyzingNote = 'Analyzing the banknote. Please wait.';
  static const String readingBus = 'Reading the bus display. Please wait.';
  static const String readingMedicine = 'Reading the medicine label. Please wait.';
  static const String checkingObstacles = 'Checking for obstacles. Please wait.';

  // ── No-result messages ────────────────────────────────────────────────────
  static const String noObjects =
      'I could not identify any objects in this image. '
      'Try better lighting or move closer.';

  static const String noText =
      'I could not find any readable text in this image. '
      'Try moving closer or improving the lighting.';

  static const String noBusText =
      'I could not read any text from the bus display. '
      'Hold the phone steadily and ensure the display is well lit.';

  static const String noMedicineText =
      'I could not read any text from the medicine label. '
      'Ensure the label is facing the camera and well lit, then try again.';

  static const String cancelled = 'Cancelled.';
  static const String ready = 'Ready.';

  // ── Obstacle check ────────────────────────────────────────────────────────
  static String obstaclesFound(String objects) =>
      'I detected $objects ahead. '
      'CAUTION: This is experimental and does not guarantee a safe path. '
      'Always use your cane or guide dog.';

  static const String noObstacles =
      'I could not detect clear objects ahead. '
      'CAUTION: This is experimental and does not guarantee a safe path. '
      'Always use your cane or guide dog.';

  // ── Belongings ────────────────────────────────────────────────────────────
  static const String belongingsNeedBoth =
      'Please tell me both the item and where you kept it. '
      'For example: remember that my keys are in the drawer.';

  static const String belongingsNeedItem =
      'Please tell me what item you are looking for.';

  static const String belongingsNeedForget =
      'Please tell me which item to forget.';

  // ── Medicine disclaimer ───────────────────────────────────────────────────
  static const String medicineDisclaimer =
      'Remember: this feature reads labels and does not replace '
      'professional medical advice. Please confirm with a pharmacist or doctor.';

  // ── Help ──────────────────────────────────────────────────────────────────
  static const String unknownCommand =
      'I didn\'t understand that. Say Help to hear available commands.';

  static const String helpSummary =
      'Available commands: '
      'Describe surroundings. '
      'Identify object. '
      'Read text. '
      'Identify currency. '
      'Read bus number. '
      'Read medicine label. '
      'Check obstacles. '
      'Where are my keys. '
      'Remember my keys are in the drawer. '
      'Capture photo. '
      'Retake photo. '
      'Repeat. '
      'Stop speaking. '
      'Go home. '
      'Help.';

  // ── Onboarding ────────────────────────────────────────────────────────────
  static const String onboarding =
      'Welcome to Vision Verse. This app helps you understand your surroundings '
      'through voice. '
      'You can say: Describe surroundings, Read text, Identify currency, '
      'Read bus number, Read medicine label, Enroll face, Who is this, '
      'Where are my keys, Check obstacles, or Ask anything for general knowledge. '
      'Double-tap anywhere on the screen to start or stop listening. '
      'Say Help at any time to hear available commands. '
      'Say a command or tap the microphone to begin.';

  static const String welcomeBack =
      'Welcome back to Vision Verse. Say a command or tap the microphone.';
}
