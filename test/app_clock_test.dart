import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/domain/training_block.dart';
import 'package:overload/state/providers.dart';

void main() {
  testWidgets('calendar clock does not poll every minute', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final clock = container.listen(appClockProvider, (_, _) {});
    try {
      await tester.pump();
      final first = clock.read().value;
      expect(first, isNotNull);

      await tester.pump(const Duration(minutes: 1));
      expect(clock.read().value, first);
    } finally {
      clock.close();
      container.dispose();
      await tester.pump();
    }
  });

  test('next refresh is the earliest midnight, block or re-entry boundary', () {
    final now = DateTime(2026, 1, 8, 10, 30);
    final block = TrainingBlock(
      id: 1,
      name: 'Block 1',
      startedAt: DateTime(2026, 1, 1, 11),
      lengthWeeks: 6,
      deloadWeek: 6,
      rirRamp: const [3, 2, 2, 1, 1, 4],
    );
    expect(nextCalendarRefresh(now, block), DateTime(2026, 1, 8, 11));
    expect(
      nextCalendarRefresh(
        now,
        block,
        reentryBoundary: DateTime(2026, 1, 8, 10, 45),
      ),
      DateTime(2026, 1, 8, 10, 45),
    );

    final paused = TrainingBlock(
      id: 1,
      name: 'Block 1',
      startedAt: DateTime(2026, 1, 1, 11),
      lengthWeeks: 6,
      deloadWeek: 6,
      rirRamp: const [3, 2, 2, 1, 1, 4],
      pausedAt: DateTime(2026, 1, 2),
      pausedWeek: 1,
    );
    expect(nextCalendarRefresh(now, paused), DateTime(2026, 1, 9));
  });
}
