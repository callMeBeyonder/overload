import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/autoprogression.dart';
import '../../domain/training_block.dart';

/// A compact block/week/RIR label for global and session surfaces.
class BlockPill extends StatelessWidget {
  const BlockPill({super.key, required this.block, this.compact = false});

  final BlockContext? block;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final value = block;
    if (value == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final String label;
    final bool isWarningState;

    if (value.isPaused) {
      label = compact
          ? 'PAUSED'
          : 'PAUSED · Week ${value.week} of ${value.lengthWeeks}';
      isWarningState = true;
    } else if (value.isDeload) {
      label = compact
          ? 'DELOAD'
          : 'DELOAD · Week ${value.week} of ${value.lengthWeeks}';
      isWarningState = true;
    } else {
      label = compact
          ? 'W${value.week}/${value.lengthWeeks} · RIR ${value.targetRir}'
          : 'Block ${value.blockId} · Week ${value.week} of '
                '${value.lengthWeeks} · RIR ${value.targetRir}';
      isWarningState = false;
    }

    final background = isWarningState
        ? (tokens?.warningContainer ?? scheme.tertiaryContainer)
        : scheme.surface;
    final foreground = isWarningState
        ? (tokens?.warning ?? scheme.tertiary)
        : scheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: isWarningState
            ? background
            : (tokens?.well ?? scheme.surfaceContainerLowest),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant, width: 1),
      ),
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
    );
  }
}

/// Prepend the current block to a stored target explanation.
///
/// Stored explanations can be from an earlier week, so replace any existing
/// "Block" reason instead of appending a duplicate.
AutoExplanation withBlockReason(
  AutoExplanation explanation,
  BlockContext? block,
) {
  if (block == null) return explanation;
  final current = AutoReason(
    title: 'Block',
    detail:
        'Week ${block.week} of ${block.lengthWeeks}. '
        'Target RIR ${block.targetRir}. '
        'Deload in ${block.weeksUntilDeload} weeks.',
  );
  return AutoExplanation(
    headline: explanation.headline,
    summary: explanation.summary,
    reasons: [
      current,
      if (block.isDeload)
        const AutoReason(
          title: 'Planned deload',
          detail:
              'This week uses the bottom of the rep range at RIR 4 and does '
              'not feed progression.',
          tone: AutoTone.caution,
        ),
      ...explanation.reasons.where(
        (reason) => reason.title != 'Block' && reason.title != 'Planned deload',
      ),
    ],
    warnings: [
      ...explanation.warnings.where(
        (warning) => warning.title != 'RIR 0 target',
      ),
      if (!block.isDeload && block.targetRir == 0)
        const AutoWarning(
          title: 'RIR 0 target',
          detail:
              'This block week targets RIR 0. Keep the load stable and use '
              'the planned deload that follows.',
          kind: AutoWarningKind.stalled,
          tone: AutoTone.caution,
        ),
    ],
    benchmark: explanation.benchmark,
    equipmentNote: explanation.equipmentNote,
  );
}
