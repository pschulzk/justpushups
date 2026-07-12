import 'package:flutter/foundation.dart';

/// The sets that make up one workout, and the rests between them.
///
/// The max-effort set is identified by its **position**, not by its rep count.
/// A low max collapses several sets onto the same number — a max of 1 over
/// three sets programs one rep each — and only one of those is the set the
/// user is meant to empty the tank on.
@immutable
class WorkoutPlan {
  /// Reps to perform in each set, in order. Every entry is at least 1.
  final List<int> reps;

  /// Index into [reps] of the max-effort set, or -1 when [isEmpty].
  final int maxSetIndex;

  /// Rest before the max-effort set, in seconds.
  static const maxEffortRestSeconds = 120;

  /// Rest before any set that follows the max-effort set.
  static const coolDownRestSeconds = 90;

  /// Rest before any set that precedes the max-effort set.
  static const buildUpRestSeconds = 60;

  const WorkoutPlan._(this.reps, this.maxSetIndex);

  /// No workout — the user has not entered a usable max or set count yet.
  static const empty = WorkoutPlan._(<int>[], -1);

  factory WorkoutPlan(List<int> reps, int maxSetIndex) {
    assert(reps.every((r) => r >= 1), 'a set of zero reps is not a set');
    assert(maxSetIndex >= 0 && maxSetIndex < reps.length);
    return WorkoutPlan._(List.unmodifiable(reps), maxSetIndex);
  }

  bool get isEmpty => reps.isEmpty;
  bool get isNotEmpty => reps.isNotEmpty;
  int get setCount => reps.length;
  int get totalReps => reps.fold(0, (sum, r) => sum + r);

  /// Whether the set at [index] is the one to go all out on.
  bool isMaxSet(int index) => index == maxSetIndex;

  /// How long to rest after finishing the set at [setIndex].
  ///
  /// Keyed to the set that is *coming*, not to how far through the workout the
  /// user is: the longest rest belongs immediately before the max-effort set,
  /// wherever the scheme happens to place it. Returns 0 after the final set,
  /// where there is nothing left to rest for.
  int restSecondsAfterSet(int setIndex) {
    final nextSet = setIndex + 1;
    if (nextSet >= reps.length) return 0;
    if (nextSet == maxSetIndex) return maxEffortRestSeconds;
    if (nextSet > maxSetIndex) return coolDownRestSeconds;
    return buildUpRestSeconds;
  }
}
