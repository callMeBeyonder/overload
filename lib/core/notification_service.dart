import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local-only rest timer notifications. The app never asks for an account or
/// network access; these are scheduled by Android's alarm manager.
class NotificationService {
  NotificationService();

  static const int _restNotificationId = 2001;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  Future<void>? _initializing;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (!isSupported || _initialized) return;
    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }
    final initialization = _initialize();
    _initializing = initialization;
    await initialization;
    if (!_initialized) _initializing = null;
  }

  Future<void> _initialize() async {
    try {
      tz_data.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (error) {
        debugPrint('Could not resolve local timezone: $error');
      }

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_overload'),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (error) {
      debugPrint('Could not initialize notifications: $error');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool> requestPermission() async {
    await initialize();
    if (!_initialized) return false;
    try {
      final granted = await _android?.requestNotificationsPermission();
      // Older Android versions do not need runtime permission and may return
      // null; assume it is granted in that case.
      return granted ?? true;
    } catch (error) {
      debugPrint('Could not request notification permission: $error');
      return false;
    }
  }

  Future<void> scheduleRestDone({
    required Duration duration,
    required String exerciseName,
  }) async {
    if (duration <= Duration.zero) return;
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _restNotificationId);
      final scheduled = tz.TZDateTime.now(tz.local).add(duration);
      await _plugin.zonedSchedule(
        id: _restNotificationId,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'rest_timer',
            'Rest timer',
            channelDescription: 'Alerts you when your rest is over',
            importance: Importance.high,
            priority: Priority.high,
            enableVibration: true,
            category: AndroidNotificationCategory.reminder,
            color: Color(0xFF3B82F6),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Rest complete',
        body: 'Time for your next set of $exerciseName.',
      );
    } catch (error) {
      debugPrint('Could not schedule rest notification: $error');
    }
  }

  Future<void> cancelRestDone() async {
    // If initialization began in the background, wait for it before canceling
    // so a pending schedule cannot land after the workout has ended.
    final pending = _initializing;
    if (pending != null) await pending;
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _restNotificationId);
    } catch (error) {
      debugPrint('Could not cancel rest notification: $error');
    }
  }
}
