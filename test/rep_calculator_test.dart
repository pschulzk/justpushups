import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/services/rep_calculator.dart';

void main() {
  group('calculateReps', () {
    test('returns nothing for non-positive input', () {
      expect(RepCalculator.calculateReps(0, 3), isEmpty);
      expect(RepCalculator.calculateReps(20, 0), isEmpty);
      expect(RepCalculator.calculateReps(-5, 3), isEmpty);
      expect(RepCalculator.calculateReps(20, -1), isEmpty);
    });

    test('uses a hand-tuned scheme for one through five sets', () {
      expect(RepCalculator.calculateReps(20, 1), [20]);
      expect(RepCalculator.calculateReps(20, 2), [10, 20]);
      expect(RepCalculator.calculateReps(20, 3), [8, 20, 12]);
      expect(RepCalculator.calculateReps(20, 4), [8, 14, 20, 10]);
      expect(RepCalculator.calculateReps(20, 5), [6, 10, 14, 20, 12]);
    });

    test('falls back to a wave pattern beyond five sets', () {
      expect(RepCalculator.calculateReps(20, 6), [6, 8, 11, 6, 20, 13]);
    });

    test('always returns exactly the requested number of sets', () {
      for (var sets = 1; sets <= 12; sets++) {
        expect(
          RepCalculator.calculateReps(20, sets),
          hasLength(sets),
          reason: 'sets=$sets',
        );
      }
    });

    test('always programs one set at the max', () {
      for (var sets = 1; sets <= 12; sets++) {
        expect(
          RepCalculator.calculateReps(20, sets),
          contains(20),
          reason: 'sets=$sets',
        );
      }
    });

    test('never programs a negative set', () {
      for (var sets = 1; sets <= 12; sets++) {
        expect(
          RepCalculator.calculateReps(1, sets),
          everyElement(greaterThanOrEqualTo(0)),
          reason: 'sets=$sets',
        );
      }
    });
  });

  group('getRestSeconds', () {
    test('rests longest before the max-effort set', () {
      expect(RepCalculator.getRestSeconds(3, 4), 120);
    });

    test('rests least during the early sets', () {
      expect(RepCalculator.getRestSeconds(0, 4), 60);
      expect(RepCalculator.getRestSeconds(1, 4), 60);
    });

    test('rests moderately through the middle sets', () {
      expect(RepCalculator.getRestSeconds(2, 4), 90);
    });
  });
}
