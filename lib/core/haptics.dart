import 'package:flutter/services.dart';

/// Small, consistent haptic vocabulary for the app.
class Haptics {
  const Haptics._();

  static void tap() => HapticFeedback.selectionClick();

  static void light() => HapticFeedback.lightImpact();

  static void medium() => HapticFeedback.mediumImpact();

  static void success() => HapticFeedback.mediumImpact();

  static void warning() => HapticFeedback.heavyImpact();
}
