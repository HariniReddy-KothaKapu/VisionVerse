import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/local_storage_service.dart';

class VisionVerseApp extends StatelessWidget {
  const VisionVerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vision Verse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const _Launcher(),
      builder: (ctx, child) {
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(
            textScaler: MediaQuery.of(ctx).textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: 1.4,
            ),
          ),
          child: child!,
        );
      },
    );
  }
}

/// Resolves the initial screen based on whether onboarding has been completed.
class _Launcher extends StatefulWidget {
  const _Launcher();

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    final settings = await LocalStorageService().loadSettings();
    if (!mounted) return;
    Widget dest;
    if (settings.onboardingCompleted) {
      dest = const HomeScreen();
    } else {
      dest = const OnboardingScreen();
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => dest),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Shown briefly while settings load
    return const Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.visibility, size: 80, color: AppTheme.accent),
            SizedBox(height: 20),
            Text(
              'Vision Verse',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
