import 'package:flutter_test/flutter_test.dart';

import 'package:justpushups/models/session.dart';

Session _session({
  List<int> planned = const [10, 20, 12],
  List<int> actual = const [10, 20, 12],
  int durationSeconds = 300,
}) => Session(
  trainingId: 1,
  date: DateTime(2026, 7, 10, 8),
  plannedReps: planned,
  actualReps: actual,
  durationSeconds: durationSeconds,
);

void main() {
  group('totals', () {
    test('sum the reps across sets', () {
      final session = _session(planned: [10, 20, 12], actual: [10, 18, 12]);
      expect(session.totalPlannedReps, 42);
      expect(session.totalActualReps, 40);
    });
  });

  group('completionRate', () {
    test('is the share of planned reps actually performed', () {
      expect(_session(planned: [10], actual: [5]).completionRate, 50);
      expect(_session(planned: [10], actual: [10]).completionRate, 100);
    });

    test('can exceed 100 when the user beats the plan', () {
      expect(_session(planned: [10], actual: [15]).completionRate, 150);
    });

    test('is zero rather than NaN when nothing was planned', () {
      expect(_session(planned: [], actual: []).completionRate, 0);
    });
  });

  group('repsPerMinute', () {
    test('divides reps by the elapsed minutes', () {
      final session = _session(actual: [10, 20, 12], durationSeconds: 120);
      expect(session.repsPerMinute, 21);
    });

    test('is null rather than Infinity for a session that took no time', () {
      // History rendered this as "Infinity". A one-set workout tapped through
      // in under a second records zero seconds.
      final session = _session(
        planned: [5],
        actual: [5],
        durationSeconds: 0,
      );
      expect(session.repsPerMinute, isNull);
    });

    test('is null rather than NaN for zero reps in zero seconds', () {
      final session = _session(planned: [5], actual: [0], durationSeconds: 0);
      expect(session.repsPerMinute, isNull);
    });
  });

  group('serialisation', () {
    test('round-trips through a database row', () {
      final original = _session(planned: [8, 20, 12], actual: [8, 17, 12]);
      final restored = Session.fromMap({...original.toMap(), 'id': 7});

      expect(restored.id, 7);
      expect(restored.trainingId, original.trainingId);
      expect(restored.date, original.date);
      expect(restored.plannedReps, original.plannedReps);
      expect(restored.actualReps, original.actualReps);
      expect(restored.durationSeconds, original.durationSeconds);
    });

    test('stores reps as a comma-separated list', () {
      expect(_session(planned: [8, 20, 12]).toMap()['planned_reps'], '8,20,12');
    });

    test('reads back an empty rep list without throwing', () {
      // ''.split(',') yields [''], which int.parse rejects.
      final restored = Session.fromMap({
        'id': 1,
        'training_id': 1,
        'date': '2026-07-10T08:00:00.000',
        'planned_reps': '',
        'actual_reps': '',
        'duration_seconds': 0,
      });

      expect(restored.plannedReps, isEmpty);
      expect(restored.actualReps, isEmpty);
    });
  });
}
