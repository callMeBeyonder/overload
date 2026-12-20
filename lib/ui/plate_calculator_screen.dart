import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/input_formatters.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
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
  static const double _barWeight = 20;

  final TextEditingController _weight = TextEditingController();
  bool _includeBar = false;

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
    Haptics.tap();
    _weight.text = formatWeight(weight);
    _weight.selection = TextSelection.collapsed(offset: _weight.text.length);
  }

  double _toInputWeight(double plateWeight) =>
      _includeBar ? plateWeight + _barWeight : plateWeight;

  void _setIncludeBar(bool value) {
    if (value == _includeBar) return;
    Haptics.tap();
    final current = _parse();
    final converted = current == null
        ? null
        : value
        ? current + _barWeight
        : (current - _barWeight).clamp(0.0, double.infinity);
    setState(() => _includeBar = value);
    if (converted != null) _useWeight(converted);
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
    final plateWeight = parsed == null
        ? null
        : _includeBar
        ? parsed - _barWeight
        : parsed;
    final quickBase = const [20.0, 30.0, 40.0];
    final quickWeights = [
      for (final weight in quickBase) _toInputWeight(weight),
    ];
    final maxDisplay = _toInputWeight(ladder.maxLoad);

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
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      expandedInsets: EdgeInsets.zero,
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('Plates only'),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('With 20 kg bar'),
                        ),
                      ],
                      selected: {_includeBar},
                      onSelectionChanged: (values) =>
                          _setIncludeBar(values.first),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _weight,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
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
                      labelText: _includeBar ? 'Total weight' : 'Plates weight',
                      hintText: _includeBar ? 'e.g. 60' : 'e.g. 40',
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
                    _includeBar
                        ? 'Total weight including a standard 20 kg bar. '
                              'Overload subtracts the bar to find the plates.'
                        : 'Total plates on both sides. The bar is not counted '
                              'and is never shown.',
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
                      for (final weight in quickWeights)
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
                          label: Text('Max ${formatWeight(maxDisplay)} kg'),
                          onPressed: () => _useWeight(maxDisplay),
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
              message: _includeBar
                  ? 'Type the total weight including the bar. Overload will '
                        'subtract the 20 kg bar and show the plates for each '
                        'side.'
                  : 'Type the total weight of the plates you want on the bar. '
                        'Overload will show the plates for each side.',
              tone: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              foreground: scheme.onSurfaceVariant,
            )
          else if (_includeBar && parsed < _barWeight)
            _MessageCard(
              icon: PhosphorIconsRegular.warningCircle,
              title: 'Below bar weight',
              message:
                  'A standard bar weighs ${formatWeight(_barWeight)} kg on its '
                  'own. Enter ${formatWeight(_barWeight)} kg or more, or '
                  'switch to Plates only.',
              tone: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              foreground: scheme.onSurfaceVariant,
            )
          else if (plateWeight == null || plateWeight <= 0)
            _MessageCard(
              icon: PhosphorIconsRegular.ruler,
              title: 'Empty bar',
              message: _includeBar
                  ? '${formatWeight(parsed)} kg is an empty bar with no plates. '
                        'Add weight above that to load plates on each side.'
                  : '0 kg means no plates. Add plates on both sides for any '
                        'weight above zero.',
              tone: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              foreground: scheme.onSurfaceVariant,
            )
          else
            _buildResult(
              context,
              ladder: ladder,
              weight: plateWeight,
              totalWithBar: _includeBar ? parsed : null,
            ),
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
    double? totalWithBar,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final plates = ladder.platesFor(weight);
    final withBar = totalWithBar != null;
    final enteredLabel = withBar
        ? '${formatWeight(totalWithBar)} kg total'
        : '${formatWeight(weight)} kg';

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
                          withBar
                              ? '$enteredLabel (${formatWeight(weight)} kg '
                                    'plates) is not loadable with your current '
                                    'plates.'
                              : '$enteredLabel is not loadable with your '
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
                  weight: _toInputWeight(nearest.lower!),
                  detail: withBar
                      ? '${formatWeight(nearest.lower!)} kg plates'
                      : null,
                  onUse: () => _useWeight(_toInputWeight(nearest.lower!)),
                ),
              if (nearest.lower != null && nearest.upper != null)
                const SizedBox(height: 8),
              if (nearest.upper != null)
                _NearestRow(
                  label: 'Nearest upper',
                  weight: _toInputWeight(nearest.upper!),
                  detail: withBar
                      ? '${formatWeight(nearest.upper!)} kg plates'
                      : null,
                  onUse: () => _useWeight(_toInputWeight(nearest.upper!)),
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
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  withBar ? 'PER SIDE · 20 KG BAR' : 'PER SIDE (BAR IGNORED)',
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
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
            withBar
                ? 'plates · ${formatWeight(totalWithBar)} kg total with 20 kg '
                      'bar'
                : 'total plates',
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
          Row(
            children: [
              Expanded(
                child: Text(
                  withBar
                      ? 'Each side of the bar. Total includes a standard '
                            '20 kg bar.'
                      : 'Each side of the bar. The bar itself is ignored.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () {
                  final text = plates.isEmpty
                      ? '${formatWeight(weight)} kg: no plates'
                      : withBar
                      ? '${formatWeight(weight)} kg plates '
                            '(${formatWeight(totalWithBar)} kg total with '
                            '20 kg bar): $summary'
                      : '${formatWeight(weight)} kg: $summary';
                  Clipboard.setData(ClipboardData(text: text));
                  Haptics.tap();
                  showAppSnackBar(
                    context,
                    const SnackBar(content: Text('Plate breakdown copied.')),
                  );
                },
                icon: const Icon(PhosphorIconsRegular.archive, size: 15),
                label: const Text('Copy'),
              ),
            ],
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
    this.detail,
  });

  final String label;
  final double weight;
  final VoidCallback onUse;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      label: '$label ${formatWeight(weight)} kg',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onUse,
        child: Container(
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
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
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
        ),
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
