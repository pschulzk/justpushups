import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:justpushups/screens/onboarding_screen.dart';
import 'package:justpushups/services/rep_calculator.dart';
import 'package:justpushups/widgets/max_reps_field.dart';
import 'package:justpushups/widgets/sets_stepper.dart';

void main() {
  group('OnboardingScreen defaults', () {
    testWidgets('both fields arrive pre-filled with 3', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

      final maxReps = tester.widget<MaxRepsField>(find.byType(MaxRepsField));
      expect(maxReps.controller.text, '3');

      final sets = tester.widget<SetsStepper>(find.byType(SetsStepper));
      expect(sets.value, 3);
    });

    testWidgets('the workout preview is seeded to match those defaults', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

      // Previously the preview stayed hidden until the user typed, because
      // the max-reps field started empty.
      expect(find.text('Your calculated workout:'), findsOneWidget);

      final expected = RepCalculator.calculateReps(3, 3);
      expect(expected, isNotEmpty);
      for (final reps in expected) {
        expect(find.text('$reps push-ups'), findsWidgets);
      }
      final total = expected.reduce((a, b) => a + b);
      expect(find.text('Total: $total push-ups'), findsOneWidget);
    });
  });

  testWidgets('the call to action does not promise a workout it cannot start', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

    // The button saves the training and lands on HomeScreen; only Home's own
    // button opens a session. Sharing its label would send users to the wrong
    // screen.
    expect(find.widgetWithText(ElevatedButton, 'Get Started'), findsOneWidget);
    expect(find.text('Start Workout'), findsNothing);
  });
}
