import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/input_formatters.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../domain/equipment.dart';
import '../state/providers.dart';
import 'widgets/common.dart';
import 'widgets/skeleton.dart';
import 'widgets/focus_controls.dart';
import 'widgets/plate_breakdown.dart';
import 'widgets/tactile.dart';

class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen({super.key});

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  static const _standardPlateSizes = <double>[10, 5, 2.5, 2, 1.25, 0.5];
  static const _maxPlateCount = 24;
  static const _maxDumbbellSize = 200.0;

  Map<double, int>? _plates;
  List<double>? _dumbbells;
  bool _saving = false;
  String? _error;

  void _syncFrom(EquipmentInventory inventory) {
    _plates ??= {
      for (final size in _standardPlateSizes) size: 0,
      ...inventory.plates,
    };
    _dumbbells ??= (List<double>.from(inventory.dumbbells)..sort());
  }

  List<double> get _plateSizes {
    final sizes = <double>{..._standardPlateSizes, ...?_plates?.keys}.toList()
      ..sort((a, b) => b.compareTo(a));
    return sizes;
  }

  EquipmentInventory get _inventory => EquipmentInventory(
    plates: Map<double, int>.from(_plates ?? const {}),
    dumbbells: List<double>.from(_dumbbells ?? const []),
  );

  Future<void> _addDumbbell() async {
    final raw = await promptText(
      context,
      title: 'Add dumbbell size',
      hintText: 'Weight in kg per hand',
      confirmLabel: 'Add',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'^\d+[.,]?\d{0,2}')),
        const MaxAmountInputFormatter(_maxDumbbellSize),
      ],
    );
    if (raw == null || !mounted) return;
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || value <= 0 || value > _maxDumbbellSize) {
      setState(() {
        _error =
            'Enter a dumbbell weight between 0 and '
            '${formatWeight(_maxDumbbellSize)} kg per hand.';
      });
      return;
    }
    final sizes = _dumbbells ?? <double>[];
    if (sizes.any((size) => (size - value).abs() < 0.001)) {
      setState(() {
        _error = '${formatWeight(value)} kg is already in your dumbbell list.';
      });
      return;
    }
    setState(() {
      _dumbbells = sizes..add(value);
      _dumbbells!.sort();
      _error = null;
    });
  }

  void _removeDumbbell(double size) {
    setState(() {
      _dumbbells = [...?_dumbbells]
        ..removeWhere((value) => (value - size).abs() < 0.001);
      _error = null;
    });
  }

  Future<void> _resetDefaults() async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset equipment?',
      message:
          'Your plate counts and dumbbell sizes will go back to the home '
          'gym defaults: 49 kg of plates and 2-20 kg pairs.',
      confirmLabel: 'Reset',
    );
    if (!confirmed || !mounted) return;
    final inventory = EquipmentInventory.defaultInventory;
    setState(() {
      _plates = {
        for (final size in _standardPlateSizes) size: 0,
        ...inventory.plates,
      };
      _dumbbells = List<double>.from(inventory.dumbbells)..sort();
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(settingsProvider.notifier).saveInventory(_inventory);
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        const SnackBar(content: Text('Equipment saved.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save equipment: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Equipment'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Equipment options',
            icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
            onSelected: (value) {
              if (value == 'reset') _resetDefaults();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'reset',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(PhosphorIconsRegular.arrowCounterClockwise),
                  title: Text('Reset to home gym defaults'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: EngageButton(
            label: 'Save equipment',
            icon: PhosphorIconsRegular.check,
            busy: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
      body: settings.when(
        loading: () => const ScreenSkeleton(header: false, rows: 5),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(settingsProvider),
        ),
        data: (state) {
          _syncFrom(state.inventory);
          final plates = _plates!;
          final dumbbells = _dumbbells!;
          final inventory = _inventory;
          final barbellMax = inventory.barbellLadder.maxLoad;
          final dumbbellMax = inventory.dumbbellLadder.maxLoad;
          final plateTotal = plates.entries.fold<double>(
            0,
            (sum, entry) => sum + (entry.key * entry.value),
          );
          final oddCounts = plates.entries
              .where((entry) => entry.value.isOdd && entry.value > 0)
              .map((entry) => formatWeight(entry.key))
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                // Standard panel, not a tinted slab — orange tile stays accent.
                decoration: calmCardDecoration(theme),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        PhosphorIconsRegular.barbell,
                        color: scheme.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${formatWeight(plateTotal)} kg of plates',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Barbell max ${formatWeight(barbellMax)} kg · '
                            'Dumbbell max ${formatWeight(dumbbellMax)} kg per hand',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'Barbell plates'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total plates you own, both sides. Overload pairs them '
                        'automatically — one count of 2 gives you one plate per '
                        'side. Bar weight is ignored.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final size in _plateSizes)
                        _PlateCountRow(
                          size: size,
                          value: plates[size] ?? 0,
                          min: 0,
                          max: _maxPlateCount,
                          onChanged: (value) => setState(() {
                            _plates = {...plates, size: value};
                            _error = null;
                          }),
                        ),
                      Divider(height: 18, color: scheme.outlineVariant),
                      _SummaryRow(
                        label: 'Loadable barbell maximum',
                        value: '${formatWeight(barbellMax)} kg',
                      ),
                      const SizedBox(height: 4),
                      _SummaryRow(
                        label: 'Plate combinations',
                        value: '${inventory.barbellLadder.loads.length} steps',
                      ),
                      if (oddCounts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Odd counts for ${oddCounts.join(', ')} kg: one plate '
                          'is left unused because both sides must match.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.error,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SectionHeader(
                title: 'Dumbbells',
                action: TextButton.icon(
                  onPressed: _addDumbbell,
                  icon: const Icon(PhosphorIconsRegular.plus, size: 18),
                  label: const Text('Add size'),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sizes you own, per hand. Each pair is one size; '
                        'dumbbell exercises use the load in each hand.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (dumbbells.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Icon(
                                PhosphorIconsRegular.info,
                                size: 17,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'No dumbbell sizes yet. Add one below.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final size in dumbbells)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color:
                                        theme
                                            .extension<OverloadTokens>()
                                            ?.keycap ??
                                        scheme.surfaceContainerHighest,
                                    border: Border.all(
                                      color:
                                          theme
                                              .extension<OverloadTokens>()
                                              ?.keycapBorder ??
                                          scheme.outlineVariant,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    PhosphorIconsRegular.barbell,
                                    size: 17,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    '${formatWeight(size)} kg per hand',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                StepButton(
                                  tooltip: 'Remove ${formatWeight(size)} kg',
                                  onPressed: () => _removeDumbbell(size),
                                  icon: PhosphorIconsRegular.minus,
                                ),
                              ],
                            ),
                          ),
                      // (The section header's "Add size" action above is the
                      // single add affordance — a second button here was a
                      // duplicate CTA for the same action.)
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        PhosphorIconsRegular.warningCircle,
                        size: 18,
                        color: scheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Changes take effect for the next prescribed workout. Existing '
                'targets stay the same until you save a session.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlateCountRow extends StatelessWidget {
  const _PlateCountRow({
    required this.size,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
  });

  final double size;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (dotColor, _) = plateColorsFor(size);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: theme.colorScheme.outlineVariant,
                width: 1,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${formatWeight(size)} kg plate',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          StepButton(
            tooltip: 'Decrease',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: PhosphorIconsRegular.minus,
          ),
          SizedBox(
            width: 52,
            child: Text(
              '$value',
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
          StepButton(
            tooltip: 'Increase',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: PhosphorIconsRegular.plus,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
