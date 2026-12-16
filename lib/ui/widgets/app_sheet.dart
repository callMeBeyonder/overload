import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

import '../../core/theme.dart';

/// Pushes a full-screen modal as a modern draggable sheet.
///
/// iOS gets the Cupertino sheet; every other platform gets the plain sheet.
///
/// The sheet routes only clip their child to the sheet shape — they do not
/// paint a background. Wrapping the child in a themed [Material] surface
/// here guarantees every sheet (including bare Column content like the
/// "Why this target?" explanation) renders on an opaque surface instead of
/// transparently over the dimmed page behind it.
extension AppSheetRouteX on Widget {
  Route<T> asAppSheetRoute<T>() {
    final Widget child = this;
    final Widget surfaceChild = Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final tokens =
            theme.extension<OverloadTokens>() ?? OverloadTokens.light;
        // Tactile sheet: elevated plate with the concept's 2px orange top edge.
        return Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: tokens.surfaceElevated,
              border: Border(
                top: BorderSide(color: theme.colorScheme.primary, width: 2),
              ),
            ),
            child: child,
          ),
        );
      },
    );
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return StupidSimpleCupertinoSheetRoute<T>(child: surfaceChild);
    }
    return StupidSimpleSheetRoute<T>(child: surfaceChild);
  }
}
