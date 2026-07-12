import 'dart:math' as math;

import '../models/workout_plan.dart';

/// Turns a max-rep capability into a workout.
class RepCalculator {
  /// Each scheme is a list of fractions of the user's max, in set order.
  ///
  /// Exactly one entry is `1.0`, and its position is the max-effort set. That
  /// makes the max set a property of the scheme rather than something later
  /// code has to rediscover by looking for the largest number.
  static const _schemes = <int, List<double>>{
    1: [1.0],
    2: [0.5, 1.0],
    3: [0.4, 1.0, 0.6],
    4: [0.4, 0.7, 1.0, 0.5],
    5: [0.3, 0.5, 0.7, 1.0, 0.6],
  };

  /// The workout for a user who can do [maxReps] in one go, over [setsCount]
  /// sets. Returns [WorkoutPlan.empty] for input that describes no workout.
  static WorkoutPlan calculateReps(int maxReps, int setsCount) {
    if (setsCount <= 0 || maxReps <= 0) return WorkoutPlan.empty;

    final fractions = _schemes[setsCount] ?? _wavePattern(setsCount);

    // Rounding a small max would otherwise program a set of zero push-ups:
    // 40% of a max of 1 rounds to 0. A set is at least one rep or it is not a
    // set.
    final reps = [
      for (final fraction in fractions) math.max(1, (maxReps * fraction).round()),
    ];

    return WorkoutPlan(reps, fractions.indexOf(1.0));
  }

  /// Six sets and up: waves of three that each climb higher than the last,
  /// with the max-effort set second from the end.
  static List<double> _wavePattern(int setsCount) {
    // Only reached past the hand-tuned schemes, which is what guarantees the
    // list is long enough for the `length - 2` assignment below.
    assert(setsCount > _schemes.length);
    final fractions = <double>[];
    final waves = (setsCount / 3).ceil();

    for (var wave = 0; wave < waves; wave++) {
      final intensity = math.min(1.0, 0.7 + wave * 0.1);
      for (final step in const [0.4, 0.6, 0.8]) {
        if (fractions.length < setsCount) fractions.add(step * intensity);
      }
    }

    fractions[fractions.length - 2] = 1.0;
    return fractions;
  }
}
