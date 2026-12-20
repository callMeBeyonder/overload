import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/phosphor_icons.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';

/// Shows a snackbar with one neutral haptic cue.
void showAppSnackBar(BuildContext context, SnackBar snackBar) {
  Haptics.tap();
  ScaffoldMessenger.of(context).showSnackBar(snackBar);
}

/// Shows an error snackbar with a warning haptic cue.
void showErrorSnackBar(BuildContext context, SnackBar snackBar) {
  Haptics.warning();
  ScaffoldMessenger.of(context).showSnackBar(snackBar);
}

/// Distinct, code-drawn equipment glyphs. The vendored Phosphor subset has no
/// dumbbell/machine/cable glyphs, so these are painted: a long bar with plates,
/// a short dumbbell, a weight stack, a cable pulley, and a bodyweight figure.
class EquipmentGlyph extends StatelessWidget {
  const EquipmentGlyph({
    super.key,
    required this.equipment,
    this.size = 20,
    this.color,
  });

  final EquipmentType equipment;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EquipmentGlyphPainter(equipment: equipment, color: resolved),
      ),
    );
  }
}

class _EquipmentGlyphPainter extends CustomPainter {
  _EquipmentGlyphPainter({required this.equipment, required this.color});

  final EquipmentType equipment;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    switch (equipment) {
      case EquipmentType.barbell:
        canvas.drawLine(const Offset(2, 12), const Offset(22, 12), stroke);
        for (final x in [3.0, 18.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, 6, 3, 12),
              const Radius.circular(1.2),
            ),
            fill,
          );
        }
        for (final x in [7.0, 14.5]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, 8.5, 2.5, 7),
              const Radius.circular(1),
            ),
            fill,
          );
        }
      case EquipmentType.dumbbell:
        canvas.drawLine(const Offset(7, 12), const Offset(17, 12), stroke);
        for (final x in [3.0, 17.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, 5.5, 4, 13),
              const Radius.circular(1.6),
            ),
            fill,
          );
        }
      case EquipmentType.machine:
        for (var i = 0; i < 3; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(4, 4.0 + i * 6, 14, 4),
              const Radius.circular(1.4),
            ),
            fill,
          );
        }
        canvas.drawLine(const Offset(20, 4), const Offset(20, 20), stroke);
        canvas.drawCircle(const Offset(17, 12), 1.5, fill);
      case EquipmentType.cable:
        canvas.drawCircle(const Offset(12, 5), 3, stroke);
        canvas.drawLine(const Offset(12, 8), const Offset(12, 15), stroke);
        canvas.drawLine(const Offset(7, 18), const Offset(17, 18), stroke);
        canvas.drawLine(const Offset(12, 15), const Offset(12, 18), stroke);
        canvas.drawLine(const Offset(7, 21), const Offset(17, 21), stroke);
      case EquipmentType.bodyweight:
        canvas.drawCircle(const Offset(12, 5.5), 2.6, fill);
        canvas.drawLine(const Offset(12, 8.5), const Offset(12, 15), stroke);
        canvas.drawLine(
          const Offset(6.5, 10.5),
          const Offset(17.5, 10.5),
          stroke,
        );
        canvas.drawLine(const Offset(12, 15), const Offset(8.5, 21.5), stroke);
        canvas.drawLine(const Offset(12, 15), const Offset(15.5, 21.5), stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _EquipmentGlyphPainter oldDelegate) {
    return oldDelegate.equipment != equipment || oldDelegate.color != color;
  }
}

/// Tonal tile background by muscle group (push = green tint, pull = blue
/// tint, legs = strongest neutral, everything else = standard fill).
/// Colour-codes exercise tiles at a glance without imagery.
Color muscleGroupTint(ColorScheme scheme, String muscleGroup) {
  final group = muscleGroup.toLowerCase();
  if (group.contains('rear') ||
      group.contains('back') ||
      group.contains('bicep') ||
      group.contains('trap') ||
      group.contains('lat')) {
    return scheme.tertiaryContainer;
  }
  if (group.contains('chest') ||
      group.contains('shoulder') ||
      group.contains('tricep') ||
      group.contains('delt')) {
    return scheme.primaryContainer;
  }
  if (group.contains('quad') ||
      group.contains('hamstring') ||
      group.contains('glut') ||
      group.contains('calf') ||
      group.contains('adductor')) {
    return scheme.surfaceContainerHighest;
  }
  return scheme.surfaceContainer;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 26, 2, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color:
                  theme.extension<OverloadTokens>()?.well ??
                  theme.colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Icon(
              icon,
              size: 28,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            PhosphorIconsRegular.warningCircle,
            size: 42,
            color: theme.colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(
            'Something went wrong',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$error',
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Telemetry cell (`.t-cell`): recessed well, mono label, big mono value.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color:
            theme.extension<OverloadTokens>()?.well ??
            theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: theme.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final theme = Theme.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                )
              : null,
          onPressed: () {
            Haptics.tap();
            Navigator.pop(context, true);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String hintText = 'Name',
  String confirmLabel = 'Save',
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(hintText: hintText),
        onSubmitted: (value) {
          final text = value.trim();
          if (text.isNotEmpty) {
            Haptics.tap();
            Navigator.pop(context, text);
          }
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            if (text.isNotEmpty) {
              Haptics.tap();
              Navigator.pop(context, text);
            }
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.suffix,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<OverloadTokens>();
    Widget padButton(IconData icon, String tooltip, VoidCallback? onPressed) {
      final enabled = onPressed != null;
      return Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        excludeSemantics: true,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Tooltip(
            message: tooltip,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: enabled
                    ? () {
                        Haptics.tap();
                        onPressed();
                      }
                    : null,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tokens?.keycap ?? theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border(
                      left: BorderSide(
                        color:
                            tokens?.keycapBorder ??
                            theme.colorScheme.outlineVariant,
                      ),
                      right: BorderSide(
                        color:
                            tokens?.keycapBorder ??
                            theme.colorScheme.outlineVariant,
                      ),
                      top: BorderSide(
                        color:
                            tokens?.keycapBorder ??
                            theme.colorScheme.outlineVariant,
                      ),
                      bottom: BorderSide(
                        color:
                            tokens?.keycapBorder ??
                            theme.colorScheme.outlineVariant,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        padButton(
          PhosphorIconsRegular.minus,
          'Decrease',
          value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 56,
          child: Text(
            suffix == null ? '$value' : '$value $suffix',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        padButton(
          PhosphorIconsRegular.plus,
          'Increase',
          value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class InfoPill extends StatelessWidget {
  const InfoPill({super.key, required this.label, this.icon, this.color});

  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var foreground = color ?? theme.colorScheme.onSurfaceVariant;
    // Accent pills paint the accent at 10% over the page surface. For small
    // 10.5px labels that tint lifts the background enough to miss 4.5:1, so
    // darken custom accents in light mode while leaving neutral pills alone.
    if (color != null) {
      // Accent pills paint the accent at 10% over the surface. Darken custom
      // accents in light mode and lighten them in dark mode so the 10.5px
      // label still clears 4.5:1 against the resulting tint.
      foreground = theme.brightness == Brightness.light
          ? Color.lerp(foreground, const Color(0xFF000000), 0.16)!
          : Color.lerp(foreground, const Color(0xFFFFFFFF), 0.22)!;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color == null
            ? (theme.extension<OverloadTokens>()?.keycap ??
                  theme.colorScheme.surfaceContainer)
            : foreground.withValues(alpha: 0.12),
        border: color == null
            ? Border.all(
                color:
                    theme.extension<OverloadTokens>()?.keycapBorder ??
                    theme.colorScheme.outlineVariant,
              )
            : null,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
