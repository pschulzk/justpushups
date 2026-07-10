import 'package:flutter_test/flutter_test.dart';
import 'package:justpushups/models/session.dart';
import 'package:justpushups/services/health_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A [HealthGateway] that records what was asked of it and answers however the
/// test needs, standing in for HealthKit.
class FakeHealthGateway implements HealthGateway {
  FakeHealthGateway({this.isSupported = true, this.grantsAuthorization = false});

  @override
  bool isSupported;

  /// What the permission sheet will do when presented.
  bool grantsAuthorization;

  bool _authorized = false;

  int requestCount = 0;
  int writeCount = 0;
  double? lastKilocalories;
  DateTime? lastStart;
  DateTime? lastEnd;
  bool configured = false;

  @override
  Future<void> configure() async => configured = true;

  @override
  Future<void> requestWriteAuthorization() async {
    requestCount++;
    _authorized = grantsAuthorization;
  }

  @override
  Future<bool> hasWriteAuthorization() async => _authorized;

  @override
  Future<bool> writeWorkout({
    required DateTime start,
    required DateTime end,
    required double kilocalories,
  }) async {
    writeCount++;
    lastStart = start;
    lastEnd = end;
    lastKilocalories = kilocalories;
    return true;
  }
}

Session sessionOf({int reps = 10, int durationSeconds = 60}) => Session(
  trainingId: 1,
  date: DateTime(2026, 1, 1, 12, 0),
  plannedReps: [reps],
  actualReps: [reps],
  durationSeconds: durationSeconds,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('writing is gated on consent', () {
    test('a fresh install writes nothing', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);

      await service.initialize();
      final wrote = await service.writeWorkoutSession(sessionOf());

      expect(service.isSyncEnabled, isFalse);
      expect(wrote, isFalse);
      expect(gateway.writeCount, 0);
    });

    test('no workout is written while sync is off', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);
      await service.setSyncEnabled(true);

      await service.setSyncEnabled(false);
      final wrote = await service.writeWorkoutSession(sessionOf());

      expect(wrote, isFalse);
      expect(gateway.writeCount, 0);
    });

    test('a workout is written once sync is on', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);

      await service.setSyncEnabled(true);
      final wrote = await service.writeWorkoutSession(sessionOf(reps: 10));

      expect(service.isSyncEnabled, isTrue);
      expect(wrote, isTrue);
      expect(gateway.writeCount, 1);
      expect(gateway.lastKilocalories, closeTo(4.0, 0.001));
    });

    test('authorization alone does not enable writing', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);

      // HealthKit is authorized, but the user never asked for sync.
      await gateway.requestWriteAuthorization();
      await service.initialize();

      expect(await gateway.hasWriteAuthorization(), isTrue);
      expect(service.isSyncEnabled, isFalse);
      expect(await service.writeWorkoutSession(sessionOf()), isFalse);
      expect(gateway.writeCount, 0);
    });
  });

  group('permission is requested in context', () {
    test('launching the app never presents the permission sheet', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);

      await HealthService.withGateway(gateway).initialize();

      expect(gateway.requestCount, 0);
      expect(gateway.configured, isTrue);
    });

    test('launching with sync previously on never presents it either', () async {
      SharedPreferences.setMockInitialValues({'health_sync_enabled': true});
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      await gateway.requestWriteAuthorization();
      gateway.requestCount = 0;

      final service = HealthService.withGateway(gateway);
      await service.initialize();

      expect(gateway.requestCount, 0);
      expect(service.isSyncEnabled, isTrue);
    });

    test('switching sync on presents the sheet', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);

      await HealthService.withGateway(gateway).setSyncEnabled(true);

      expect(gateway.requestCount, 1);
    });

    test('switching on again does not present the sheet twice', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);

      await service.setSyncEnabled(true);
      await service.setSyncEnabled(false);
      await service.setSyncEnabled(true);

      expect(gateway.requestCount, 1);
    });
  });

  group('the switch reflects what HealthKit actually allows', () {
    test('a denied request leaves sync off', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: false);
      final service = HealthService.withGateway(gateway);

      final enabled = await service.setSyncEnabled(true);

      expect(enabled, isFalse);
      expect(service.isSyncEnabled, isFalse);
      expect(await service.writeWorkoutSession(sessionOf()), isFalse);
      expect(gateway.writeCount, 0);
    });

    test('a denied request is not persisted as enabled', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: false);
      await HealthService.withGateway(gateway).setSyncEnabled(true);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('health_sync_enabled'), isFalse);
    });

    test('authorization revoked while away turns sync off', () async {
      SharedPreferences.setMockInitialValues({'health_sync_enabled': true});
      // Authorization was granted once, then revoked in iOS Settings.
      final gateway = FakeHealthGateway(grantsAuthorization: false);
      final service = HealthService.withGateway(gateway);

      await service.initialize();

      expect(service.isSyncEnabled, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('health_sync_enabled'), isFalse);
    });

    test('an unsupported platform never enables sync', () async {
      final gateway = FakeHealthGateway(
        isSupported: false,
        grantsAuthorization: true,
      );
      final service = HealthService.withGateway(gateway);

      final enabled = await service.setSyncEnabled(true);

      expect(enabled, isFalse);
      expect(gateway.requestCount, 0);
      expect(await service.writeWorkoutSession(sessionOf()), isFalse);
    });
  });

  group('the preference survives a restart', () {
    test('sync on is remembered', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      await HealthService.withGateway(gateway).setSyncEnabled(true);

      // A new service, as after relaunching, sharing the authorized gateway.
      final restarted = HealthService.withGateway(gateway);
      await restarted.initialize();

      expect(restarted.isSyncEnabled, isTrue);
      expect(await restarted.writeWorkoutSession(sessionOf()), isTrue);
    });

    test('sync off is remembered', () async {
      final gateway = FakeHealthGateway(grantsAuthorization: true);
      final service = HealthService.withGateway(gateway);
      await service.setSyncEnabled(true);
      await service.setSyncEnabled(false);

      final restarted = HealthService.withGateway(gateway);
      await restarted.initialize();

      expect(restarted.isSyncEnabled, isFalse);
      expect(await restarted.writeWorkoutSession(sessionOf()), isFalse);
    });
  });
}
