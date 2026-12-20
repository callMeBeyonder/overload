import 'package:intl/intl.dart';

import '../domain/equipment.dart';
import '../domain/models.dart';

/// Formats a weight without trailing zeros: 40.00 -> 40, 42.50 -> 42.5.
String formatWeight(double? weight) {
  if (weight == null) return '—';
  final fixed = weight.toStringAsFixed(2);
  if (fixed == '-0.00') return '0';
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatWeightWithUnit(double? weight) {
  if (weight == null) return '—';
  return '${formatWeight(weight)} kg';
}

String formatVolume(double volume) {
  final rounded = volume.roundToDouble();
  final text = NumberFormat.decimalPattern().format(rounded);
  return '$text kg';
}

String formatCompactNumber(num value) => NumberFormat.compact().format(value);

/// Full precision with thousands separators: 1120 -> "1,120".
String formatCount(num value) => NumberFormat.decimalPattern().format(value);

String formatClock(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

String formatDuration(Duration duration) {
  if (duration.inMilliseconds <= 0) return '—';
  final minutes = duration.inMinutes;
  if (minutes < 1) return '<1 min';
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return '${hours}h ${rest.toString().padLeft(2, '0')}m';
}

String formatDate(DateTime date) => DateFormat('EEE, d MMM yyyy').format(date);

String formatWeekdayDate(DateTime date) =>
    DateFormat('EEEE, d MMMM').format(date);

String formatTime(DateTime date) => DateFormat('HH:mm').format(date);

String formatDay(DateTime date) => DateFormat('d MMM').format(date);

String formatShortDate(DateTime date) => DateFormat('EEE, d MMM').format(date);

String formatMonth(DateTime date) => DateFormat('MMMM yyyy').format(date);

String relativeDay(DateTime date) {
  final now = DateTime.now();
  final todayUtc = DateTime.utc(now.year, now.month, now.day);
  final dayUtc = DateTime.utc(date.year, date.month, date.day);
  final difference = todayUtc.difference(dayUtc).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  if (difference > 1 && difference < 7) return '$difference days ago';
  return formatDay(date);
}

String setsRepsLabel(int sets, int repMin, int repMax) {
  if (repMin == repMax) return '$sets × $repMin';
  return '$sets × $repMin-$repMax';
}

String restLabel(int seconds) {
  if (seconds < 60) return '$seconds s';
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  if (rest == 0) return '$minutes min';
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

String equipmentLabel(EquipmentType equipment) {
  switch (equipment) {
    case EquipmentType.barbell:
      return 'Barbell';
    case EquipmentType.dumbbell:
      return 'Dumbbell';
    case EquipmentType.machine:
      return 'Machine';
    case EquipmentType.cable:
      return 'Cable';
    case EquipmentType.bodyweight:
      return 'Bodyweight';
  }
}

/// The unit shown next to a weight input.
String weightInputLabel(EquipmentType equipment) {
  switch (equipment) {
    case EquipmentType.barbell:
      return 'Plates (kg)';
    case EquipmentType.dumbbell:
      return 'Per hand (kg)';
    case EquipmentType.machine:
    case EquipmentType.cable:
      return 'Stack (kg)';
    case EquipmentType.bodyweight:
      return 'Added (kg)';
  }
}

String loadSummary(Exercise exercise, double? weight) {
  switch (exercise.equipment) {
    case EquipmentType.barbell:
      if (weight == null) return 'Set starting weight';
      if (weight <= 0) return 'Empty bar';
      return '${formatWeight(weight)} kg plates';
    case EquipmentType.dumbbell:
      if (weight == null) return 'Set starting weight';
      if (weight <= 0) return 'Bodyweight';
      return '${formatWeight(weight)} kg per hand';
    case EquipmentType.machine:
    case EquipmentType.cable:
      if (weight == null) return 'Set starting weight';
      return '${formatWeight(weight)} kg stack';
    case EquipmentType.bodyweight:
      final added = weight ?? 0;
      if (added <= 0) return 'Bodyweight';
      return 'Bodyweight + ${formatWeight(added)} kg';
  }
}

/// A compact description of the plates on one side of the bar, or null when
/// the weight is not achievable with the current inventory.
String? platesPerSideSummary(BarbellLoadLadder ladder, double? weight) {
  if (weight == null || weight <= 0) return null;
  final plates = ladder.platesFor(weight);
  if (plates == null) return null;
  if (plates.isEmpty) return 'no plates';
  return '${plates.map(formatWeight).join(' + ')} per side';
}

String formatWeightDelta(double weight) {
  final normalized = formatWeight(weight);
  final sign = weight > 0 ? '+' : '';
  return '$sign$normalized';
}
