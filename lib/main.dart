import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/phosphor_icons.dart';

import 'app.dart';
import 'core/notification_service.dart';
import 'core/performance_trace.dart';
import 'core/theme.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'state/providers.dart';
import 'ui/widgets/friendly_error_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  ErrorWidget.builder = (details) => FriendlyErrorView(details: details);
  runApp(_StartupApp(database: AppDatabase()));
}

class _StartupApp extends StatefulWidget {
  const _StartupApp({required this.database});

  final AppDatabase database;

  @override
  State<_StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<_StartupApp> {
  late final GymRepository _repository;

  /// Created once so the ProviderScope override list never changes shape.
  /// Riverpod does not allow adding or removing overrides after the first
  /// build; the service initializes lazily when a notification action needs it.
  late final NotificationService _notifications;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = GymRepository(widget.database);
    _notifications = NotificationService();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await traceAsync('startup.repository.initialize', _repository.initialize);
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      // Notification plumbing is not needed to draw the first screen. Start
      // it after that frame; foreground rest actions await initialization.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          traceAsync(
            'startup.notifications.initialize',
            _notifications.initialize,
          ),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_loading) {
      child = MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const Scaffold(body: Center(child: _StartupSplash())),
      );
    } else if (_error != null) {
      child = MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(PhosphorIconsRegular.warningCircle, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Overload could not open your training data.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text('$_error', textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _initialize,
                    icon: const Icon(
                      PhosphorIconsRegular.arrowCounterClockwise,
                    ),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      child = const OverloadApp();
    }

    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(widget.database),
        notificationServiceProvider.overrideWithValue(_notifications),
      ],
      child: child,
    );
  }
}

/// Branded Tactile Iron splash shown while the repository initializes:
/// the orange bolt tile, the OVERLOAD wordmark and a mono readout line.
/// Matches the native launch icon so cold start reads as one surface.
class _StartupSplash extends StatefulWidget {
  const _StartupSplash();

  @override
  State<_StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<_StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>() ?? OverloadTokens.dark;
    final pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.72, curve: Curves.easeOutBack),
    );
    final fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1).animate(pop),
          child: FadeTransition(
            opacity: _controller,
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  left: BorderSide(color: tokens.primaryEdgeDeep),
                  right: BorderSide(color: tokens.primaryEdgeDeep),
                  top: BorderSide(color: tokens.primaryEdgeDeep),
                  bottom: BorderSide(color: tokens.primaryEdgeDeep, width: 3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.28),
                    blurRadius: 26,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                PhosphorIconsFill.lightning,
                size: 42,
                color: scheme.onPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FadeTransition(
          opacity: fade,
          child: Column(
            children: [
              Text(
                'OVERLOAD',
                style: theme.textTheme.displayMedium?.copyWith(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'TRAIN · LOG · PROGRESS',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.secondary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        FadeTransition(
          opacity: fade,
          child: SizedBox(
            width: 140,
            child: LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.secondary,
            ),
          ),
        ),
      ],
    );
  }
}
