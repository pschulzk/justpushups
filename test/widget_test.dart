import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:justpushups/main.dart';
import 'package:justpushups/models/training.dart';
import 'package:justpushups/screens/home_screen.dart';
import 'package:justpushups/screens/onboarding_screen.dart';
import 'package:justpushups/screens/splash_screen.dart';
import 'package:justpushups/services/database_service.dart';

/// Pumps frames until [finder] matches, instead of [WidgetTester.pumpAndSettle].
///
/// `InitialScreen` shows a `CircularProgressIndicator` while it awaits the
/// database, and that animation never settles.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

void main() {
  // sqflite's platform channel does not exist in unit tests, so back
  // DatabaseService with the FFI implementation against a real sqlite file.
  // It must be the no-isolate factory: testWidgets fakes the event loop, and
  // futures completed from a background isolate never resolve inside it.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  // DatabaseService is a singleton caching an open Database, so its rows leak
  // between test cases. Truncate rather than reopen.
  setUp(() async {
    final db = await DatabaseService().database;
    await db.delete('sessions');
    await db.delete('training');
  });

  testWidgets('splash screen shows branding, then advances', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen(nextScreen: Placeholder())),
    );

    expect(find.text('JUST PUSH-UPS'), findsOneWidget);
    expect(find.byType(Placeholder), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(Placeholder), findsOneWidget);
  });

  testWidgets('MyApp routes a first-time user to onboarding', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('JUST PUSH-UPS'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await pumpUntilFound(tester, find.byType(OnboardingScreen));

    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('MyApp routes a returning user to the home screen', (
    tester,
  ) async {
    await DatabaseService().insertTraining(
      Training(maxReps: 20, setsCount: 3, updatedAt: DateTime(2026, 1, 1)),
    );

    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 2));
    await pumpUntilFound(tester, find.byType(HomeScreen));

    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('history has a header whose back arrow returns to home', (
    tester,
  ) async {
    await DatabaseService().insertTraining(
      Training(maxReps: 20, setsCount: 3, updatedAt: DateTime(2026, 1, 1)),
    );

    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 2));
    await pumpUntilFound(tester, find.byType(HomeScreen));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_back), findsNothing);

    // Before navigating, 'History' matches only the nav bar label.
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    // 'History' now appears twice: the nav bar label and the new header.
    expect(find.text('History'), findsNWidgets(2));
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.text('Current Training'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Current Training'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
  });
}
