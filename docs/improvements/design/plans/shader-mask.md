# Fix: Horizontal strips don't hint that they can scroll

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/shader-mask
- **Needs new dependency**: none

## Why

A horizontal scrollable list might not always signal that it's scrollable. Especially when the visible content just fits the view and no item is cut in half. Fading the edge hints users that there's more and they can scroll it.

The recovery chips, folder filters, equipment filters, progress metric pills, and both progress-photo strips have no edge fade. The active-workout exercise strip already has one and is the pattern to copy.

## Where

```dart
// lib/ui/today_screen.dart:424 — current
child: SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (var index = 0; index < entries.length; index++) ...[
        if (index > 0) const SizedBox(width: 8),
        _RecoveryChip(
          label: entries[index].key,
          pct: _recoveryPct(entries[index].value, now),
        ),
      ],
    ],
  ),
),
```

```dart
// lib/ui/routines_screen.dart:251 — current
SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (final folder in <String?>[null, ...folders]) ...[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: ChoiceChip(
            label: Text(folder ?? 'All'),
            selected: selectedFolder == folder,
            selectedColor: theme.colorScheme.primaryContainer,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) {
              Haptics.tap();
              setState(() => _selectedFolder = folder);
            },
          ),
        ),
        const SizedBox(width: 8),
      ],
    ],
  ),
),
```

```dart
// lib/ui/exercise_library_screen.dart:139 — current
SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
  child: Row(
    children: [
      for (final filter in <EquipmentType?>[
        null,
        EquipmentType.barbell,
        EquipmentType.dumbbell,
        EquipmentType.bodyweight,
        EquipmentType.machine,
        EquipmentType.cable,
      ]) ...[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: ChoiceChip(
            label: Text(
              filter == null ? 'All' : equipmentLabel(filter),
            ),
            selected: _equipmentFilter == filter,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (selected) {
              setState(
                () => _equipmentFilter = selected ? filter : null,
              );
            },
          ),
        ),
        const SizedBox(width: 8),
      ],
    ],
  ),
),
```

```dart
// lib/ui/progress_screen.dart:1011 — current
child: SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (
        var pillIndex = 0;
        pillIndex < _ProgressMetric.values.length;
        pillIndex++
      ) ...[
        if (pillIndex > 0) const SizedBox(width: 4),
        Semantics(
          button: true,
          selected: _ProgressMetric.values[pillIndex] == metric,
          label: _ProgressMetric.values[pillIndex].label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.tap();
              widget.onMetricChanged(
                _ProgressMetric.values[pillIndex],
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _ProgressMetric.values[pillIndex] == metric
                    ? scheme.secondary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _ProgressMetric.values[pillIndex].icon,
                    size: 14,
                    color:
                        _ProgressMetric.values[pillIndex] ==
                            metric
                        ? scheme.onSecondary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _ProgressMetric.values[pillIndex].shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color:
                          _ProgressMetric.values[pillIndex] ==
                              metric
                          ? scheme.onSecondary
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  ),
),
```

```dart
// lib/ui/history_screen.dart:816 — current
SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (var i = 0; i < sorted.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        GestureDetector(
          onTap: () =>
              _showPhoto(context, ref, sorted[i], directory),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(_joinPath(directory, sorted[i].fileName)),
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    color: scheme.surfaceContainer,
                    child: Text(
                      '—',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ],
    ],
  ),
),
```

```dart
// lib/ui/history_screen.dart:1342 — current
SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (var i = 0; i < widget.photos.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _pick(i),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: (i == _leftIndex || i == _rightIndex)
                  ? Border.all(color: scheme.primary, width: 2)
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Image.file(
                  File(
                    _joinPhotoPath(
                      widget.directory,
                      widget.photos[i].fileName,
                    ),
                  ),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        color: scheme.surfaceContainer,
                        child: Text(
                          '—',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  ),
),
```

## The fix

Add one reusable horizontal fade widget, then wrap each horizontal scrollable with it. The mask is alpha-only, so the same white gradient works in light and dark mode.

```dart
// new file — lib/ui/widgets/horizontal_edge_fade.dart
import 'package:flutter/material.dart';

/// Fades both horizontal edges so a scrollable row hints that more content
/// is available without adding a package or changing the row's layout.
class HorizontalEdgeFade extends StatelessWidget {
  const HorizontalEdgeFade({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: <double>[0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

Use it exactly like the existing active-workout strip uses `ShaderMask`:

```dart
// target pattern
HorizontalEdgeFade(
  child: SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    // existing padding and child stay unchanged
  ),
),
```

Apply that wrapper to all six locations above. Keep every existing child, padding, controller, and callback unchanged.

## Steps

1. Create `lib/ui/widgets/horizontal_edge_fade.dart` with the widget above.
2. In `lib/ui/today_screen.dart`, import the new widget and wrap `_RecoveryStrip`'s `SingleChildScrollView`.
3. In `lib/ui/routines_screen.dart`, import the new widget and wrap the folder-filter `SingleChildScrollView`.
4. In `lib/ui/exercise_library_screen.dart`, import the new widget and wrap the equipment-filter `SingleChildScrollView`.
5. In `lib/ui/progress_screen.dart`, import the new widget and wrap the metric-pill `SingleChildScrollView`.
6. In `lib/ui/history_screen.dart`, import the new widget and wrap both photo-strip `SingleChildScrollView`s.
7. Run `dart format lib/ui/widgets/horizontal_edge_fade.dart lib/ui/today_screen.dart lib/ui/routines_screen.dart lib/ui/exercise_library_screen.dart lib/ui/progress_screen.dart lib/ui/history_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "HorizontalEdgeFade(" lib/ui/today_screen.dart
```

→ 1

```text
grep -c "HorizontalEdgeFade(" lib/ui/routines_screen.dart
```

→ 1

```text
grep -c "HorizontalEdgeFade(" lib/ui/exercise_library_screen.dart
```

→ 1

```text
grep -c "HorizontalEdgeFade(" lib/ui/progress_screen.dart
```

→ 1

```text
grep -c "HorizontalEdgeFade(" lib/ui/history_screen.dart
```

→ 2

```text
grep -c "class HorizontalEdgeFade" lib/ui/widgets/horizontal_edge_fade.dart
```

→ 1

## Don't touch

- Do not change `ActiveWorkoutScreen`'s exercise strip; it already has a `ShaderMask` fade.
- Do not add fades to vertical lists.
- Do not change the content, spacing, selection logic, or padding inside the wrapped rows.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Horizontal strips now softly fade at both ends, so users can tell there is more content even when the row happens to fit. Open Today with several recovery chips, Routines with several folders, the exercise library filters, Progress metric pills, and the progress-photo strips to see the cue.
