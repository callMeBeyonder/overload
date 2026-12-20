import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/ui/widgets/exercise_animation.dart';

const _squat = Exercise(
  id: 1,
  name: 'Barbell Back Squat',
  equipment: EquipmentType.barbell,
  muscleGroup: 'Quads',
);

Widget _host(Widget child, {bool reduceMotion = false}) {
  return MaterialApp(
    builder: (context, materialChild) {
      if (!reduceMotion) return materialChild!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: materialChild!,
      );
    },
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('shows the figure and its cue for an exercise', (tester) async {
    await tester.pumpWidget(
      _host(const ExerciseAnimation(exercise: _squat, height: 150)),
    );

    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.textContaining('Sit the hips down'), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);

    // Repeating animation must not throw while ticking.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('preview follows the typed exercise name', (tester) async {
    await tester.pumpWidget(
      _host(
        ExerciseAnimation.preview(
          name: 'Barbell Row',
          equipment: EquipmentType.barbell,
          height: 150,
        ),
      ),
    );
    expect(find.textContaining('Pull the weight'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        ExerciseAnimation.preview(
          name: 'Dumbbell Curl',
          equipment: EquipmentType.dumbbell,
          height: 150,
        ),
      ),
    );
    expect(find.textContaining('Pin the upper arm'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tap pauses and resumes the loop', (tester) async {
    await tester.pumpWidget(
      _host(const ExerciseAnimation(exercise: _squat, height: 150)),
    );

    await tester.tap(find.byType(ExerciseAnimation));
    await tester.pump();
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);

    await tester.tap(find.byType(ExerciseAnimation));
    await tester.pump();
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tempo variants and Meadows Row animate through a full cycle', (
    tester,
  ) async {
    for (final name in [
      'Barbell Bench Press (1s Pause)',
      'Romanian Deadlift (4s Lowering)',
      'Meadows Row',
      'Pull-Up',
    ]) {
      await tester.pumpWidget(
        _host(
          ExerciseAnimation.preview(
            name: name,
            equipment: EquipmentType.barbell,
            height: 150,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump(const Duration(milliseconds: 1400));
      expect(tester.takeException(), isNull, reason: name);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion shows a static figure', (tester) async {
    await tester.pumpWidget(
      _host(
        const ExerciseAnimation(exercise: _squat, height: 150),
        reduceMotion: true,
      ),
    );
    expect(find.byType(CustomPaint), findsWidgets);
    // Static pose: pumping time must not error or require frames.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });
}
