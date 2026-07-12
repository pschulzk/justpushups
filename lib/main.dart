import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'services/database_service.dart';
import 'services/health_service.dart';
import 'theme/app_colors.dart';

void main() {
  // Make status bar transparent
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const MyApp());
}

/// The app's one theme.
///
/// Exposed so that screens can be rendered under it in tests, where the
/// scaffold's black background is what a screen's text has to stay legible
/// against.
final appTheme = ThemeData(
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
    },
  ),
  brightness: Brightness.dark,
  colorScheme: const ColorScheme.dark(
    primary: Colors.blue,
    secondary: Colors.orange,
    surface: Color(0xFF1E1E1E),
    error: Colors.red,
  ),
  extensions: const [
    AppColors(
      success: Colors.green,
      onSuccess: Colors.white,
      danger: Colors.red,
    ),
  ],
  scaffoldBackgroundColor: Colors.black,
  cardTheme: const CardThemeData(color: Color(0xFF212121), elevation: 4),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.blue,
      foregroundColor: Colors.white,
    ),
  ),
  bottomNavigationBarTheme: const BottomNavigationBarThemeData(
    backgroundColor: Color(0xFF1E1E1E),
    selectedItemColor: Colors.blue,
    unselectedItemColor: Colors.grey,
  ),
  useMaterial3: true,
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Just Push-Ups',
      theme: appTheme,
      home: const SplashScreen(nextScreen: InitialScreen()),
      debugShowCheckedModeBanner: false,
    );
  }
}

class InitialScreen extends StatefulWidget {
  const InitialScreen({super.key});

  @override
  State<InitialScreen> createState() => _InitialScreenState();
}

class _InitialScreenState extends State<InitialScreen> {
  final _dbService = DatabaseService();
  final _healthService = HealthService();
  bool _isLoading = true;
  bool _hasTraining = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    // Initialize HealthKit
    await _healthService.initialize();

    // Check for existing training
    await _checkExistingTraining();
  }

  Future<void> _checkExistingTraining() async {
    final training = await _dbService.getTraining();
    setState(() {
      _hasTraining = training != null;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return _hasTraining ? const HomeScreen() : const OnboardingScreen();
  }
}
