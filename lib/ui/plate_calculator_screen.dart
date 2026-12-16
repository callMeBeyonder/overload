import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/input_formatters.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../domain/equipment.dart';
import '../state/providers.dart';
import 'equipment_screen.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/plate_breakdown.dart';

class PlateCalculatorScreen extends ConsumerStatefulWidget {
  const PlateCalculatorScreen({super.key});

  @override
  ConsumerState<PlateCalculatorScreen> createState() =>
      _PlateCalculatorScreenState();
}

class _PlateCalculatorScreenState extends ConsumerState<PlateCalculatorScreen> {
  final TextEditingController _weight = TextEditingController();

  @override
  void initState() {
    super.initState();
    _weight.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  double? _parse() {
    final text = _weight.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < 0 || value > 100000) {
      return null;
    }
    return value;
  }

  void _useWeight(double weight) {
    _weight.text = formatWeight(weight);
    _weight.selection = TextSelection.collapsed(offset: _weight.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final ladder = inventory.barbellLadder;
    final parsed = _parse();
    final invalid = _weight.text.trim().isNotEmpty && parsed == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Plate calculator')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          BottomPadding.of(context, minimum: 28),
        ),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _weight,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d+[.,]?\d{0,2}'),
                      ),
                      const MaxAmountInputFormatter(100000),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Plates weight',
                      hintText: 'e.g. 40',
                      suffixText: 'kg',
                      errorText: invalid
                          ? 'Enter a number of kilograms.'
                          : null,
                      suffixIcon: _weight.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              onPressed: _weight.clear,
                              icon: const Icon(PhosphorIconsRegular.x),
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Total plates on both sides. The bar is not counted and '
                    'is never shown.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final weight in [20.0, 30.0, 40.0])
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: ActionChip(
                            label: Text('${formatWeight(weight)} kg'),
                            onPressed: () => _useWeight(weight),
                          ),
                        ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: ActionChip(
                          label: Text('Max ${formatWeight(ladder.maxLoad)} kg'),
                          onPressed: () => _useWeight(ladder.maxLoad),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Result'),
          if (invalid)
            _MessageCard(
              icon: PhosphorIconsRegular.warningCircle,
              title: 'Check the weight',
              message:
                  'Use digits and a decimal point, for example 42.5. Negative '
                  'numbers are not loadable.',
              tone: scheme.errorContainer,
              foreground: scheme.onErrorContainer,
            )
          else if (parsed == null)
            _MessageCard(
              icon: PhosphorIconsRegular.calculator,
              title: 'Enter a weight',
              message:
                  'Type the total weight of the plates you want on the bar. '
                  'Overload will show the plates for each side.',
              tone: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              foreground: scheme.onSurfaceVariant,
            )
          else if (parsed <= 0)
            _MessageCard(
              icon: PhosphorIconsRegular.ruler,
              title: 'Empty bar',
              message:
                  '0 kg means no plates. Add plates on both sides for any '
                  'weight above zero.',
              tone: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              foreground: scheme.onSurfaceVariant,
            )
          else
            _buildResult(context, ladder: ladder, weight: parsed),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        PhosphorIconsRegular.barbell,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your barbell',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EquipmentScreen(),
                          ),
                        ),
                        child: const Text('Edit plates'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Up to ${formatWeight(ladder.maxLoad)} kg of plates. '
                    'Pairs must match on each side, so some weights cannot be '
                    'loaded exactly.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(
    BuildContext context, {
    required BarbellLoadLadder ladder,
    required double weight,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final plates = ladder.platesFor(weight);

    if (plates == null) {
      final tokens = theme.extension<OverloadTokens>() ?? OverloadTokens.light;
      final nearest = ladder.nearestLoads(weight);
      return Container(
        decoration: BoxDecoration(
          color: tokens.warningContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tokens.warning, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      PhosphorIconsRegular.warning,
                      color: tokens.warning,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No exact combination',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${formatWeight(weight)} kg is not loadable with your '
                          'current plates.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (nearest.lower != null)
                _NearestRow(
                  label: 'Nearest lower',
                  weight: nearest.lower!,
                  onUse: () => _useWeight(nearest.lower!),
                ),
              if (nearest.lower != null && nearest.upper != null)
                const SizedBox(height: 8),
              if (nearest.upper != null)
                _NearestRow(
                  label: 'Nearest upper',
                  weight: nearest.upper!,
                  onUse: () => _useWeight(nearest.upper!),
                ),
            ],
          ),
        ),
      );
    }

    final summary = plates.isEmpty
        ? 'No plates'
        : '${plates.map(formatWeight).join(' + ')} per side';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InfoPill(
                label: 'Loadable',
                icon: PhosphorIconsFill.checkCircle,
                color: scheme.secondary,
              ),
              const Spacer(),
              Text(
                'PER SIDE (BAR IGNORED)',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${formatWeight(weight)} kg',
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
              letterSpacing: -1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            'total plates',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          PlateStack(plates: plates),
          const SizedBox(height: 12),
          Text(
            summary,
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Each side of the bar. The bar itself is ignored.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _NearestRow extends StatelessWidget {
  const _NearestRow({
    required this.label,
    required this.weight,
    required this.onUse,
  });

  final String label;
  final double weight;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${formatWeight(weight)} kg',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.tonal(
            onPressed: onUse,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Use'),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.tone,
    required this.foreground,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color tone;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tone,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 26, color: foreground),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: foreground.withValues(alpha: 0.9),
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
