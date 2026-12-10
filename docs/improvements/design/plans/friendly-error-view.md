# Fix: A broken widget shows an empty grey box in release

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/friendly-error-view
- **Needs new dependency**: none

## Why

When a widget fails to build, Flutter replaces it with a red screen in debug and an empty grey box in release. A user sees a blank hole in the app with no idea what happened. A friendly view in the app's own colours, with a hidden long-press copy for bug reports, turns a dead end into something recoverable.

## Where

`main.dart` never sets `ErrorWidget.builder`:

```dart
// lib/main.dart:12
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(_StartupApp(database: AppDatabase()));
}
```

## The fix

Add a `FriendlyErrorView` widget and install it globally before `runApp`.

### 1. Create the widget

Create `lib/ui/widgets/friendly_error_view.dart`:

```dart
import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
                    color: scheme.primaryContainer,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: full
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _copied
                                        ? Icons.check_rounded
                                        : Icons.priority_high_rounded,
                                    size: 64,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Something went wrong',
                                    textAlign: TextAlign.center,
                                    style: textTheme.titleLarge?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Restarting the app should fix it.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: scheme.onPrimaryContainer
                                          .withValues(alpha: 0.75),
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
                                    ? Icons.check_rounded
                                    : Icons.priority_high_rounded,
                                size: 32,
                                color: scheme.primary,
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
```

### 2. Install it before the app starts

```dart
// lib/main.dart:12 (target)
import 'ui/widgets/friendly_error_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) => FriendlyErrorView(details: details);
  runApp(_StartupApp(database: AppDatabase()));
}
```

## Steps

1. Create `lib/ui/widgets/friendly_error_view.dart` with the code above.
2. In `lib/main.dart`, add the import and set `ErrorWidget.builder` before `runApp`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "ErrorWidget.builder" lib/main.dart
```
→ 1

```
grep -c "class FriendlyErrorView" lib/ui/widgets/friendly_error_view.dart
```
→ 1

```
grep -c "Clipboard.setData" lib/ui/widgets/friendly_error_view.dart
```
→ 1

## Don't touch

- Do not remove Flutter's debug error printing; only replace the visual widget.
- Do not show exception text in release; the `kDebugMode` branch is the only place it appears.
- No other changes.

## STOP if

- The code at the location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

A broken widget now shows a calm "Something went wrong" panel in the app's colours instead of a grey hole, and a long press copies the real error for a bug report. Trigger it in debug by temporarily throwing inside a small widget's build.
