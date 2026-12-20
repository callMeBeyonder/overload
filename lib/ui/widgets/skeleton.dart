import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// A quiet placeholder block shown while a screen's data loads. It fades in
/// once rather than looping a shimmer, so it settles in widget tests and
/// respects reduced-motion settings.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = 10,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<OverloadTokens>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fill = tokens?.well ?? theme.colorScheme.surfaceContainer;
    final line = theme.colorScheme.outlineVariant.withValues(alpha: 0.55);
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: line),
      ),
    );
    if (reduceMotion) return box;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: 0.45 + 0.55 * value,
        child: child,
      ),
      child: box,
    );
  }
}

/// Standard loading skeleton for tab screens: header block, primary card and
/// a couple of list rows.
class ScreenSkeleton extends StatelessWidget {
  const ScreenSkeleton({super.key, this.rows = 3, this.header = true});

  final int rows;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        if (header) ...[
          const Row(
            children: [
              SkeletonBox(width: 150, height: 26),
              Spacer(),
              SkeletonBox(width: 56, height: 36, radius: 8),
            ],
          ),
          const SizedBox(height: 18),
        ],
        const SkeletonBox(height: 156, radius: 14),
        const SizedBox(height: 14),
        const SkeletonBox(height: 64, radius: 12),
        const SizedBox(height: 16),
        for (var i = 0; i < rows; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          const SkeletonBox(height: 58, radius: 12),
        ],
      ],
    );
  }
}
