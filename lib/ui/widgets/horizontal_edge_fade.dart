import 'package:flutter/material.dart';

/// Fades both horizontal edges so a scrollable row hints that more content
/// is available without adding a package or changing the row's layout.
///
/// This paints two narrow gradient strips over the edges instead of using a
/// [ShaderMask]. A mask repaints its whole child into an offscreen layer on
/// every frame (a `saveLayer` per frame while scrolling); plain overlays cost
/// two small rects. [color] must match the surface behind the row.
class HorizontalEdgeFade extends StatelessWidget {
  const HorizontalEdgeFade({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final background = color ?? Theme.of(context).scaffoldBackgroundColor;
    final transparent = background.withValues(alpha: 0);
    Widget edge({required bool left}) {
      return Positioned(
        left: left ? 0 : null,
        right: left ? null : 0,
        top: 0,
        bottom: 0,
        width: 22,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: left ? Alignment.centerLeft : Alignment.centerRight,
                end: left ? Alignment.centerRight : Alignment.centerLeft,
                colors: [background, transparent],
              ),
            ),
          ),
        ),
      );
    }

    return Stack(children: [child, edge(left: true), edge(left: false)]);
  }
}
