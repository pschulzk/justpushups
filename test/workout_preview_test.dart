import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/models/workout_plan.dart';
import 'package:justpushups/services/rep_calculator.dart';
import 'package:justpushups/widgets/workout_preview.dart';

Widget _host(WorkoutPlan plan, {String? title, ThemeData? theme}) => MaterialApp(
  theme: theme,
  home: Scaffold(body: WorkoutPreview(plan: plan, title: title)),
);

/// The circle painted for a numbered set row.
Container _circleFor(WidgetTester tester, String setNumber) {
  final numberText = find.text(setNumber);
  return tester.widget<Container>(
    find
        .ancestor(of: numberText, matching: find.byType(Container))
        .first,
  );
}

Color _circleColor(Container container) =>
    (container.decoration as BoxDecoration).color!;

void main() {
  group('rows', () {
    testWidgets('draws one numbered row per set, with its rep count', (
      tester,
    ) async {
      final plan = RepCalculator.calculateReps(20, 3); // [8, 20, 12]
      await tester.pumpWidget(_host(plan));

      expect(find.text('8 push-ups'), findsOneWidget);
      expect(find.text('20 push-ups'), findsOneWidget);
      expect(find.text('12 push-ups'), findsOneWidget);
      for (final n in ['1', '2', '3']) {
        expect(find.text(n), findsOneWidget);
      }
    });

    testWidgets('shows the plan total', (tester) async {
      await tester.pumpWidget(_host(RepCalculator.calculateReps(20, 3)));
      expect(find.text('40 push-ups'), findsOneWidget); // 8 + 20 + 12
    });

    testWidgets('renders the title when given, and omits it otherwise', (
      tester,
    ) async {
      final plan = RepCalculator.calculateReps(20, 3);

      await tester.pumpWidget(_host(plan, title: "Today's Workout"));
      expect(find.text("Today's Workout"), findsOneWidget);

      await tester.pumpWidget(_host(plan));
      expect(find.text("Today's Workout"), findsNothing);
    });
  });

  group('the MAX badge', () {
    testWidgets('marks exactly one set, at the plan max', (tester) async {
      await tester.pumpWidget(_host(RepCalculator.calculateReps(20, 5)));
      expect(find.text('MAX'), findsOneWidget);
    });

    testWidgets('marks one set even when sets tie on rep count', (tester) async {
      // A max of 1 over 5 sets is [1, 1, 1, 1, 1]: badging by value would mark
      // all five. The badge follows WorkoutPlan.maxSetIndex instead.
      await tester.pumpWidget(_host(RepCalculator.calculateReps(1, 5)));
      expect(find.text('MAX'), findsOneWidget);
    });

    testWidgets('marks the lone set of a single-set plan', (tester) async {
      // With one set there is nothing to disambiguate, but that set is still
      // the max-effort set, so it carries the badge like any other.
      await tester.pumpWidget(_host(RepCalculator.calculateReps(20, 1)));
      expect(find.text('MAX'), findsOneWidget);
    });
  });

  group('theming', () {
    testWidgets('takes the max-set accent from the theme secondary', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          RepCalculator.calculateReps(20, 3), // max is set 2
          theme: ThemeData(
            colorScheme: const ColorScheme.dark(
              primary: Colors.green,
              secondary: Colors.pink,
            ),
          ),
        ),
      );

      // Set 2 is the max: its circle is the secondary color.
      expect(_circleColor(_circleFor(tester, '2')), Colors.pink);
      // Set 1 is a normal set: its circle is the primary color.
      expect(_circleColor(_circleFor(tester, '1')), Colors.green);
    });
  });
}
