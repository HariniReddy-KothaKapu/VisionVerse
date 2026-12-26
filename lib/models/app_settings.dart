class AppSettings {
  final double speechRate;
  final double speechPitch;
  final double speechVolume;
  final String speechLanguage;
  final bool autoCapture;
  final bool continuousListening;
  final bool vibrationFeedback;
  final bool onboardingCompleted;
  /// Optional Google Cloud Vision API key for rich scene descriptions.
  /// Leave empty to use the offline-only ML Kit fallback.
  final String visionApiKey;

  const AppSettings({
    this.speechRate = 0.5,
    this.speechPitch = 1.0,
    this.speechVolume = 1.0,
    this.speechLanguage = 'en-IN',
    this.autoCapture = false,
    this.continuousListening = false,
    this.vibrationFeedback = true,
    this.onboardingCompleted = false,
    this.visionApiKey = '',
  });

  AppSettings copyWith({
    double? speechRate,
    double? speechPitch,
    double? speechVolume,
    String? speechLanguage,
    bool? autoCapture,
    bool? continuousListening,
    bool? vibrationFeedback,
    bool? onboardingCompleted,
    String? visionApiKey,
  }) {
    return AppSettings(
      speechRate: speechRate ?? this.speechRate,
      speechPitch: speechPitch ?? this.speechPitch,
      speechVolume: speechVolume ?? this.speechVolume,
      speechLanguage: speechLanguage ?? this.speechLanguage,
      autoCapture: autoCapture ?? this.autoCapture,
      continuousListening: continuousListening ?? this.continuousListening,
      vibrationFeedback: vibrationFeedback ?? this.vibrationFeedback,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      visionApiKey: visionApiKey ?? this.visionApiKey,
    );
  }
}
