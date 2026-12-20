import 'dart:io' show Platform;

import 'package:health/health.dart';

import '../data/repository.dart';

enum HealthConnectAvailability {
  available,
  needsInstall,
  unavailable,
  unsupported,
}

class HealthSyncResult {
  const HealthSyncResult({
    required this.weightsWritten,
    required this.workoutsWritten,
    required this.weightsFailed,
    required this.workoutsFailed,
    required this.syncedAt,
  });

  final int weightsWritten;
  final int workoutsWritten;
  final int weightsFailed;
  final int workoutsFailed;
  final DateTime syncedAt;

  int get failedCount => weightsFailed + workoutsFailed;
}

class HealthConnectService {
  HealthConnectService([Health? health]) : _health = health ?? Health();

  final Health _health;

  static const _types = [HealthDataType.WEIGHT, HealthDataType.WORKOUT];
  static const _permissions = [HealthDataAccess.WRITE, HealthDataAccess.WRITE];

  Future<HealthConnectAvailability> availability() async {
    if (!Platform.isAndroid) return HealthConnectAvailability.unsupported;
    try {
      final status = await _health.getHealthConnectSdkStatus();
      switch (status) {
        case HealthConnectSdkStatus.sdkAvailable:
          return HealthConnectAvailability.available;
        case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
          return HealthConnectAvailability.needsInstall;
        case HealthConnectSdkStatus.sdkUnavailable:
          return HealthConnectAvailability.unavailable;
        case null:
          final available = await _health.isHealthConnectAvailable();
          return available
              ? HealthConnectAvailability.available
              : HealthConnectAvailability.unavailable;
      }
    } catch (_) {
      return HealthConnectAvailability.unsupported;
    }
  }

  Future<void> promptInstall() => _health.installHealthConnect();

  Future<bool> ensureAuthorized() async {
    await _health.configure();
    final granted = await _health.hasPermissions(
      _types,
      permissions: _permissions,
    );
    if (granted == true) return true;
    await _health.requestAuthorization(_types, permissions: _permissions);
    final grantedAfter = await _health.hasPermissions(
      _types,
      permissions: _permissions,
    );
    return grantedAfter == true;
  }

  Future<HealthSyncResult> syncNow(GymRepository repo) async {
    final authorized = await ensureAuthorized();
    if (!authorized) {
      throw StateError('Health Connect permission not granted');
    }

    var weightsWritten = 0;
    var workoutsWritten = 0;
    var weightsFailed = 0;
    var workoutsFailed = 0;
    // Track synced record ids rather than a timestamp cursor: failed writes
    // are retried, and backdated/imported records are not skipped forever.
    final syncedWeightIds = await repo.getHealthSyncedWeightIds();
    for (final entry in await repo.getBodyweightEntries()) {
      if (syncedWeightIds.contains(entry.id)) continue;
      var written = false;
      try {
        written = await _health.writeHealthData(
          value: entry.weightKg,
          type: HealthDataType.WEIGHT,
          startTime: entry.date,
          clientRecordId: 'overload-bw-${entry.id}',
          clientRecordVersion: 1,
        );
      } catch (_) {
        written = false;
      }
      if (written) {
        syncedWeightIds.add(entry.id);
        weightsWritten++;
      } else {
        weightsFailed++;
      }
    }
    await repo.setHealthSyncedWeightIds(syncedWeightIds);

    final syncedSessionIds = await repo.getHealthSyncedSessionIds();
    final sessions = await repo.getRecentWorkouts(limit: 100000);
    for (final session in sessions) {
      if (syncedSessionIds.contains(session.sessionId)) continue;
      if (session.duration <= Duration.zero) {
        syncedSessionIds.add(session.sessionId);
        continue;
      }
      final end = session.date;
      final start = end.subtract(session.duration);
      final title = session.routineName ?? 'Workout';
      final clientRecordId = 'overload-session-${session.sessionId}';
      var written = false;
      try {
        written = await _health.writeWorkoutData(
          activityType: HealthWorkoutActivityType.STRENGTH_TRAINING,
          start: start,
          end: end,
          title: title,
          clientRecordId: clientRecordId,
          clientRecordVersion: 1,
        );
        if (!written) {
          written = await _health.writeWorkoutData(
            activityType: HealthWorkoutActivityType.WEIGHTLIFTING,
            start: start,
            end: end,
            title: title,
            clientRecordId: clientRecordId,
            clientRecordVersion: 1,
          );
        }
      } catch (_) {
        try {
          written = await _health.writeWorkoutData(
            activityType: HealthWorkoutActivityType.WEIGHTLIFTING,
            start: start,
            end: end,
            title: title,
            clientRecordId: clientRecordId,
            clientRecordVersion: 1,
          );
        } catch (_) {
          written = false;
        }
      }
      if (written) {
        syncedSessionIds.add(session.sessionId);
        workoutsWritten++;
      } else {
        workoutsFailed++;
      }
    }
    await repo.setHealthSyncedSessionIds(syncedSessionIds);

    final syncedAt = DateTime.now();
    await repo.setHealthLastSyncAt(syncedAt);
    return HealthSyncResult(
      weightsWritten: weightsWritten,
      workoutsWritten: workoutsWritten,
      weightsFailed: weightsFailed,
      workoutsFailed: workoutsFailed,
      syncedAt: syncedAt,
    );
  }
}
