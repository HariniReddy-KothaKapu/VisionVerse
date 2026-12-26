# Vision Verse — Voice-First AI Assistant for Blind & Visually Impaired Users

## Quick Start

### Run on a connected Android phone
```
# Add Flutter to PATH first (one-time setup in your terminal):
set PATH=%USERPROFILE%\flutter\bin;%PATH%

# Install on device (USB debugging must be enabled)
flutter run --release
```

### Install the APK directly
```
build\app\outputs\flutter-apk\app-release.apk
```
Copy to phone via USB or share via any file transfer method, then open it to install.

### Run unit tests
```
flutter test test/unit/
```

### Run static analysis
```
flutter analyze
```

---

## Project Structure

```
lib/
  main.dart                    — App entry point, orientation lock
  app.dart                     — MaterialApp with dark accessible theme

  models/
    belonging.dart             — Belonging item model + JSON serialization
    activity_item.dart         — Activity history model
    app_settings.dart          — Settings data class

  screens/
    home_screen.dart           — Main voice-command hub, feature routing
    camera_screen.dart         — Shared camera capture screen (all vision features)
    belongings_screen.dart     — Belongings memory CRUD + voice
    activity_screen.dart       — Recent activity history
    settings_screen.dart       — Speech rate, pitch, volume, data management
    help_screen.dart           — Full voice-command reference

  services/
    text_to_speech_service.dart        — Flutter TTS wrapper (singleton)
    speech_to_text_service.dart        — STT wrapper with state management
    intent_service.dart                — Voice command → AppIntent routing
    camera_service.dart                — Camera lifecycle, capture, cleanup
    camera_guidance_service.dart       — Brightness/blur image quality checks
    object_detection_service.dart      — ML Kit object detector
    scene_analysis_service.dart        — Combines detection + OCR for scene description
    ocr_service.dart                   — ML Kit text recognition + label parsing
    currency_recognition_service.dart  — OCR-based denomination extraction (TFLite-ready)
    bus_recognition_service.dart       — OCR + route number extraction
    medicine_reader_service.dart       — OCR + medicine label field parsing
    belongings_service.dart            — CRUD over JSON-persisted items
    local_storage_service.dart         — SharedPrefs + JSON file I/O

  widgets/
    voice_button.dart     — Animated pulsing mic button
    feature_card.dart     — Accessible tappable feature card
    status_banner.dart    — Live-region status bar
    result_display.dart   — Result panel with Repeat/Retake/Home buttons

  theme/
    app_theme.dart        — High-contrast dark theme

assets/
  models/
    README.md             — Currency model setup instructions
  images/    (placeholder)
  icons/     (placeholder)

test/
  unit/
    intent_service_test.dart       — 20 intent routing tests
    belongings_service_test.dart   — 9 CRUD + persistence tests
    ocr_service_test.dart          — 8 parsing tests
    local_storage_service_test.dart — 2 settings persistence tests
  widget_test.dart                 — App smoke test
```

---

## Dependencies

| Package | Version | Purpose |
|---|---|---|
| camera | ^0.11.0+2 | Camera preview and capture |
| permission_handler | ^11.3.1 | Runtime permissions |
| speech_to_text | ^6.6.0 | Android speech recognition |
| flutter_tts | ^3.8.5 | Text-to-speech |
| google_mlkit_text_recognition | ^0.13.1 | On-device OCR |
| google_mlkit_object_detection | ^0.13.1 | On-device object detection |
| image | ^4.2.0 | Image quality analysis |
| path_provider | ^2.1.4 | App documents directory |
| shared_preferences | ^2.3.3 | Settings persistence |
| uuid | ^4.5.1 | Unique IDs for belongings |
| intl | ^0.19.0 | Date formatting |

---

## AI Models

### OCR — Google ML Kit Text Recognition
- **Delivery**: Bundled via ML Kit (downloads ~5 MB on first use)
- **Script**: Latin
- **Offline**: Yes (after first model download)
- **Input**: Any JPEG/PNG image
- **Output**: Recognized text blocks with positions

### Object Detection — Google ML Kit Object Detector
- **Model**: MobileNet base model (bundled with ML Kit)
- **Delivery**: Auto-downloaded by ML Kit on first use (~10 MB)
- **Offline**: Yes (after first model download)
- **Input**: JPEG/PNG image
- **Output**: Detected object labels + confidence scores
- **Classes**: ~300 general categories

### Currency Recognition — OCR Fallback (TFLite model not yet bundled)
- **Current behavior**: OCR scans for denomination text (₹10, ₹20, ₹50, ₹100, ₹200, ₹500)
- **Limitation**: Less reliable than a trained classifier
- **To upgrade**: See `assets/models/README.md` for full integration instructions
- **Supported denominations when model available**: ₹10, ₹20, ₹50, ₹100, ₹200, ₹500

---

## Android Permissions

| Permission | Reason |
|---|---|
| CAMERA | Required for all image-capture features |
| RECORD_AUDIO | Required for speech recognition |
| INTERNET | ML Kit model download on first use |
| VIBRATE | Optional haptic feedback |

All permissions are requested at runtime with explanations. Denial is handled gracefully.

---

## Voice Commands Reference

### Camera Features
| Command | Feature |
|---|---|
| "Describe surroundings" | Scene description via object detection |
| "Identify object" / "What is this?" | Object identification |
| "Read text" | OCR from signs, documents, labels |
| "Identify currency" | Indian banknote recognition |
| "Read bus number" | Bus display OCR |
| "Read medicine label" | Medicine label OCR |
| "Check obstacles" | Experimental obstacle detection |

### Belongings Memory
| Command | Action |
|---|---|
| "Remember my keys are in the drawer" | Save/update location |
| "Where are my keys?" | Find stored location |
| "Forget my charger" | Delete record |
| "List all items" | Read all stored items |

### Camera Controls
| Command | Action |
|---|---|
| "Capture photo" | Take picture |
| "Retake photo" / "Try again" | Retake |
| "Cancel" | Exit camera |

### General
| Command | Action |
|---|---|
| "Help" | Hear available commands |
| "Repeat" | Hear last result again |
| "Stop speaking" | Stop TTS immediately |
| "Go home" | Return to home screen |

---

## Build the APK

```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

The APK is signed with the debug keystore (suitable for testing, not Play Store).
For Play Store distribution, configure a release signing keystore in `android/app/build.gradle`.

---

## Install on a Physical Android Phone

1. Enable **Settings → Developer Options → USB Debugging** on the phone
2. Connect via USB
3. Run: `flutter run --release`

Or install the APK manually:
1. Copy `app-release.apk` to the phone
2. Enable **Settings → Install unknown apps** for your file manager
3. Open the APK and install

---

## Physical Device Testing Checklist

### Permissions
- [ ] Camera permission prompt appears and explains why
- [ ] Microphone permission prompt appears and explains why
- [ ] App handles denial gracefully (explains limitation, continues without crashing)

### Voice Navigation
- [ ] Welcome speech plays on first launch with onboarding
- [ ] "Describe surroundings" opens camera and processes image
- [ ] "Read text" captures and reads OCR result aloud
- [ ] "Identify currency" captures and reads banknote text
- [ ] "Read bus number" captures and reads bus display
- [ ] "Read medicine label" captures and reads label
- [ ] "Where are my keys?" — after saving, returns correct location
- [ ] "Help" reads the full command list
- [ ] "Repeat" plays last result again
- [ ] "Stop speaking" halts TTS immediately

### Camera
- [ ] Camera preview opens for each feature
- [ ] "Capture photo" voice command takes a photo
- [ ] Tap capture button takes a photo
- [ ] "Retake photo" / "Try again" returns to camera
- [ ] "Cancel" exits camera without crashing
- [ ] App recovers if camera is denied or unavailable

### Image Quality Guidance
- [ ] Dark environment gives "too dark" guidance
- [ ] Blurry image gives "blurry, hold steady" message
- [ ] Good image quality allows capture to proceed

### ML Kit Features (require first-run internet for model download)
- [ ] OCR returns actual text from a printed page
- [ ] Object detection returns actual label for a common object
- [ ] Scene description combines detection + text

### Belongings Memory
- [ ] "Remember my phone is on the table" saves correctly
- [ ] "Where is my phone?" returns "on the table"
- [ ] "Forget my phone" deletes the record
- [ ] Records persist after app restart
- [ ] Settings → Clear All Data removes all records

### Offline Operation
- [ ] After ML Kit models are downloaded, disconnect Wi-Fi
- [ ] OCR still works offline
- [ ] Object detection still works offline
- [ ] TTS works offline
- [ ] Belongings memory works offline

### TalkBack Accessibility
- [ ] Enable TalkBack in Android Accessibility settings
- [ ] All buttons have descriptive labels
- [ ] Voice button announces "Tap to speak" / "Listening"
- [ ] Results announce via live regions

### Edge Cases
- [ ] Blurry image → app requests retake
- [ ] Dark image → guidance spoken, no crash
- [ ] Empty OCR result → "no text found" spoken
- [ ] No objects detected → appropriate message spoken
- [ ] Camera not available → graceful error message

---

## Known Limitations & Status

### Fully Implemented and Verified (automated tests)
- Voice command intent routing (38 tests pass)
- Belongings memory CRUD + JSON persistence
- OCR text recognition integration (ML Kit)
- Object detection integration (ML Kit)
- Scene description (detection + OCR combined)
- Bus display OCR + route number extraction
- Medicine label OCR + field parsing
- Image quality guidance (brightness + blur)
- TTS + STT service wrappers
- Local storage (SharedPreferences + JSON files)
- Settings persistence
- Activity history
- Accessible UI with Semantics labels

### Implemented, Requires Physical Device Testing
- Camera preview and voice-triggered capture
- Runtime permission flows
- ML Kit model download on first use
- TalkBack compatibility

### Partially Implemented — Currency Recognition
- **Current**: OCR scans denomination text on banknotes
- **Limitation**: Needs clear denomination text visible; less reliable than ML classifier
- **To complete**: Integrate a TFLite MobileNetV2 classifier (see `assets/models/README.md`)

### Experimental — Obstacle Awareness
- Uses single-frame object detection, not continuous scanning
- Cannot guarantee safe navigation
- Clearly disclosed in onboarding and help screen
- Does not replace cane or guide dog

### Not Implemented
- Continuous/always-on microphone listening (requires background service, out of scope)
- Full offline speech recognition without Google STT service (requires Vosk/Whisper integration)
- Vision-language model for open-ended image Q&A (too large for on-device use; detection+OCR used instead)
- Indian bus route database (no freely available dataset included)

### Speech Recognition Note
The app uses Android's system speech recognition (Google STT by default).
Offline behavior depends on the device's installed speech service and language pack.
Devices with Google offline speech model installed will work without internet.
On devices without offline STT, an internet connection is needed for voice input.
