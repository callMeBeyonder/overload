import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/phosphor_icons.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/equipment.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

class PlateBreakdown extends ConsumerWidget {
  const PlateBreakdown({
    super.key,
    required this.exercise,
    required this.weight,
    this.compact = false,
  });

  final Exercise exercise;
  final double? weight;

  /// Logger mode: short sleeve schematic with a one-line per-side summary
  /// instead of the tall sleeve + chip wrap, reclaiming ~40px above the
  /// fold. The plate calculator keeps the full-size treatment.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final double? weight = this.weight;

    switch (exercise.equipment) {
      case EquipmentType.machine:
      case EquipmentType.cable:
        return _Line(
          icon: PhosphorIconsRegular.ruler,
          text: weight == null
              ? 'Set a weight to see the stack load'
              : '${formatWeight(weight)} kg stack',
          color: theme.colorScheme.onSurfaceVariant,
        );

      case EquipmentType.bodyweight:
        final added = weight ?? 0;
        return _Line(
          icon: PhosphorIconsRegular.personSimple,
          text: added <= 0
              ? 'Bodyweight'
              : 'Bodyweight + ${formatWeight(added)} kg',
          color: theme.colorScheme.onSurfaceVariant,
        );

      case EquipmentType.dumbbell:
        if (weight == null) {
          return _Line(
            icon: PhosphorIconsRegular.info,
            text: 'Set a weight to see the pair',
            color: theme.colorScheme.onSurfaceVariant,
          );
        }
        final ladder = inventory.dumbbellLadder;
        final exact = ladder.sizes.any((size) => (size - weight).abs() < 0.001);
        final previous = ladder.previousLoad(weight);
        final next = ladder.nextLoad(weight);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Line(
              icon: PhosphorIconsRegular.barbell,
              text: 'Pair: 2 × ${formatWeight(weight)} kg',
              color: theme.colorScheme.onSurface,
            ),
            if (!exact) ...[
              const SizedBox(height: 4),
              _Line(
                icon: PhosphorIconsRegular.warning,
                text: [
                  'Not one of your dumbbell pairs.',
                  if (previous != null)
                    'Nearest lower: ${formatWeight(previous)} kg.',
                  if (next != null) 'Next pair: ${formatWeight(next)} kg.',
                ].join(' '),
                color: theme.colorScheme.error,
              ),
            ],
          ],
        );

      case EquipmentType.barbell:
        if (weight == null) {
          return _Line(
            icon: PhosphorIconsRegular.info,
            text: 'Set a weight to see the plates',
            color: theme.colorScheme.onSurfaceVariant,
          );
        }
        final platesWeight = weight;
        if (platesWeight <= 0) {
          return _Line(
            icon: PhosphorIconsRegular.ruler,
            text: 'Empty bar — no plates',
            color: theme.colorScheme.onSurfaceVariant,
          );
        }
        final ladder = inventory.barbellLadder;
        final plates = ladder.platesFor(platesWeight);
        if (plates == null) {
          final nearest = ladder.nearestLoads(weight);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Line(
                icon: PhosphorIconsRegular.warning,
                text: 'Not loadable with your plates.',
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 5),
              Text(
                [
                  if (nearest.lower != null)
                    'Lower: ${formatWeight(nearest.lower)} kg',
                  if (nearest.upper != null)
                    'Upper: ${formatWeight(nearest.upper)} kg',
                ].join('  ·  '),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );
        }
        if (plates.isEmpty) {
          return _Line(
            icon: PhosphorIconsRegular.ruler,
            text: 'Empty bar — no plates',
            color: theme.colorScheme.onSurfaceVariant,
          );
        }
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BarbellSleeveVisual(plates: plates, height: 42),
              const SizedBox(height: 6),
              Text(
                '${plates.map(formatWeight).join(' + ')} KG PER SIDE',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BarbellSleeveVisual(plates: plates),
            const SizedBox(height: 10),
            Text(
              'PER SIDE (BAR IGNORED)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [for (final plate in plates) PlateChip(weight: plate)],
            ),
          ],
        );
    }
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Colour-coded (background, foreground) pair for a plate denomination.
/// Shared by [PlateChip], the barbell sleeve visual, and equipment rows.
(Color, Color) plateColorsFor(double weight) {
  if ((weight - 10).abs() < 0.001) {
    return (const Color(0xFFE24A4A), const Color(0xFFFFFFFF));
  }
  if ((weight - 5).abs() < 0.001) {
    return (const Color(0xFF3E7BFA), const Color(0xFFFFFFFF));
  }
  if ((weight - 2.5).abs() < 0.001) {
    return (const Color(0xFF2FA36B), const Color(0xFFFFFFFF));
  }
  if ((weight - 2).abs() < 0.001) {
    return (const Color(0xFFF2C14E), const Color(0xFF2E2508));
  }
  if ((weight - 1.25).abs() < 0.001) {
    return (const Color(0xFF9B6BD6), const Color(0xFFFFFFFF));
  }
  return (const Color(0xFF6B7280), const Color(0xFFFFFFFF));
}

class PlateChip extends StatelessWidget {
  const PlateChip({super.key, required this.weight});

  final double weight;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = plateColorsFor(weight);
    return Container(
      constraints: const BoxConstraints(minWidth: 34),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        formatWeight(weight),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: AppTheme.monoFontFamily,
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Horizontal barbell sleeve: a metallic bar with colour-coded,
/// proportionally sized plate rectangles mirrored on each side.
class _BarbellSleeveVisual extends StatelessWidget {
  const _BarbellSleeveVisual({required this.plates, this.height = 64});

  final List<double> plates;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<OverloadTokens>() ?? OverloadTokens.light;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarbellSleevePainter(
          plates: plates,
          sleeveColor: const Color(0xFF8A94A6),
          outlineColor: tokens.lineStrong,
        ),
      ),
    );
  }
}

class _BarbellSleevePainter extends CustomPainter {
  _BarbellSleevePainter({
    required this.plates,
    required this.sleeveColor,
    required this.outlineColor,
  });

  final List<double> plates;
  final Color sleeveColor;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (plates.isEmpty || size.width <= 0 || size.height <= 0) return;
    final centerY = size.height / 2;
    const sleeveHeight = 10.0;
    final sleeveRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        2,
        centerY - sleeveHeight / 2,
        size.width - 4,
        sleeveHeight,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      sleeveRect,
      Paint()
        ..style = PaintingStyle.fill
        ..color = sleeveColor,
    );
    canvas.drawRRect(
      sleeveRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );

    final maxPlate = plates.reduce(math.max);
    final sqrtMax = math.sqrt(maxPlate);
    final totalSqrt = plates.fold<double>(0, (sum, p) => sum + math.sqrt(p));
    if (totalSqrt <= 0 || sqrtMax <= 0) return;

    const plateGap = 2.0;
    final centerGap = math.max(24.0, size.width * 0.14);
    final perSideWidth = (size.width - centerGap) / 2 - 4;
    if (perSideWidth <= 0) return;
    final available = perSideWidth - plateGap * (plates.length - 1);
    if (available <= 0) return;

    var widths = plates
        .map((plate) => available * math.sqrt(plate) / totalSqrt)
        .toList();
    for (var i = 0; i < widths.length; i++) {
      if (widths[i] < 6) widths[i] = 6;
    }
    final widthsSum = widths.fold<double>(0, (sum, w) => sum + w);
    if (widthsSum > available && widthsSum > 0) {
      final scale = available / widthsSum;
      widths = widths.map((w) => math.max(3.0, w * scale)).toList();
    }

    // Proportional to the canvas so compact sleeves (42px) scale their
    // plates down instead of clipping: tallest plate ≈ 92% of height.
    double plateHeight(double plate) =>
        size.height * (0.36 + 0.56 * (math.sqrt(plate) / sqrtMax));

    void drawPlate(double x, double width, double plate) {
      final height = plateHeight(plate);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, centerY - height / 2, width, height),
        const Radius.circular(3),
      );
      final (fill, _) = plateColorsFor(plate);
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.fill
          ..color = fill,
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outlineColor,
      );
    }

    final centerX = size.width / 2;
    var rightX = centerX + centerGap / 2;
    for (var i = 0; i < plates.length; i++) {
      drawPlate(rightX, widths[i], plates[i]);
      rightX += widths[i] + plateGap;
    }
    var leftEdge = centerX - centerGap / 2;
    for (var i = 0; i < plates.length; i++) {
      final x = leftEdge - widths[i];
      drawPlate(x, widths[i], plates[i]);
      leftEdge = x - plateGap;
    }
  }

  @override
  bool shouldRepaint(covariant _BarbellSleevePainter oldDelegate) {
    if (oldDelegate.sleeveColor != sleeveColor ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.plates.length != plates.length) {
      return true;
    }
    for (var i = 0; i < plates.length; i++) {
      if (oldDelegate.plates[i] != plates[i]) return true;
    }
    return false;
  }
}

/// A large visual used by the standalone plate calculator.
class PlateStack extends StatelessWidget {
  const PlateStack({super.key, required this.plates, this.maxShown = 12});

  final List<double> plates;
  final int maxShown;

  @override
  Widget build(BuildContext context) {
    final visible = plates.take(maxShown).toList();
    final chips = Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final plate in visible) PlateChip(weight: plate),
        if (plates.length > maxShown)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('+${plates.length - maxShown} more'),
          ),
      ],
    );
    if (visible.isEmpty) return chips;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BarbellSleeveVisual(plates: visible),
        const SizedBox(height: 10),
        chips,
      ],
    );
  }
}

/// A compact "10 + 5 + 5 per side" line used in workout previews.
class PlateSummaryLine extends ConsumerWidget {
  const PlateSummaryLine({super.key, required this.weight});

  final double? weight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final summary = platesPerSideSummary(inventory.barbellLadder, weight);
    if (summary == null) return const SizedBox.shrink();
    return Text(
      summary,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Formats achievable plate loads for use in equipment screens.
String describeLoads(List<double> loads, {int max = 21}) {
  if (loads.isEmpty) return 'None';
  final shown = loads.take(max).map(formatWeight).join(', ');
  final extra = loads.length - math.min(max, loads.length);
  return extra > 0 ? '$shown … (+$extra)' : shown;
}
