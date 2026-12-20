import 'dart:async';
import 'dart:ui' show Color;

import 'package:audioplayers/audioplayers.dart';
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

  static const String restActionStartNextSet = 'start_next_set';
  static const String restActionSnooze30 = 'snooze_30s';
  static const String restPayload = 'rest_done';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final AudioPlayer _restSoundPlayer = AudioPlayer();

  /// Plays the in-app triple beep when a rest timer ends with the app in
  /// the foreground (the scheduled notification covers the locked/background
  /// case). Failures are swallowed: a missing audio path must never break
  /// the rest flow — the haptic cue still fires.
  Future<void> playRestDoneSound() async {
    try {
      await _applyAlarmAudioContext();
      await _restSoundPlayer.stop();
      await _restSoundPlayer.play(AssetSource('sounds/rest_done.wav'));
    } catch (error) {
      debugPrint('Could not play rest-done sound: $error');
    }
  }

  /// Routes the beep through Android's alarm stream: it follows the alarm
  /// volume (not media/ringtone) and cuts through silent mode, like a
  /// timer should. Transient focus ducks other audio briefly and lets it
  /// resume afterwards.
  Future<void> _applyAlarmAudioContext() {
    return _restSoundPlayer.setAudioContext(
      AudioContext(
        android: AudioContextAndroid(
          usageType: AndroidUsageType.alarm,
          contentType: AndroidContentType.sonification,
          audioFocus: AndroidAudioFocus.gainTransient,
        ),
      ),
    );
  }

  bool _initialized = false;
  Future<void>? _initializing;

  /// Rest schedule/cancel calls are serialized and tagged with a sequence so
  /// a stale schedule cannot land after a newer cancel/schedule request, and
  /// a stale completion never cancels the newest notification.
  int _restOpSequence = 0;
  Future<void> _restOpQueue = Future<void>.value();

  Future<void> _serializeRestOp(Future<void> Function() op) {
    final next = _restOpQueue.then((_) => op());
    // Keep the queue alive even if one operation fails.
    _restOpQueue = next.catchError((_) {});
    return next;
  }

  void Function(String actionId)? _onRestAction;
  final List<String> _pendingRestActions = <String>[];

  void setRestActionHandler(void Function(String)? handler) {
    _onRestAction = handler;
    if (handler != null && _pendingRestActions.isNotEmpty) {
      final pending = List<String>.from(_pendingRestActions);
      _pendingRestActions.clear();
      for (final actionId in pending) {
        handler(actionId);
      }
    }
  }

  void _dispatchRestAction(String actionId) {
    final handler = _onRestAction;
    if (handler != null) {
      handler(actionId);
    } else {
      _pendingRestActions.add(actionId);
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final actionId = response.actionId;
    if (actionId == restActionStartNextSet || actionId == restActionSnooze30) {
      _dispatchRestAction(actionId!);
    } else if (response.payload == restPayload) {
      _dispatchRestAction(restActionStartNextSet);
    }
  }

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
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      _initialized = true;
      // Preload the rest-done beep so the first expiry plays instantly
      // instead of after an asset-load hitch.
      try {
        await _applyAlarmAudioContext();
        await _restSoundPlayer.setSource(AssetSource('sounds/rest_done.wav'));
      } catch (error) {
        debugPrint('Could not preload rest-done sound: $error');
      }
      try {
        final launchDetails = await _plugin.getNotificationAppLaunchDetails();
        final response = launchDetails?.notificationResponse;
        if (response != null) {
          _handleNotificationResponse(response);
        }
      } catch (error) {
        debugPrint('Could not check notification launch details: $error');
      }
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
    final requestId = ++_restOpSequence;
    await _serializeRestOp(() async {
      if (requestId != _restOpSequence) return;
      await initialize();
      if (!_initialized || requestId != _restOpSequence) return;
      try {
        await _plugin.cancel(id: _restNotificationId);
        if (requestId != _restOpSequence) return;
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
              actions: [
                AndroidNotificationAction(
                  restActionStartNextSet,
                  'Next set',
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  restActionSnooze30,
                  '+30s',
                  showsUserInterface: true,
                ),
              ],
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Rest complete',
          body: 'Time for your next set of $exerciseName.',
          payload: restPayload,
        );
      } catch (error) {
        debugPrint('Could not schedule rest notification: $error');
      }
    });
  }

  Future<void> cancelRestDone() async {
    final requestId = ++_restOpSequence;
    await _serializeRestOp(() async {
      if (requestId != _restOpSequence) return;
      // If initialization began in the background, wait for it before
      // canceling so a pending schedule cannot land after the workout ended.
      final pending = _initializing;
      if (pending != null) await pending;
      if (!_initialized || requestId != _restOpSequence) return;
      try {
        await _plugin.cancel(id: _restNotificationId);
      } catch (error) {
        debugPrint('Could not cancel rest notification: $error');
      }
    });
  }
}
