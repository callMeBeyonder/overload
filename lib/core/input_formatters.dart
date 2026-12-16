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
