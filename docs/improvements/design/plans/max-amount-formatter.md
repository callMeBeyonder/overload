# Fix: Amount fields accept values they later reject

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/max-amount-formatter
- **Needs new dependency**: none

## Why

When a text field has an amount limit, letting the user type past it and then showing an error is needless friction. A field that simply never accepts more than the limit is better.

Dumbbell sizes are capped at 200 kg only after submission, and the plate calculator rejects values above 100000 kg after they are typed. Both fields should block over-limit edits as they happen while still allowing the field to be cleared.

## Where

```dart
// lib/ui/equipment_screen.dart:47 — current
Future<void> _addDumbbell() async {
  final raw = await promptText(
    context,
    title: 'Add dumbbell size',
    hintText: 'Weight in kg per hand',
    confirmLabel: 'Add',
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
  // ...
}
```

```dart
// lib/ui/widgets/common.dart:293 — current
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String hintText = 'Name',
  String confirmLabel = 'Save',
}) async {
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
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
      // ...
    ),
  );
  controller.dispose();
  return result;
}
```

```dart
// lib/ui/plate_calculator_screen.dart:37 — current
double? _parse() {
  final text = _weight.text.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || !value.isFinite || value < 0 || value > 100000) {
    return null;
  }
  return value;
}
```

```dart
// lib/ui/plate_calculator_screen.dart:80 — current
TextField(
  controller: _weight,
  autofocus: true,
  keyboardType: const TextInputType.numberWithOptions(
    decimal: true,
  ),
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
```

## The fix

Add the article's max-amount formatter once, adapted to accept both `.` and `,` decimals because this app already parses both. Empty text passes through; over-limit edits return the old value.

```dart
// new file — lib/core/input_formatters.dart
import 'package:flutter/services.dart';

/// Rejects edits that would put an amount above [maxAmount].
///
/// Empty text is allowed so the user can clear the field. Both `.` and `,`
/// are accepted as decimal separators, matching the app's existing parsers.
class MaxAmountInputFormatter extends TextInputFormatter {
  const MaxAmountInputFormatter(this.maxAmount);

  final double maxAmount;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    final normalized = newValue.text.replaceAll(',', '.');
    final value = double.tryParse(normalized);
    if (value == null) return oldValue;
    if (value > maxAmount) return oldValue;

    return newValue;
  }
}
```

Extend `promptText` with optional keyboard and formatter parameters, leaving every existing caller unchanged:

```dart
// target — lib/ui/widgets/common.dart
import 'package:flutter/services.dart';
import '../../core/input_formatters.dart';

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String hintText = 'Name',
  String confirmLabel = 'Save',
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
}) async {
  // ...
  content: TextField(
    controller: controller,
    autofocus: true,
    keyboardType: keyboardType,
    inputFormatters: inputFormatters,
    // existing properties unchanged
  ),
  // ...
}
```

Pass the dumbbell limit from `EquipmentScreen`:

```dart
// target — lib/ui/equipment_screen.dart
import 'package:flutter/services.dart';
import '../core/input_formatters.dart';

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
```

Keep the existing post-submit validation as defense in depth; it simply should no longer be reachable for over-limit input.

Add the same formatter to the plate calculator:

```dart
// target — lib/ui/plate_calculator_screen.dart
import 'package:flutter/services.dart';
import '../core/input_formatters.dart';

TextField(
  controller: _weight,
  autofocus: true,
  keyboardType: const TextInputType.numberWithOptions(
    decimal: true,
  ),
  inputFormatters: <TextInputFormatter>[
    FilteringTextInputFormatter.allow(RegExp(r'^\d+[.,]?\d{0,2}')),
    const MaxAmountInputFormatter(100000),
  ],
  // existing decoration unchanged
),
```

Keep `_parse` and the existing invalid state unchanged.

## Steps

1. Create `lib/core/input_formatters.dart` with `MaxAmountInputFormatter`.
2. In `lib/ui/widgets/common.dart`, import `flutter/services.dart` and the new formatter file; add optional `keyboardType` and `inputFormatters` parameters to `promptText` and pass them to its `TextField`.
3. In `lib/ui/equipment_screen.dart`, import `flutter/services.dart` and the new formatter file; pass the decimal keyboard, digit/decimal filter, and `MaxAmountInputFormatter(_maxDumbbellSize)` to `promptText`.
4. In `lib/ui/plate_calculator_screen.dart`, import `flutter/services.dart` and the new formatter file; add the digit/decimal filter and `MaxAmountInputFormatter(100000)` to the weight field.
5. Run `dart format lib/core/input_formatters.dart lib/ui/widgets/common.dart lib/ui/equipment_screen.dart lib/ui/plate_calculator_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "class MaxAmountInputFormatter" lib/core/input_formatters.dart
```

→ 1

```text
grep -c "MaxAmountInputFormatter(_maxDumbbellSize)" lib/ui/equipment_screen.dart
```

→ 1

```text
grep -c "MaxAmountInputFormatter(100000)" lib/ui/plate_calculator_screen.dart
```

→ 1

```text
grep -c "List<TextInputFormatter>? inputFormatters" lib/ui/widgets/common.dart
```

→ 1

## Don't touch

- Do not change routine-name, exercise-name, search, notes, or other non-amount fields.
- Do not remove the existing post-submit validation in `_addDumbbell` or `_parse`; they remain useful guards.
- Do not change the 200 kg dumbbell limit or the 100000 kg plate-calculator limit.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Amount fields now stop accepting over-limit values instead of waiting for submission to complain, and users can still clear the field to start over. Open Add dumbbell size and try typing above 200 kg, then open the plate calculator and try typing above 100000 kg; the previous valid value stays in place.
