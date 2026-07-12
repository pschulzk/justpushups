import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/models/workout_plan.dart';
import 'package:justpushups/services/rep_calculator.dart';

void main() {
  group('calculateReps', () {
    test('returns no workout for non-positive input', () {
      expect(RepCalculator.calculateReps(0, 3).isEmpty, isTrue);
      expect(RepCalculator.calculateReps(20, 0).isEmpty, isTrue);
      expect(RepCalculator.calculateReps(-5, 3).isEmpty, isTrue);
      expect(RepCalculator.calculateReps(20, -1).isEmpty, isTrue);
    });

    test('uses a hand-tuned scheme for one through five sets', () {
      expect(RepCalculator.calculateReps(20, 1).reps, [20]);
      expect(RepCalculator.calculateReps(20, 2).reps, [10, 20]);
      expect(RepCalculator.calculateReps(20, 3).reps, [8, 20, 12]);
      expect(RepCalculator.calculateReps(20, 4).reps, [8, 14, 20, 10]);
      expect(RepCalculator.calculateReps(20, 5).reps, [6, 10, 14, 20, 12]);
    });

    test('falls back to a wave pattern beyond five sets', () {
      expect(RepCalculator.calculateReps(20, 6).reps, [6, 8, 11, 6, 20, 13]);
    });

    test('always returns exactly the requested number of sets', () {
      for (var sets = 1; sets <= 12; sets++) {
        expect(
          RepCalculator.calculateReps(20, sets).reps,
          hasLength(sets),
          reason: 'sets=$sets',
        );
      }
    });

    test('never programs a set of zero push-ups, however small the max', () {
      // A max of 1 over 3 sets used to be [0, 1, 1]: 40% of 1 rounds to 0.
      for (var max = 1; max <= 5; max++) {
        for (var sets = 1; sets <= 12; sets++) {
          expect(
            RepCalculator.calculateReps(max, sets).reps,
            everyElement(greaterThanOrEqualTo(1)),
            reason: 'max=$max sets=$sets',
          );
        }
      }
    });

    test('never programs a set above the max', () {
      for (var max = 1; max <= 30; max++) {
        for (var sets = 1; sets <= 12; sets++) {
          expect(
            RepCalculator.calculateReps(max, sets).reps,
            everyElement(lessThanOrEqualTo(max)),
            reason: 'max=$max sets=$sets',
          );
        }
      }
    });

    group('the max-effort set', () {
      test('is exactly one set, at the max, whatever the scheme', () {
        for (var max = 1; max <= 30; max++) {
          for (var sets = 1; sets <= 12; sets++) {
            final plan = RepCalculator.calculateReps(max, sets);
            expect(
              plan.maxSetIndex,
              inInclusiveRange(0, sets - 1),
              reason: 'max=$max sets=$sets',
            );
            expect(
              plan.reps[plan.maxSetIndex],
              max,
              reason: 'max=$max sets=$sets',
            );
          }
        }
      });

      test('is one set even when other sets share its rep count', () {
        // A max of 1 over 5 sets programs [1, 1, 1, 1, 1]. Marking the max by
        // rep count would badge all five.
        final plan = RepCalculator.calculateReps(1, 5);
        expect(plan.reps, [1, 1, 1, 1, 1]);

        final flagged = [
          for (var i = 0; i < plan.setCount; i++)
            if (plan.isMaxSet(i)) i,
        ];
        expect(flagged, [3], reason: 'the scheme puts the max fourth');
      });

      test('sits where the scheme says, not merely at the largest value', () {
        expect(RepCalculator.calculateReps(20, 3).maxSetIndex, 1);
        expect(RepCalculator.calculateReps(20, 4).maxSetIndex, 2);
        expect(RepCalculator.calculateReps(20, 5).maxSetIndex, 3);
        expect(RepCalculator.calculateReps(20, 6).maxSetIndex, 4);
      });
    });
  });

  group('rest between sets', () {
    test('the longest rest comes immediately before the max-effort set', () {
      for (var sets = 2; sets <= 12; sets++) {
        final plan = RepCalculator.calculateReps(20, sets);
        final setBeforeMax = plan.maxSetIndex - 1;

        expect(
          plan.restSecondsAfterSet(setBeforeMax),
          WorkoutPlan.maxEffortRestSeconds,
          reason: 'sets=$sets, max set at ${plan.maxSetIndex}',
        );
      }
    });

    test('every other rest is shorter than the one before the max set', () {
      for (var sets = 2; sets <= 12; sets++) {
        final plan = RepCalculator.calculateReps(20, sets);

        for (var i = 0; i < plan.setCount - 1; i++) {
          if (i == plan.maxSetIndex - 1) continue;
          expect(
            plan.restSecondsAfterSet(i),
            lessThan(WorkoutPlan.maxEffortRestSeconds),
            reason: 'sets=$sets, rest after set $i',
          );
        }
      }
    });

    test('builds up short and cools down moderate', () {
      // 5 sets: [6, 10, 14, 20, 12], max at index 3.
      final plan = RepCalculator.calculateReps(20, 5);

      expect(plan.restSecondsAfterSet(0), WorkoutPlan.buildUpRestSeconds);
      expect(plan.restSecondsAfterSet(1), WorkoutPlan.buildUpRestSeconds);
      expect(plan.restSecondsAfterSet(2), WorkoutPlan.maxEffortRestSeconds);
      expect(plan.restSecondsAfterSet(3), WorkoutPlan.coolDownRestSeconds);
    });

    test('there is no rest after the final set', () {
      for (var sets = 1; sets <= 12; sets++) {
        final plan = RepCalculator.calculateReps(20, sets);
        expect(plan.restSecondsAfterSet(sets - 1), 0, reason: 'sets=$sets');
      }
    });

    test('a three-set workout no longer rests least before its max set', () {
      // The regression this replaces: SessionScreen only ever asked for the
      // rest after a set it had just finished, so the 120s branch — which
      // keyed off the *last* set — was unreachable, and the max set at index 1
      // was preceded by the 60s build-up rest.
      final plan = RepCalculator.calculateReps(20, 3);
      expect(plan.maxSetIndex, 1);
      expect(plan.restSecondsAfterSet(0), WorkoutPlan.maxEffortRestSeconds);
    });
  });

  group('WorkoutPlan', () {
    test('totals the reps across its sets', () {
      expect(RepCalculator.calculateReps(20, 3).totalReps, 40);
      expect(WorkoutPlan.empty.totalReps, 0);
    });

    test('the empty plan flags no set as the max', () {
      expect(WorkoutPlan.empty.isMaxSet(0), isFalse);
      expect(WorkoutPlan.empty.setCount, 0);
    });
  });
}
