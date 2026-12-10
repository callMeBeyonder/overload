import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/phosphor_icons.dart';

/// Friendly replacement for Flutter's red error screen, installed through
/// [ErrorWidget.builder].
///
/// Release builds show no technical details. Debug builds add the exception
/// and stack trace. A long press anywhere copies the details to the clipboard,
/// and the badge swaps to a check for a moment so the gesture has feedback.
class FriendlyErrorView extends StatefulWidget {
  const FriendlyErrorView({super.key, required this.details});

  final FlutterErrorDetails details;

  @override
  State<FriendlyErrorView> createState() => _FriendlyErrorViewState();
}

class _FriendlyErrorViewState extends State<FriendlyErrorView> {
  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    HapticFeedback.mediumImpact();
    await Clipboard.setData(
      ClipboardData(
        text:
            '${widget.details.exceptionAsString()}\n\n'
            '${widget.details.stack}',
      ),
    );
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // The view can land anywhere, including where no Material or
    // Directionality ancestor exists, so it provides its own.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          label: 'Something went wrong. Restarting the app should fix it.',
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: _copy,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final full =
                      constraints.maxHeight.isFinite &&
                      constraints.maxHeight >= 320 &&
                      constraints.maxWidth.isFinite &&
                      constraints.maxWidth >= 300;
                  return Container(
                    width: constraints.hasBoundedWidth
                        ? constraints.maxWidth
                        : null,
                    height: constraints.hasBoundedHeight
                        ? constraints.maxHeight
                        : null,
                    color: scheme.errorContainer,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: full
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _copied
                                        ? PhosphorIconsFill.check
                                        : PhosphorIconsRegular.warning,
                                    size: 64,
                                    color: _copied
                                        ? scheme.primary
                                        : scheme.error,
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Something went wrong',
                                    textAlign: TextAlign.center,
                                    style: textTheme.titleLarge?.copyWith(
                                      color: scheme.onErrorContainer,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Restarting the app should fix it.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: scheme.onErrorContainer.withValues(
                                        alpha: 0.75,
                                      ),
                                    ),
                                  ),
                                  if (kDebugMode) ...[
                                    const SizedBox(height: 24),
                                    Flexible(
                                      child: SingleChildScrollView(
                                        child: Text(
                                          '${widget.details.exceptionAsString()}'
                                          '\n\n${widget.details.stack}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : Icon(
                                _copied
                                    ? PhosphorIconsFill.check
                                    : PhosphorIconsRegular.warning,
                                size: 32,
                                color: _copied ? scheme.primary : scheme.error,
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
