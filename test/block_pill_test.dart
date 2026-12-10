import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/training_block.dart';
import 'package:overload/ui/widgets/block_pill.dart';
import 'package:overload/core/phosphor_icons.dart';

const _normal = BlockContext(
  blockId: 1,
  week: 3,
  lengthWeeks: 6,
  deloadWeek: 6,
  targetRir: 2,
);

const _deload = BlockContext(
  blockId: 1,
  week: 6,
  lengthWeeks: 6,
  deloadWeek: 6,
  targetRir: 4,
);

const _paused = BlockContext(
  blockId: 1,
  week: 3,
  lengthWeeks: 6,
  deloadWeek: 6,
  targetRir: 2,
  isPaused: true,
);

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('null block renders nothing', (tester) async {
    await tester.pumpWidget(_wrap(const BlockPill(block: null)));

    expect(find.byIcon(PhosphorIconsRegular.calendarBlank), findsNothing);
    expect(find.textContaining('Week'), findsNothing);
  });

  testWidgets('normal pill shows block, week, and target RIR', (tester) async {
    await tester.pumpWidget(_wrap(const BlockPill(block: _normal)));

    expect(find.text('Block 1 · Week 3 of 6 · RIR 2'), findsOneWidget);
  });

  testWidgets('compact pill uses the short week format', (tester) async {
    await tester.pumpWidget(
      _wrap(const BlockPill(block: _normal, compact: true)),
    );

    expect(find.text('W3/6 · RIR 2'), findsOneWidget);
  });

  testWidgets('deload pill replaces the RIR label', (tester) async {
    await tester.pumpWidget(_wrap(const BlockPill(block: _deload)));

    expect(find.text('DELOAD · Week 6 of 6'), findsOneWidget);
  });

  testWidgets('paused pill replaces the normal label', (tester) async {
    await tester.pumpWidget(_wrap(const BlockPill(block: _paused)));

    expect(find.text('PAUSED · Week 3 of 6'), findsOneWidget);
  });

  test('withBlockReason replaces a stale block reason', () {
    const stored = AutoExplanation(
      headline: 'Hold',
      summary: 'The session landed within one rep of target.',
      reasons: [
        AutoReason(title: 'Block', detail: 'Week 2 of 6. Target RIR 1.'),
        AutoReason(title: 'Grade', detail: 'Hold.'),
      ],
    );

    final updated = withBlockReason(stored, _normal);

    expect(updated.headline, stored.headline);
    expect(updated.summary, stored.summary);
    expect(updated.reasons, hasLength(2));
    expect(updated.reasons.first.title, 'Block');
    expect(
      updated.reasons.first.detail,
      'Week 3 of 6. Target RIR 2. Deload in 3 weeks.',
    );
    expect(updated.reasons.last.title, 'Grade');
  });

  test('withBlockReason leaves a null block explanation untouched', () {
    const stored = AutoExplanation(headline: 'Hold', summary: 'Same target.');
    expect(identical(withBlockReason(stored, null), stored), isTrue);
  });
}
