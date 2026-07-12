import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:justpushups/models/training.dart';
import 'package:justpushups/services/database_service.dart';

/// The schema exactly as version 1 shipped it: an autoincrementing training
/// table that let rows accumulate. Copied verbatim rather than imported, so
/// that editing the current schema cannot quietly change what we migrate from.
const _v1Training = '''
  CREATE TABLE training(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    max_reps INTEGER NOT NULL,
    sets_count INTEGER NOT NULL,
    updated_at TEXT NOT NULL
  )
''';

const _v1Sessions = '''
  CREATE TABLE sessions(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    training_id INTEGER NOT NULL,
    date TEXT NOT NULL,
    planned_reps TEXT NOT NULL,
    actual_reps TEXT NOT NULL,
    duration_seconds INTEGER NOT NULL,
    FOREIGN KEY (training_id) REFERENCES training (id)
  )
''';

Future<Database> _openV1(String path) => databaseFactory.openDatabase(
  path,
  options: OpenDatabaseOptions(
    version: 1,
    onCreate: (db, _) async {
      await db.execute(_v1Training);
      await db.execute(_v1Sessions);
    },
  ),
);

/// Reopens the version-1 database at [path] through the current schema, which
/// runs the real [DatabaseService.onUpgrade].
Future<Database> _upgrade(String path) => databaseFactory.openDatabase(
  path,
  options: OpenDatabaseOptions(
    version: DatabaseService.schemaVersion,
    onCreate: DatabaseService.onCreate,
    onUpgrade: DatabaseService.onUpgrade,
  ),
);

Future<Database> _openFresh() => databaseFactory.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    version: DatabaseService.schemaVersion,
    onCreate: DatabaseService.onCreate,
    onUpgrade: DatabaseService.onUpgrade,
  ),
);

Future<int> _insertTraining(
  DatabaseExecutor db, {
  required int maxReps,
  required int setsCount,
  required String updatedAt,
}) => db.insert('training', {
  'max_reps': maxReps,
  'sets_count': setsCount,
  'updated_at': updatedAt,
});

void main() {
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    dbPath = join(await databaseFactory.getDatabasesPath(), 'migration_test.db');
    await databaseFactory.deleteDatabase(dbPath);
  });

  group('upgrading a version 1 database', () {
    test('keeps the configuration the app was showing: the newest row', () async {
      final v1 = await _openV1(dbPath);
      await _insertTraining(
        v1,
        maxReps: 40,
        setsCount: 5,
        updatedAt: '2026-01-01T00:00:00.000',
      );
      // The stray row that version 1 would have silently displaced the first
      // one with, because getTraining() ordered by updated_at DESC.
      await _insertTraining(
        v1,
        maxReps: 3,
        setsCount: 3,
        updatedAt: '2026-07-01T00:00:00.000',
      );
      await v1.close();

      final db = await _upgrade(dbPath);
      addTearDown(db.close);

      final rows = await db.query('training');
      expect(rows, hasLength(1));
      expect(rows.single['id'], 1);
      expect(rows.single['max_reps'], 3);
      expect(rows.single['sets_count'], 3);
    });

    test('reassigns the surviving row to the singleton id', () async {
      final v1 = await _openV1(dbPath);
      // Give the survivor an id far from 1, as an account with churn would.
      for (var i = 0; i < 4; i++) {
        await _insertTraining(
          v1,
          maxReps: 10 + i,
          setsCount: 3,
          updatedAt: '2026-0${i + 1}-01T00:00:00.000',
        );
      }
      await v1.close();

      final db = await _upgrade(dbPath);
      addTearDown(db.close);

      final rows = await db.query('training');
      expect(rows.single['id'], 1);
      expect(rows.single['max_reps'], 13, reason: 'the newest of the four');
    });

    test('leaves an un-onboarded database with no training row', () async {
      final v1 = await _openV1(dbPath);
      await v1.close();

      final db = await _upgrade(dbPath);
      addTearDown(db.close);

      expect(await db.query('training'), isEmpty);
    });

    test('preserves recorded sessions', () async {
      final v1 = await _openV1(dbPath);
      await _insertTraining(
        v1,
        maxReps: 20,
        setsCount: 3,
        updatedAt: '2026-01-01T00:00:00.000',
      );
      await v1.insert('sessions', {
        'training_id': 1,
        'date': '2026-01-02T08:00:00.000',
        'planned_reps': '8,20,12',
        'actual_reps': '8,18,12',
        'duration_seconds': 300,
      });
      await v1.close();

      final db = await _upgrade(dbPath);
      addTearDown(db.close);

      final sessions = await db.query('sessions');
      expect(sessions, hasLength(1));
      expect(sessions.single['actual_reps'], '8,18,12');
    });

    test('leaves the sessions table usable afterwards', () async {
      // The migration drops and renames tables that `sessions` holds a foreign
      // key into. If that corrupted the schema, writing would fail here.
      final v1 = await _openV1(dbPath);
      await v1.close();

      final db = await _upgrade(dbPath);
      addTearDown(db.close);

      await db.insert('sessions', {
        'training_id': 1,
        'date': '2026-07-10T08:00:00.000',
        'planned_reps': '1,3,2',
        'actual_reps': '1,3,2',
        'duration_seconds': 120,
      });
      expect(await db.query('sessions'), hasLength(1));
    });

    test('arrives at the same schema version as a fresh install', () async {
      final v1 = await _openV1(dbPath);
      await v1.close();

      final upgraded = await _upgrade(dbPath);
      addTearDown(upgraded.close);

      expect(await upgraded.getVersion(), DatabaseService.schemaVersion);
    });
  });

  group('the training table admits only one row', () {
    test('a second insert is rejected by the schema', () async {
      final db = await _openFresh();
      addTearDown(db.close);

      await db.insert('training', {
        'id': 1,
        'max_reps': 20,
        'sets_count': 3,
        'updated_at': '2026-01-01T00:00:00.000',
      });

      // Without the CHECK, this would append a second row and become the one
      // getTraining() returned.
      expect(
        () => db.insert('training', {
          'id': 2,
          'max_reps': 3,
          'sets_count': 3,
          'updated_at': '2026-07-01T00:00:00.000',
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('an id-less insert cannot append a second row', () async {
      final db = await _openFresh();
      addTearDown(db.close);

      // Version 1's insertTraining() omitted the id and let AUTOINCREMENT
      // append. An id-less insert into the empty table still lands on rowid 1
      // and satisfies the CHECK, which is harmless — but the next one asks for
      // rowid 2 and must be refused. This is the exact call that gave the
      // user's device a second training row.
      await _insertTraining(
        db,
        maxReps: 20,
        setsCount: 3,
        updatedAt: '2026-01-01T00:00:00.000',
      );

      expect(
        () => _insertTraining(
          db,
          maxReps: 3,
          setsCount: 3,
          updatedAt: '2026-07-01T00:00:00.000',
        ),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('saveTraining', () {
    // Its own database file, not the app's singleton: `flutter test` runs test
    // files concurrently, and sharing the default on-disk database collides
    // with the widget tests that also write to it.
    late DatabaseService service;

    setUp(() async {
      service = DatabaseService.withName('save_training_test.db');
      final db = await service.database;
      await db.delete('training');
    });

    test('overwrites the previous configuration instead of appending', () async {
      await service.saveTraining(
        Training(maxReps: 40, setsCount: 5, updatedAt: DateTime(2026, 1, 1)),
      );
      await service.saveTraining(
        Training(maxReps: 3, setsCount: 3, updatedAt: DateTime(2026, 7, 1)),
      );

      final db = await service.database;
      expect(await db.query('training'), hasLength(1));

      final training = await service.getTraining();
      expect(training!.maxReps, 3);
      expect(training.setsCount, 3);
    });

    test('returns the row as persisted, carrying the singleton id', () async {
      final stored = await service.saveTraining(
        Training(maxReps: 20, setsCount: 3, updatedAt: DateTime(2026, 1, 1)),
      );

      // SessionScreen dereferences training.id with `!`.
      expect(stored.id, isNotNull);
      expect((await service.getTraining())!.id, stored.id);
    });

    test('getTraining returns null before onboarding', () async {
      expect(await service.getTraining(), isNull);
    });
  });
}
