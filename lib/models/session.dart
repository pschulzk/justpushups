class Session {
  final int? id;
  final int trainingId;
  final DateTime date;
  final List<int> plannedReps;
  final List<int> actualReps;
  final int durationSeconds;

  Session({
    this.id,
    required this.trainingId,
    required this.date,
    required this.plannedReps,
    required this.actualReps,
    required this.durationSeconds,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'training_id': trainingId,
      'date': date.toIso8601String(),
      'planned_reps': plannedReps.join(','),
      'actual_reps': actualReps.join(','),
      'duration_seconds': durationSeconds,
    };
  }

  factory Session.fromMap(Map<String, dynamic> map) {
    return Session(
      id: map['id'] as int?,
      trainingId: map['training_id'] as int,
      date: DateTime.parse(map['date'] as String),
      plannedReps: _parseReps(map['planned_reps'] as String),
      actualReps: _parseReps(map['actual_reps'] as String),
      durationSeconds: map['duration_seconds'] as int,
    );
  }

  // ''.split(',') yields [''], which int.parse would throw on.
  static List<int> _parseReps(String value) =>
      value.isEmpty ? <int>[] : value.split(',').map(int.parse).toList();

  int get totalPlannedReps => plannedReps.fold(0, (sum, reps) => sum + reps);
  int get totalActualReps => actualReps.fold(0, (sum, reps) => sum + reps);
  double get completionRate =>
      totalPlannedReps > 0 ? (totalActualReps / totalPlannedReps) * 100 : 0;

  double get durationMinutes => durationSeconds / 60;

  /// Push-ups per minute, or null when the session was too short to time.
  ///
  /// A session finished inside a second records zero seconds, and dividing by
  /// it yields `Infinity` — or `NaN` for a session of no reps at all. Callers
  /// have nothing to show in that case, so they get nothing.
  double? get repsPerMinute =>
      durationSeconds > 0 ? totalActualReps / durationMinutes : null;
}
