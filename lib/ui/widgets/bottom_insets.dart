import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Space at the end of a scrollable so its last item clears the system
/// navigation bar or gesture area.
///
/// Unlike `SafeArea`, this does not shrink the viewport: items keep scrolling
/// under the bar and the list simply ends with breathing room.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding > minimum ? viewPadding : minimum;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context));
  }
}

/// Extra space below sticky controls so they clear the Android gesture area.
///
/// Gesture navigation often reports no bottom [MediaQueryData.padding] even
/// though the bottom strip still belongs to the system. This keeps a minimum
/// comfortable inset while respecting stronger system padding when present.
double bottomControlInset(BuildContext context, {double minimum = 32}) {
  final media = MediaQuery.of(context);
  return math.max(
    math.max(media.viewPadding.bottom, media.systemGestureInsets.bottom),
    minimum,
  );
}
