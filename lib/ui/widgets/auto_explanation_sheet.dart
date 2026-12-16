import 'package:flutter/material.dart';
import '../../core/phosphor_icons.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../domain/autoprogression.dart';
import 'app_sheet.dart';
import 'bottom_insets.dart';
import 'tactile.dart';

/// Shared colour language for autoprogression explanations.
///
/// Blue is information, amber is a review/adjustment, red is an equipment
/// limit, and green is a positive progression signal.
Color autoToneColor(BuildContext context, AutoTone tone) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  final scheme = theme.colorScheme;
  switch (tone) {
    case AutoTone.info:
      return scheme.tertiary;
    case AutoTone.caution:
      return dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    case AutoTone.equipment:
      return scheme.error;
    case AutoTone.positive:
      return scheme.primary;
  }
}

Color autoToneBackground(BuildContext context, AutoTone tone) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final color = autoToneColor(context, tone);
  return color.withValues(alpha: dark ? 0.16 : 0.09);
}

/// A calm, read-only explanation of why Overload chose a target.
///
/// Used by the active workout, Today, Progress and session detail so the
/// autoprogression logic stays transparent everywhere.
Future<void> showAutoExplanationSheet(
  BuildContext context, {
  required AutoExplanation explanation,
  String? title,
  String? subtitle,
}) {
  Haptics.light();
  return Navigator.of(context).push<void>(
    Builder(
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.86;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              24 + bottomControlInset(sheetContext),
            ),
            child: AutoExplanationView(
              explanation: explanation,
              title: title,
              subtitle: subtitle,
            ),
          ),
        );
      },
    ).asAppSheetRoute<void>(),
  );
}

class AutoExplanationView extends StatelessWidget {
  const AutoExplanationView({
    super.key,
    required this.explanation,
    this.title,
    this.subtitle,
  });

  final AutoExplanation explanation;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color:
                    theme.extension<OverloadTokens>()?.keycap ??
                    scheme.surfaceContainer,
                border: Border.all(
                  color:
                      theme.extension<OverloadTokens>()?.keycapBorder ??
                      scheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                PhosphorIconsFill.sparkle,
                size: 21,
                color: scheme.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AUTO TARGET EXPLANATION',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.secondary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title ?? 'Why this target?',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          explanation.headline,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: tactileWellDecoration(theme, radius: 8),
          child: Text(
            explanation.summary,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ),
        if (explanation.warnings.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'NEEDS ATTENTION',
            style: theme.textTheme.labelSmall?.copyWith(
              color: autoToneColor(context, explanation.warnings.first.tone),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final warning in explanation.warnings) ...[
            _WarningCard(warning: warning),
            const SizedBox(height: 8),
          ],
        ],
        if (explanation.benchmark != null &&
            explanation.benchmark!.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
            decoration: tactileWellDecoration(theme, radius: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'THE MATH',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  explanation.benchmark!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (explanation.reasons.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'WHAT DECIDED IT',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          for (final reason in explanation.reasons) ...[
            _ReasonRow(reason: reason),
            const SizedBox(height: 9),
          ],
        ],
        if (explanation.equipmentNote != null &&
            explanation.equipmentNote!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: tactileWellDecoration(theme, radius: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  PhosphorIconsRegular.barbell,
                  size: 15,
                  color: autoToneColor(context, AutoTone.equipment),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    explanation.equipmentNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        EngageButton(label: 'Got it', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.warning});

  final AutoWarning warning;

  IconData get _icon {
    switch (warning.kind) {
      case AutoWarningKind.equipment:
        return PhosphorIconsRegular.barbell;
      case AutoWarningKind.dataQuality:
        return PhosphorIconsRegular.info;
      case AutoWarningKind.noOptimalTarget:
      case AutoWarningKind.repRange:
      case AutoWarningKind.mixedLoads:
      case AutoWarningKind.stalled:
        return PhosphorIconsFill.sparkle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = autoToneColor(context, warning.tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: autoToneBackground(context, warning.tone),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon, size: 16, color: color),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  warning.title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            warning.detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          if (warning.fixes.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final fix in warning.fixes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PhosphorIconsRegular.arrowRight,
                          size: 11,
                          color: color,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          fix.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 10.5,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.reason});

  final AutoReason reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = autoToneColor(context, reason.tone);
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      decoration: BoxDecoration(
        color: autoToneBackground(context, reason.tone),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsFill.sparkle, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reason.title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reason.detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
