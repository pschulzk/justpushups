import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/main.dart';
import 'package:justpushups/models/session.dart';
import 'package:justpushups/models/training.dart';
import 'package:justpushups/screens/session_screen.dart';
import 'package:justpushups/services/database_service.dart';
import 'package:justpushups/services/health_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts what a finished workout writes.
///
/// The real database cannot be used here: sqflite's futures never resolve
/// inside the fake async zone `testWidgets` runs in.
class _RecordingStore implements SessionStore {
  final recorded = <Session>[];

  @override
  Future<int> insertSession(Session session) async {
    recorded.add(session);
    return recorded.length;
  }
}

/// A gateway that reports HealthKit as authorized and counts what it is asked
/// to write, so a duplicated workout would show up as a duplicated write.
class _RecordingGateway implements HealthGateway {
  int workoutsWritten = 0;

  @override
  bool get isSupported => true;

  @override
  Future<void> configure() async {}

  @override
  Future<void> requestWriteAuthorization() async {}

  @override
  Future<bool> hasWriteAuthorization() async => true;

  @override
  Future<bool> writeWorkout({
    required DateTime start,
    required DateTime end,
    required double kilocalories,
  }) async {
    workoutsWritten++;
    return true;
  }
}

/// WCAG contrast between [foreground] painted over [background].
///
/// A translucent foreground is composited first, which is what makes
/// `Colors.black87` on black score 1.0 — the lowest possible — rather than
/// looking like a different colour.
double _contrastRatio(Color foreground, Color background) {
  final fg = Color.alphaBlend(foreground, background).computeLuminance();
  final bg = background.computeLuminance();
  final lighter = math.max(fg, bg);
  final darker = math.min(fg, bg);
  return (lighter + 0.05) / (darker + 0.05);
}

Training _training({required int maxReps, required int setsCount}) => Training(
  id: 1,
  maxReps: maxReps,
  setsCount: setsCount,
  updatedAt: DateTime(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingStore store;

  setUp(() {
    store = _RecordingStore();
    SharedPreferences.setMockInitialValues({});
  });

  /// The counting screen is laid out for a phone. It overflows the 800x600
  /// default test surface, which would mask real failures behind layout errors.
  void useIPhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Mounts [SessionScreen] under the real app theme, which is what paints the
  /// scaffold black and therefore what its text has to stay legible against.
  ///
  /// Settling is safe and necessary here: the route is still offstage inside
  /// the navigator's overlay after one frame, so taps would not land. No rest
  /// timer exists until a set has been completed.
  Future<void> pumpSession(
    WidgetTester tester,
    Training training, {
    HealthService? health,
  }) async {
    useIPhoneSurface(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: SessionScreen(
          training: training,
          sessionStore: store,
          healthService: health,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> countRep(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
  }

  /// Presses "Complete Workout" twice against the same frame.
  ///
  /// This is what a real double tap does: the second press is dispatched before
  /// the rebuild that disables the button, so it runs the callback the frame
  /// captured. [WidgetTester.tap] cannot reproduce it — it rebuilds between
  /// calls, so the second tap finds a button already disabled and the race
  /// never happens.
  Future<void> tapTwiceOnOneFrame(WidgetTester tester) async {
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Complete Workout'),
    );
    expect(button.onPressed, isNotNull, reason: 'the frame shows it enabled');

    button.onPressed!();
    button.onPressed!();
    await tester.pump();
  }

  group('completing the final set', () {
    testWidgets('records the session once', (tester) async {
      await pumpSession(tester, _training(maxReps: 5, setsCount: 1));
      await countRep(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Complete Workout'));
      await tester.pumpAndSettle();

      expect(store.recorded, hasLength(1));
      expect(store.recorded.single.actualReps, [1]);
      expect(find.text('Workout Complete!'), findsOneWidget);
    });

    testWidgets('a double tap cannot record the session twice', (tester) async {
      await pumpSession(tester, _training(maxReps: 5, setsCount: 1));
      await countRep(tester);

      await tapTwiceOnOneFrame(tester);
      await tester.pumpAndSettle();

      expect(store.recorded, hasLength(1));
    });

    testWidgets('a double tap cannot write the workout to Health twice', (
      tester,
    ) async {
      final gateway = _RecordingGateway();
      final health = HealthService.withGateway(gateway);
      // Enabling sync touches SharedPreferences, whose futures — like
      // sqflite's — do not resolve inside the fake async zone.
      await tester.runAsync(() => health.setSyncEnabled(true));

      await pumpSession(
        tester,
        _training(maxReps: 5, setsCount: 1),
        health: health,
      );
      await countRep(tester);

      await tapTwiceOnOneFrame(tester);
      await tester.pumpAndSettle();

      expect(gateway.workoutsWritten, 1);
    });

    testWidgets('the button is disabled once the workout is finishing', (
      tester,
    ) async {
      await pumpSession(tester, _training(maxReps: 5, setsCount: 1));
      await countRep(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Complete Workout'));
      await tester.pump();

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Complete Workout'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('the button stays disabled until a rep is counted', (
      tester,
    ) async {
      await pumpSession(tester, _training(maxReps: 5, setsCount: 1));

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Complete Workout'),
      );
      expect(button.onPressed, isNull);
      expect(store.recorded, isEmpty);
    });
  });

  group('the rest screen', () {
    /// Completes set 1 of a 3-set workout, landing on the rest screen. The rest
    /// timer is left running; disposing the tree cancels it.
    Future<void> enterRest(WidgetTester tester) async {
      await pumpSession(tester, _training(maxReps: 20, setsCount: 3));
      await countRep(tester);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Complete Set'));
      await tester.pump();
      addTearDown(() => tester.pumpWidget(const SizedBox()));
    }

    testWidgets('its text is legible against the scaffold', (tester) async {
      await enterRest(tester);

      // Both of these were Colors.black87 on a scaffold the theme paints black.
      // Asserting the colour merely *differs* from the background would not
      // have caught that: black87 is not equal to black, only invisible on it.
      for (final label in ['Next: Set 2 of 3', 'Target: 20 push-ups']) {
        final text = tester.widget<Text>(find.text(label));
        expect(text.style?.color, isNotNull, reason: label);

        expect(
          _contrastRatio(text.style!.color!, appTheme.scaffoldBackgroundColor),
          greaterThanOrEqualTo(4.5),
          reason: '$label must meet WCAG AA against the scaffold',
        );
      }
    });

    testWidgets('rests longest before the max-effort set', (tester) async {
      await enterRest(tester);

      // A 3-set plan is [8, 20, 12], so the max set is next and this is the
      // long rest. It used to be 60s, because rests were chosen by position and
      // the 120s branch was unreachable.
      expect(find.text('120s'), findsOneWidget);
    });

    testWidgets('counts down, then advances to the max-effort set', (
      tester,
    ) async {
      await enterRest(tester);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('119s'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Skip Rest'));
      await tester.pump();

      expect(find.text('Set 2 of 3'), findsOneWidget);
      expect(find.text('MAX EFFORT SET'), findsOneWidget);
    });
  });
}
