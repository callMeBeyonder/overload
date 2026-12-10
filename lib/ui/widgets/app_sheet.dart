import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

/// Pushes a full-screen modal as a modern draggable sheet.
///
/// iOS gets the Cupertino sheet; every other platform gets the plain sheet.
extension AppSheetRouteX on Widget {
  Route<T> asAppSheetRoute<T>() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return StupidSimpleCupertinoSheetRoute<T>(child: this);
    }
    return StupidSimpleSheetRoute<T>(child: this);
  }
}
