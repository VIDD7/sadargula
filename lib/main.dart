import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'providers/app_state.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/auth/setup_profile_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/main_shell.dart';
import 'screens/profile/verify_email_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..initializeAuth(),
      child: const SadarGulaApp(),
    ),
  );
}

class SadarGulaApp extends StatelessWidget {
  const SadarGulaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sadar Gula',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  static const String _onboardingKey = 'onboarding_seen';

  bool _onboardingLoaded = false;
  bool _onboardingDone = false;

  @override
  void initState() {
    super.initState();
    _loadOnboardingFlag();
  }

  Future<void> _loadOnboardingFlag() async {
    bool seen = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      seen = prefs.getBool(_onboardingKey) ?? false;
    } catch (_) {
      seen = false;
    }
    if (!mounted) return;
    setState(() {
      _onboardingDone = seen;
      _onboardingLoaded = true;
    });
  }

  Future<void> _completeOnboarding() async {
    setState(() => _onboardingDone = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingKey, true);
    } catch (_) {
      // Abaikan jika penyimpanan lokal gagal; tetap lanjut ke layar login.
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (!state.isAuthInitialized || !_onboardingLoaded) {
      return const SplashScreen();
    }
    if (state.needsEmailVerification) {
      return const VerifyEmailScreen(isGate: true);
    }
    if (state.needsProfileSetup) {
      return const SetupProfileScreen();
    }
    if (state.isLoggedIn) {
      return const MainShell();
    }
    if (!_onboardingDone) {
      return OnboardingScreen(onFinished: _completeOnboarding);
    }
    return const LoginScreen();
  }
}
