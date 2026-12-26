# Vision Verse

**A voice-first Android application for blind and visually impaired users.**

Vision Verse lets you understand your surroundings, read text, identify Indian
currency, read bus displays, read medicine labels, and remember where you kept
your belongings — all controlled entirely by voice.

---

## Features

| Feature | Voice command | Engine |
|---|---|---|
| Scene description | "Describe surroundings" | ML Kit Object Detection + OCR |
| Object identification | "What is this?" | ML Kit Object Detection |
| Read text | "Read text" | ML Kit Text Recognition |
| Indian currency | "Identify currency" | OCR fallback (TFLite-ready) |
| Bus display | "Read bus number" | ML Kit OCR + parser |
| Medicine label | "Read medicine label" | ML Kit OCR + parser |
| Obstacle check *(experimental)* | "Check obstacles" | ML Kit Object Detection |
| Belongings memory | "Where are my keys?" | Local JSON storage |
| Help | "Help" | TTS |

---

## Quick start

```bat
:: Add Flutter to PATH (Windows)
set PATH=%USERPROFILE%\flutter\bin;%PATH%
set ANDROID_SDK_ROOT=%LOCALAPPDATA%\Android\Sdk

:: Get dependencies
flutter pub get

:: Run on a connected Android phone (USB debugging on)
flutter run --release

:: Or build the APK
flutter build apk --release
:: Output: build\app\outputs\flutter-apk\app-release.apk
```

---

## Run tests

```bat
flutter test test/unit/
```

38 unit tests cover intent routing, belongings CRUD, OCR parsing, and settings.

---

## Install the APK on a phone

1. Copy `build\app\outputs\flutter-apk\app-release.apk` to the device.
2. Enable **Settings → Install unknown apps** for your file manager.
3. Open the APK and tap Install.

Or via ADB:

```bat
adb install build\app\outputs\flutter-apk\app-release.apk
```

---

## Currency model (optional upgrade)

The current release uses OCR to read the denomination printed on a banknote.
To upgrade to a trained MobileNetV2 classifier, follow the instructions in
`assets/models/README.md`.

---

## Permissions used

| Permission | Why |
|---|---|
| `CAMERA` | Image capture for all vision features |
| `RECORD_AUDIO` | Voice commands |
| `INTERNET` | ML Kit model download on first use only |
| `VIBRATE` | Optional haptic feedback |

---

## Project structure

```
lib/
  main.dart            app entry point
  app.dart             MaterialApp + dark theme
  models/              data classes (Belonging, ActivityItem, AppSettings)
  screens/             6 screens (home, camera, belongings, activity, settings, help)
  services/            13 services (STT, TTS, OCR, detection, camera, intent, storage…)
  widgets/             4 reusable accessible widgets
  theme/               high-contrast dark theme
  utils/               response templates, vibration helper
assets/
  models/              place currency_model.tflite here (see README inside)
test/
  unit/                38 passing unit tests
```

---

## Limitations

- **Currency recognition** uses OCR fallback. A TFLite model would be more reliable.
- **Obstacle check** is experimental — single-frame detection only, not continuous.
- **Vision-language model** (open-ended image Q&A) is not included — requires 2–8 GB.
- **Offline STT** depends on the device's installed offline Google speech pack.
- No internet is required after ML Kit models are downloaded on first use.
