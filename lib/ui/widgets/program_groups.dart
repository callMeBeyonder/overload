import '../../domain/models.dart';

/// One seeded program (Jeff Nippard or Fitness FAQ): its workout days.
///
/// Programs are encoded in routine names as `JN <Program> — <Day>` or
/// `FF <Program> — <Day>` (see the seed data). Anything without those
/// prefixes is a personal routine.
class ProgramGroup {
  const ProgramGroup({
    required this.name,
    required this.days,
    this.code = '',
    this.meta = '',
  });

  /// Full program name including the `JN ` prefix, e.g. `JN Upper/Lower`.
  final String name;

  /// Short chip label, e.g. `JN·UL`.
  final String code;

  /// Short descriptor shown under the program name.
  final String meta;

  final List<Routine> days;

  /// Display name without the `JN `/`FF ` prefix, e.g. `Upper/Lower`.
  String get displayName => name.startsWith('JN ') || name.startsWith('FF ')
      ? name.substring(3)
      : name;

  String get daysPerWeekLabel =>
      '${days.length} ${days.length == 1 ? 'day' : 'days'}/wk';
}

/// The day label of a grouped routine: everything after the first ` — `.
String programDayLabel(Routine routine) {
  final separator = routine.name.indexOf(' — ');
  if (separator < 0) return routine.name;
  return routine.name.substring(separator + 3);
}

/// Splits seeded program routines out of the flat routine list, preserving
/// order. Personal routines keep their order; programs appear in the order
/// their first day occurs.
({List<Routine> personal, List<ProgramGroup> programs}) groupRoutines(
  List<Routine> routines,
) {
  final personal = <Routine>[];
  final byProgram = <String, List<Routine>>{};
  final order = <String>[];
  for (final routine in routines) {
    final separator = routine.name.indexOf(' — ');
    final isProgramDay =
        (routine.name.startsWith('JN ') || routine.name.startsWith('FF ')) &&
        separator > 3;
    if (!isProgramDay) {
      personal.add(routine);
      continue;
    }
    final program = routine.name.substring(0, separator);
    if (!byProgram.containsKey(program)) {
      byProgram[program] = [];
      order.add(program);
    }
    byProgram[program]!.add(routine);
  }
  return (
    personal: personal,
    programs: [
      for (final name in order)
        ProgramGroup(
          name: name,
          days: byProgram[name]!,
          code: _programCode(name),
          meta: _programMeta(name),
        ),
    ],
  );
}

String _programCode(String program) => switch (program) {
  'JN Fundamentals' => 'JN·F',
  'JN Essentials' => 'JN·E',
  'JN Upper/Lower' => 'JN·UL',
  'JN Full Body 4x' => 'JN·FB4',
  'JN Min-Max' => 'JN·MM',
  'FF Full Body' => 'FF·FB',
  'FF Push/Pull/Legs' => 'FF·PPL',
  _ => 'JN',
};

String _programMeta(String program) => switch (program) {
  'JN Fundamentals' => 'Full Body split',
  'JN Essentials' => 'FB / Upper / Lower',
  'JN Upper/Lower' => 'Size & Strength',
  'JN Full Body 4x' => 'High Frequency',
  'JN Min-Max' => '2 hard sets/exercise',
  'FF Full Body' => 'Hybrid program',
  'FF Push/Pull/Legs' => 'Hybrid program',
  _ => '',
};
