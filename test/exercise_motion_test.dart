import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/exercise_motion.dart';
import 'package:overload/domain/models.dart';

ExerciseMotionKind _kind(String name, {String muscleGroup = ''}) {
  return motionKindFor(
    name: name,
    equipment: EquipmentType.barbell,
    muscleGroup: muscleGroup,
  );
}

void main() {
  group('seeded exercise names classify to their movement', () {
    final cases = <String, ExerciseMotionKind>{
      'Barbell Back Squat': ExerciseMotionKind.squat,
      'Barbell Front Squat': ExerciseMotionKind.squat,
      'Goblet Squat': ExerciseMotionKind.squat,
      'Sissy Squat': ExerciseMotionKind.sissySquat,
      'Single-Leg Squat': ExerciseMotionKind.singleLegSquat,
      '45° Hyperextension': ExerciseMotionKind.hyperextension,
      'Back Extension': ExerciseMotionKind.hyperextension,
      'Barbell Romanian Deadlift': ExerciseMotionKind.hinge,
      'Romanian Deadlift (4s Lowering)': ExerciseMotionKind.hinge,
      'Barbell Deadlift': ExerciseMotionKind.hinge,
      'Barbell Good Morning': ExerciseMotionKind.hinge,
      'Cable Pull-Through': ExerciseMotionKind.hinge,
      'Barbell Hip Thrust': ExerciseMotionKind.hipThrust,
      'Leg Press': ExerciseMotionKind.legPress,
      'Dumbbell Bulgarian Split Squat': ExerciseMotionKind.lunge,
      'Dumbbell Walking Lunge': ExerciseMotionKind.lunge,
      'Barbell Lunge': ExerciseMotionKind.lunge,
      'Leg Extension': ExerciseMotionKind.legExtension,
      'Lying Leg Curl': ExerciseMotionKind.legCurl,
      'Seated Leg Curl': ExerciseMotionKind.legCurl,
      'Nordic Ham Curl': ExerciseMotionKind.nordicCurl,
      'Standing Calf Raise': ExerciseMotionKind.calfRaise,
      'Seated Calf Raise': ExerciseMotionKind.calfRaise,
      'Donkey Calf Raise': ExerciseMotionKind.calfRaise,
      'Barbell Bench Press': ExerciseMotionKind.horizontalPush,
      'Barbell Bench Press (1s Pause)': ExerciseMotionKind.horizontalPush,
      'Dumbbell Bench Press': ExerciseMotionKind.horizontalPush,
      'Incline Dumbbell Press (30°)': ExerciseMotionKind.horizontalPush,
      'Barbell Incline Press': ExerciseMotionKind.horizontalPush,
      'Incline Smith Machine Press': ExerciseMotionKind.horizontalPush,
      'Machine Chest Press': ExerciseMotionKind.horizontalPush,
      'Barbell Overhead Press': ExerciseMotionKind.verticalPush,
      'Dumbbell Overhead Press': ExerciseMotionKind.verticalPush,
      'Machine Shoulder Press': ExerciseMotionKind.verticalPush,
      'Dumbbell Arnold Press': ExerciseMotionKind.verticalPush,
      'Barbell Row': ExerciseMotionKind.horizontalPull,
      'Barbell Bent Over Row': ExerciseMotionKind.horizontalPull,
      'Chest-Supported T-Bar Row': ExerciseMotionKind.horizontalPull,
      'Cable Close-Grip Row': ExerciseMotionKind.horizontalPull,
      'Seated Face Pull': ExerciseMotionKind.facePull,
      'Dumbbell Row': ExerciseMotionKind.horizontalPull,
      'Meadows Row': ExerciseMotionKind.horizontalPull,
      'Chest-Supported Reverse Fly': ExerciseMotionKind.reverseFly,
      'Reverse Cable Crossover': ExerciseMotionKind.reverseFly,
      'Band Rear Delt Fly': ExerciseMotionKind.reverseFly,
      'Dumbbell Rear Delt Fly': ExerciseMotionKind.reverseFly,
      'Dumbbell Pullover': ExerciseMotionKind.pullover,
      'Band Pullover': ExerciseMotionKind.pullover,
      'Vertical Push-Up': ExerciseMotionKind.pikePushUp,
      'Bodyweight Row': ExerciseMotionKind.horizontalPull,
      'Pendlay Row': ExerciseMotionKind.horizontalPull,
      'Spider Curl': ExerciseMotionKind.curl,
      'Ring Pelican Curl': ExerciseMotionKind.curl,
      'Plank': ExerciseMotionKind.plank,
      'Dead Bug': ExerciseMotionKind.deadBug,
      'Dumbbell Front Raise': ExerciseMotionKind.frontRaise,
      'Larsen Bench Press': ExerciseMotionKind.horizontalPush,
      'Pull-Up': ExerciseMotionKind.verticalPull,
      'Chin-Up': ExerciseMotionKind.verticalPull,
      'Wide-Grip Pull-Up': ExerciseMotionKind.verticalPull,
      'Weighted Pull-Up': ExerciseMotionKind.verticalPull,
      'Lat Pulldown': ExerciseMotionKind.latPulldown,
      'Reverse-Grip Lat Pulldown': ExerciseMotionKind.latPulldown,
      'Machine Pulldown': ExerciseMotionKind.latPulldown,
      'Pronated Lat Pulldown': ExerciseMotionKind.latPulldown,
      'One-Arm Cable Pulldown': ExerciseMotionKind.latPulldown,
      'Dumbbell Fly': ExerciseMotionKind.fly,
      'Cable Flye': ExerciseMotionKind.fly,
      'Low-to-High Cable Flye': ExerciseMotionKind.fly,

      'Dumbbell Curl': ExerciseMotionKind.curl,
      'Hammer Curl': ExerciseMotionKind.curl,
      'Dumbbell Supinated Curl': ExerciseMotionKind.curl,
      'Cable EZ-Bar Curl': ExerciseMotionKind.curl,
      'EZ-Bar Curl': ExerciseMotionKind.curl,
      'Incline Dumbbell Preacher Curl': ExerciseMotionKind.curl,
      'Dumbbell Skull Crusher': ExerciseMotionKind.triceps,
      'Cable Triceps Pressdown': ExerciseMotionKind.triceps,
      'Overhead Dumbbell Triceps Extension': ExerciseMotionKind.triceps,
      'Dumbbell French Press': ExerciseMotionKind.triceps,
      'Smith Machine JM Press': ExerciseMotionKind.triceps,
      'Dumbbell Lateral Raise': ExerciseMotionKind.lateralRaise,
      'Lean-Away Dumbbell Lateral Raise': ExerciseMotionKind.lateralRaise,
      'Machine Lateral Raise': ExerciseMotionKind.lateralRaise,
      'Cable Rope Upright Row': ExerciseMotionKind.uprightRow,
      'Dumbbell Shrug': ExerciseMotionKind.shrug,
      'Barbell Shrug': ExerciseMotionKind.shrug,
      'Cable Shrug': ExerciseMotionKind.shrug,
      'Dip': ExerciseMotionKind.dip,
      'Assisted Dip': ExerciseMotionKind.dip,
      'Weighted Dip': ExerciseMotionKind.dip,
      'Push-Up': ExerciseMotionKind.pushUp,
      'Crunch': ExerciseMotionKind.crunch,
      'Plate-Weighted Crunch': ExerciseMotionKind.crunch,
      'Cable Crunch': ExerciseMotionKind.crunch,
      'Machine Crunch': ExerciseMotionKind.crunch,
      'Bicycle Crunch': ExerciseMotionKind.crunch,
      'Hanging Knee Raise': ExerciseMotionKind.hangingRaise,
      'Hanging Leg Raise': ExerciseMotionKind.hangingRaise,
      'Lying Leg Raise': ExerciseMotionKind.lyingLegRaise,
      'Dumbbell Tricep Kickback': ExerciseMotionKind.triceps,
      'Standing Plate Abduction': ExerciseMotionKind.legAbduction,
      'Machine Hip Abduction': ExerciseMotionKind.legAbduction,
      'Seated Hip Abduction': ExerciseMotionKind.legAbduction,
    };

    cases.forEach((name, expected) {
      test(name, () {
        expect(_kind(name), expected, reason: name);
        expect(expected.cue, isNotEmpty);
      });
    });
  });

  test('unknown names fall back to the muscle group', () {
    expect(
      _kind('Mystery Movement', muscleGroup: 'Quads'),
      ExerciseMotionKind.squat,
    );
    expect(
      _kind('Mystery Movement', muscleGroup: 'Biceps'),
      ExerciseMotionKind.curl,
    );
    expect(
      _kind('Mystery Movement', muscleGroup: 'Core'),
      ExerciseMotionKind.crunch,
    );
    expect(_kind('Mystery Movement'), ExerciseMotionKind.generic);
  });

  test('preference order: machines beat compound keywords', () {
    // "Leg Extension" also contains the isolation keyword pattern of other
    // classifiers; it must stay a leg extension, not a generic press.
    expect(_kind('Leg Extension'), ExerciseMotionKind.legExtension);
    // Split squat contains "squat" but is a lunge pattern.
    expect(_kind('Bulgarian Split Squat'), ExerciseMotionKind.lunge);
    // Pulldown contains "pull" family but is the seated movement.
    expect(_kind('Lat Pulldown'), ExerciseMotionKind.latPulldown);
    // A bare "extension" without tricep context is a hip hinge, not arms.
    expect(_kind('Hip Extension'), ExerciseMotionKind.hinge);
  });
}
