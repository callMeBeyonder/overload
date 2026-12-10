import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/ui/widgets/bottom_insets.dart';

void main() {
  testWidgets('bottom control inset keeps a gesture-safe minimum', (
    tester,
  ) async {
    late double inset;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Builder(
          builder: (context) {
            inset = bottomControlInset(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(inset, 32);
  });

  testWidgets('bottom control inset respects system padding', (tester) async {
    late double inset;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(viewPadding: EdgeInsets.only(bottom: 48)),
        child: Builder(
          builder: (context) {
            inset = bottomControlInset(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(inset, 48);
  });
}
