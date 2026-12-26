// Widget smoke tests — verify core widgets build without throwing.
// Full UI interaction tests require a physical device with camera + mic.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_verse/app.dart';
import 'package:vision_verse/theme/app_theme.dart';
import 'package:vision_verse/widgets/voice_button.dart';
import 'package:vision_verse/widgets/feature_card.dart';
import 'package:vision_verse/widgets/status_banner.dart';
import 'package:vision_verse/widgets/result_display.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'onboardingCompleted': true});
  });

  // ── App smoke test ───────────────────────────────────────────────────────

  testWidgets('App widget builds without throwing', (tester) async {
    await tester.pumpWidget(const VisionVerseApp());
    // Allow async routing to settle
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  // ── VoiceButton ──────────────────────────────────────────────────────────

  testWidgets('VoiceButton renders in idle state', (tester) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: VoiceButton(
              isListening: false,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(VoiceButton), findsOneWidget);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);

    await tester.tap(find.byType(VoiceButton));
    expect(tapped, isTrue);
  });

  testWidgets('VoiceButton shows listening icon when active', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: VoiceButton(
              isListening: true,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.mic), findsOneWidget);
  });

  testWidgets('VoiceButton has accessibility semantics', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: VoiceButton(isListening: false, onPressed: () {}),
          ),
        ),
      ),
    );
    final semantics = tester.getSemantics(find.byType(VoiceButton));
    expect(semantics.label, isNotEmpty);
  });

  // ── FeatureCard ──────────────────────────────────────────────────────────

  testWidgets('FeatureCard renders title and subtitle', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: FeatureCard(
            title: 'Read Text',
            subtitle: 'OCR for signs and documents',
            icon: Icons.text_fields,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('Read Text'), findsOneWidget);
    expect(find.text('OCR for signs and documents'), findsOneWidget);
  });

  testWidgets('FeatureCard fires onTap', (tester) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: FeatureCard(
            title: 'Test',
            subtitle: 'Sub',
            icon: Icons.camera,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(FeatureCard));
    expect(tapped, isTrue);
  });

  // ── StatusBanner ─────────────────────────────────────────────────────────

  testWidgets('StatusBanner renders message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: StatusBanner(message: 'Camera ready.'),
        ),
      ),
    );
    expect(find.text('Camera ready.'), findsOneWidget);
  });

  testWidgets('StatusBanner shows error styling', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: StatusBanner(message: 'Something went wrong.', isError: true),
        ),
      ),
    );
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('StatusBanner shows success styling', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: StatusBanner(message: 'Done!', isSuccess: true),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });

  // ── ResultDisplay ────────────────────────────────────────────────────────

  testWidgets('ResultDisplay shows result text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: ResultDisplay(
            result: 'I detected a chair and a table.',
            label: 'Detection Result',
          ),
        ),
      ),
    );
    expect(find.text('I detected a chair and a table.'), findsOneWidget);
    expect(find.text('Detection Result'), findsOneWidget);
  });

  testWidgets('ResultDisplay Repeat button calls onRepeat', (tester) async {
    bool repeated = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: ResultDisplay(
            result: 'Some result.',
            onRepeat: () => repeated = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Repeat'));
    expect(repeated, isTrue);
  });

  testWidgets('ResultDisplay Retake button calls onRetake', (tester) async {
    bool retook = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: ResultDisplay(
            result: 'Some result.',
            onRetake: () => retook = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Retake'));
    expect(retook, isTrue);
  });
}
