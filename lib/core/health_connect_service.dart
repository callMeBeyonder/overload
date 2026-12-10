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
    required this.syncedAt,
  });

  final int weightsWritten;
  final int workoutsWritten;
  final DateTime syncedAt;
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

    final since = await repo.getHealthLastSyncAt();
    var weightsWritten = 0;
    var workoutsWritten = 0;

    for (final entry in await repo.getBodyweightEntries()) {
      if (since != null && !entry.date.isAfter(since)) continue;
      try {
        final written = await _health.writeHealthData(
          value: entry.weightKg,
          type: HealthDataType.WEIGHT,
          startTime: entry.date,
          clientRecordId: 'overload-bw-${entry.id}',
          clientRecordVersion: 1,
        );
        if (written) weightsWritten++;
      } catch (_) {
        // Continue with the remaining records; only successes count.
      }
    }

    final sessions = await repo.getRecentWorkouts(limit: 10000, since: since);
    for (final session in sessions) {
      if (session.duration <= Duration.zero) continue;
      final end = session.date;
      final start = end.subtract(session.duration);
      final title = session.routineName ?? 'Workout';
      final clientRecordId = 'overload-session-${session.sessionId}';
      try {
        final written = await _health.writeWorkoutData(
          activityType: HealthWorkoutActivityType.STRENGTH_TRAINING,
          start: start,
          end: end,
          title: title,
          clientRecordId: clientRecordId,
          clientRecordVersion: 1,
        );
        if (written) workoutsWritten++;
      } catch (_) {
        try {
          final written = await _health.writeWorkoutData(
            activityType: HealthWorkoutActivityType.WEIGHTLIFTING,
            start: start,
            end: end,
            title: title,
            clientRecordId: clientRecordId,
            clientRecordVersion: 1,
          );
          if (written) workoutsWritten++;
        } catch (_) {
          // Continue with the remaining records; only successes count.
        }
      }
    }

    final syncedAt = DateTime.now();
    await repo.setHealthLastSyncAt(syncedAt);
    return HealthSyncResult(
      weightsWritten: weightsWritten,
      workoutsWritten: workoutsWritten,
      syncedAt: syncedAt,
    );
  }
}
