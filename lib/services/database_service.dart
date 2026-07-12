import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/session.dart';
import '../models/training.dart';

/// The one database call a workout in progress needs.
///
/// Extracted behind an interface for the same reason as `HealthGateway`: a
/// widget test cannot reach the real database, because sqflite's futures never
/// resolve inside the fake async zone that `testWidgets` runs in. Without this
/// seam, the rule that a workout is recorded exactly once could not be tested.
abstract interface class SessionStore {
  Future<int> insertSession(Session session);
}

/// Stores the user's training configuration and the sessions performed under it.
class DatabaseService implements SessionStore {
  /// Bump this on every schema change and add a matching step to [onUpgrade].
  ///
  /// Version 1 shipped without an `onUpgrade`, so a database created by it can
  /// only be migrated forward from here.
  @visibleForTesting
  static const schemaVersion = 2;

  /// The id of the one and only row in `training`.
  ///
  /// Version 1 let training rows accumulate — [saveTraining]'s predecessor
  /// always inserted — and read back whichever was touched last, so a stray
  /// insert could silently displace the user's real configuration. The
  /// `CHECK` in [_createTrainingTable] makes the single row a property of the
  /// schema instead of a convention every caller has to remember.
  static const _trainingRowId = 1;

  /// The `CHECK` is what enforces the single row; see [_trainingRowId].
  ///
  /// Parameterised by name so that [_collapseTrainingToSingleRow] can build the
  /// replacement table from the same definition as [onCreate].
  static String _createTrainingTable(String name) =>
      '''
    CREATE TABLE $name(
      id INTEGER PRIMARY KEY CHECK (id = $_trainingRowId),
      max_reps INTEGER NOT NULL,
      sets_count INTEGER NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''';

  static const _createSessionsTable = '''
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

  /// The database filename. Predates the rename to `justpushups`; changing it
  /// would orphan the history of everyone who already installed the app.
  static const _defaultName = 'nbjp.db';

  static final DatabaseService _instance = DatabaseService._(_defaultName);
  factory DatabaseService() => _instance;

  DatabaseService._(this._databaseName);

  /// A standalone instance backed by its own database file.
  ///
  /// Each parallel test file needs a distinct name: `flutter test` runs files
  /// concurrently, and two of them sharing the default on-disk database stomp
  /// on each other's rows. Not the singleton, so it also never leaks state into
  /// the app's real database.
  @visibleForTesting
  DatabaseService.withName(this._databaseName);

  final String _databaseName;

  Database? _database;
  Future<Database>? _opening;

  /// The open database, opening it on first use.
  ///
  /// Once open, the resolved [Database] is returned directly, so the future
  /// this getter hands back is always created in the caller's zone. Handing
  /// back a cached future instead would deadlock a `testWidgets` body: a future
  /// completed in the real-async `setUp` zone never resolves when awaited under
  /// the fake clock. [_opening] still dedupes callers that race the first open.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _opening ??= _openDatabase();
    return _database = await _opening!;
  }

  Future<Database> _openDatabase() async {
    final path = join(await getDatabasesPath(), _databaseName);
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  @visibleForTesting
  static Future<void> onCreate(Database db, int version) async {
    await db.execute(_createTrainingTable('training'));
    await db.execute(_createSessionsTable);
  }

  @visibleForTesting
  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _collapseTrainingToSingleRow(db);
    }
  }

  /// Rebuilds `training` so that it holds at most one row, keeping the
  /// configuration the app was already showing: the most recently updated.
  ///
  /// SQLite cannot add a `CHECK` to an existing table, so the table has to be
  /// rebuilt rather than altered. Discarding the losing rows orphans no
  /// history, because nothing reads `sessions.training_id`.
  static Future<void> _collapseTrainingToSingleRow(Database db) async {
    await db.transaction((txn) async {
      await txn.execute(_createTrainingTable('training_rebuilt'));
      await txn.execute('''
        INSERT INTO training_rebuilt (id, max_reps, sets_count, updated_at)
        SELECT $_trainingRowId, max_reps, sets_count, updated_at
        FROM training
        ORDER BY updated_at DESC
        LIMIT 1
      ''');
      await txn.execute('DROP TABLE training');
      await txn.execute('ALTER TABLE training_rebuilt RENAME TO training');
    });
  }

  /// Stores [training] as *the* configuration, replacing any previous one.
  ///
  /// Returns the row as persisted, which always carries [_trainingRowId].
  Future<Training> saveTraining(Training training) async {
    final db = await database;
    final stored = training.copyWith(id: _trainingRowId);
    await db.insert(
      'training',
      stored.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return stored;
  }

  /// The stored configuration, or null before the user has been onboarded.
  Future<Training?> getTraining() async {
    final db = await database;
    final rows = await db.query(
      'training',
      where: 'id = ?',
      whereArgs: [_trainingRowId],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return Training.fromMap(rows.first);
  }

  @override
  Future<int> insertSession(Session session) async {
    final db = await database;
    return db.insert('sessions', session.toMap());
  }

  Future<List<Session>> getSessions({int? limit}) async {
    try {
      final db = await database;
      final rows = await db.query('sessions', orderBy: 'date DESC', limit: limit);
      return rows.map(Session.fromMap).toList();
    } catch (e) {
      debugPrint('Error getting sessions from database: $e');
      return [];
    }
  }

  Future<void> deleteAllSessions() async {
    final db = await database;
    await db.delete('sessions');
  }

  Future<Map<String, dynamic>> getStatistics() async {
    final sessions = await getSessions();

    if (sessions.isEmpty) {
      return {'totalSessions': 0, 'totalPushups': 0, 'avgCompletionRate': 0.0};
    }

    final totalPushups = sessions.fold(0, (sum, s) => sum + s.totalActualReps);
    final totalRate = sessions.fold(0.0, (sum, s) => sum + s.completionRate);

    return {
      'totalSessions': sessions.length,
      'totalPushups': totalPushups,
      'avgCompletionRate': totalRate / sessions.length,
    };
  }
}
