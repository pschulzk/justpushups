import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/session.dart';

/// The platform HealthKit calls [HealthService] depends on.
///
/// Extracted behind an interface so the rule that gates writes can be tested
/// without a device. A test that ran against the real HealthKit would pass
/// vacuously off-iOS, where every call short-circuits to `false`.
abstract class HealthGateway {
  /// Whether this platform can store health data at all.
  bool get isSupported;

  /// Prepares the plugin. The `health` package requires this before any use.
  Future<void> configure();

  /// Presents the system permission sheet.
  ///
  /// Deliberately returns nothing. The underlying `requestAuthorization` reports
  /// only that the sheet was shown without error, not that the user agreed, so
  /// its result must never be read as an authorization state. Ask
  /// [hasWriteAuthorization] instead.
  Future<void> requestWriteAuthorization();

  /// Whether HealthKit will currently accept our writes.
  ///
  /// Trustworthy because we ask only about write access. HealthKit refuses to
  /// disclose *read* authorization, but reports sharing status truthfully.
  Future<bool> hasWriteAuthorization();

  Future<bool> writeWorkout({
    required DateTime start,
    required DateTime end,
    required double kilocalories,
  });
}

/// [HealthGateway] backed by Apple HealthKit via the `health` package.
class AppleHealthGateway implements HealthGateway {
  final _health = Health();

  /// The app only ever writes; it never reads the user's health data.
  static const _types = [
    HealthDataType.WORKOUT,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];
  static const _writeAccess = [HealthDataAccess.WRITE, HealthDataAccess.WRITE];

  @override
  bool get isSupported => Platform.isIOS;

  @override
  Future<void> configure() => _health.configure();

  @override
  Future<void> requestWriteAuthorization() =>
      _health.requestAuthorization(_types, permissions: _writeAccess);

  @override
  Future<bool> hasWriteAuthorization() async =>
      await _health.hasPermissions(_types, permissions: _writeAccess) ?? false;

  @override
  Future<bool> writeWorkout({
    required DateTime start,
    required DateTime end,
    required double kilocalories,
  }) async {
    // Functional strength training is Apple's category for bodyweight,
    // functional movements (pushing/pulling), which is exactly what push-ups
    // are. Traditional strength training implies free weights or machines.
    // HealthKit has no calisthenics type; that value is Health Connect only.
    final wroteWorkout = await _health.writeWorkoutData(
      activityType: HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING,
      start: start,
      end: end,
      totalEnergyBurned: kilocalories.round(),
      totalEnergyBurnedUnit: HealthDataUnit.KILOCALORIE,
    );

    if (wroteWorkout) {
      await _health.writeHealthData(
        value: kilocalories,
        type: HealthDataType.ACTIVE_ENERGY_BURNED,
        startTime: start,
        endTime: end,
        unit: HealthDataUnit.KILOCALORIE,
      );
    }

    return wroteWorkout;
  }
}

/// Writes completed workouts to Apple Health, but only with the user's consent.
///
/// Consent has two independent parts, and both must hold before anything leaves
/// the device:
///
///  * the *preference* — the "Sync with Apple Health" switch, persisted here;
///  * the *authorization* — the write access HealthKit granted us.
///
/// Neither implies the other. HealthKit may be authorized while the user has
/// sync switched off, so [writeWorkoutSession] checks [isSyncEnabled], which is
/// the conjunction of the two.
class HealthService {
  /// Persisted user preference. Absent means off: a fresh install syncs nothing
  /// until the user asks for it.
  static const _syncPreferenceKey = 'health_sync_enabled';

  static final HealthService _instance = HealthService._(AppleHealthGateway());
  factory HealthService() => _instance;

  HealthService._(this._gateway);

  @visibleForTesting
  HealthService.withGateway(this._gateway);

  final HealthGateway _gateway;

  bool _syncPreference = false;
  bool _writeAuthorized = false;

  /// Whether completed workouts are written to Apple Health.
  bool get isSyncEnabled => _syncPreference && _writeAuthorized;

  /// Loads the stored preference. Never prompts for permission.
  ///
  /// Asking at launch would show a brand-new user the Health sheet before they
  /// had seen the app. Permission is requested in context instead, by
  /// [setSyncEnabled] when the switch goes on.
  Future<void> initialize() async {
    if (!_gateway.isSupported) return;

    try {
      await _gateway.configure();

      final prefs = await SharedPreferences.getInstance();
      _syncPreference = prefs.getBool(_syncPreferenceKey) ?? false;
      if (!_syncPreference) return;

      // Reads the current status; does not present the permission sheet.
      _writeAuthorized = await _gateway.hasWriteAuthorization();

      // Authorization can be revoked in iOS Settings while we are not running.
      // Forget the preference rather than let the switch claim a sync that
      // cannot happen.
      if (!_writeAuthorized) {
        _syncPreference = false;
        await prefs.setBool(_syncPreferenceKey, false);
      }
    } catch (e) {
      debugPrint('Failed to initialize HealthKit: $e');
      _syncPreference = false;
      _writeAuthorized = false;
    }
  }

  /// Turns syncing on or off, requesting permission when turning it on.
  ///
  /// Returns the state actually reached, which is `false` if the user declined:
  /// iOS presents the sheet only once, so a previously denied app can never
  /// reach `true` here until the user relents in Settings.
  Future<bool> setSyncEnabled(bool enabled) async {
    if (!enabled) {
      _syncPreference = false;
      await _persistPreference(false);
      return false;
    }

    if (!_gateway.isSupported) return false;

    try {
      // `requestAuthorization` can block when permission is already granted,
      // so establish what we have before asking for more.
      _writeAuthorized = await _gateway.hasWriteAuthorization();
      if (!_writeAuthorized) {
        await _gateway.requestWriteAuthorization();
        _writeAuthorized = await _gateway.hasWriteAuthorization();
      }
    } catch (e) {
      debugPrint('Failed to request HealthKit permissions: $e');
      _writeAuthorized = false;
    }

    _syncPreference = _writeAuthorized;
    await _persistPreference(_syncPreference);
    return _syncPreference;
  }

  /// Writes [session] to Apple Health, if and only if the user enabled syncing.
  ///
  /// Returns whether the workout was written. Sessions completed while syncing
  /// is off are never backfilled; syncing applies from the moment it is on.
  Future<bool> writeWorkoutSession(
    Session session, {
    DateTime? sessionStart,
  }) async {
    if (!isSyncEnabled) return false;

    try {
      final endTime = session.date;
      final startTime =
          sessionStart ??
          endTime.subtract(Duration(seconds: session.durationSeconds));

      // Rough estimate: a push-up costs about 0.4 kcal.
      final kilocalories = session.totalActualReps * 0.4;

      return await _gateway.writeWorkout(
        start: startTime,
        end: endTime,
        kilocalories: kilocalories,
      );
    } catch (e) {
      debugPrint('Failed to write workout to HealthKit: $e');
      return false;
    }
  }

  Future<void> _persistPreference(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_syncPreferenceKey, enabled);
    } catch (e) {
      debugPrint('Failed to persist Health sync preference: $e');
    }
  }
}
