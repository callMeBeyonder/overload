import 'models.dart';

/// How an exercise moves, for the animated figure shown in [ExerciseAnimation].
///
/// This is deliberately separate from progression profiling
/// (`exercise_profile.dart`): programming needs squat/press/pull patterns,
/// while a drawing needs the actual path of the limbs and the implement.
/// Classification is name-first (the same inference style the profile uses)
/// with a muscle-group fallback, so custom exercises get a sensible figure
/// without any editor plumbing.
enum ExerciseMotionKind {
  squat,
  hinge,
  hipThrust,
  legPress,
  lunge,
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  latPulldown,
  fly,
  curl,
  triceps,
  lateralRaise,
  shrug,
  dip,
  pushUp,
  calfRaise,
  legExtension,
  legCurl,
  legAbduction,
  crunch,
  hangingRaise,
  uprightRow,
  facePull,
  reverseFly,
  lyingLegRaise,
  nordicCurl,
  hyperextension,
  sissySquat,
  stepUp,
  singleLegSquat,
  pikePushUp,
  pullover,
  plank,
  deadBug,
  frontRaise,
  generic,
}

extension ExerciseMotionKindX on ExerciseMotionKind {
  /// Short pattern name for captions ("Hinge", "Horizontal push").
  String get label => switch (this) {
    ExerciseMotionKind.squat => 'Squat',
    ExerciseMotionKind.hinge => 'Hip hinge',
    ExerciseMotionKind.hipThrust => 'Hip thrust',
    ExerciseMotionKind.legPress => 'Leg press',
    ExerciseMotionKind.lunge => 'Lunge',
    ExerciseMotionKind.horizontalPush => 'Horizontal push',
    ExerciseMotionKind.verticalPush => 'Vertical press',
    ExerciseMotionKind.horizontalPull => 'Horizontal pull',
    ExerciseMotionKind.verticalPull => 'Vertical pull',
    ExerciseMotionKind.latPulldown => 'Lat pulldown',
    ExerciseMotionKind.fly => 'Fly',
    ExerciseMotionKind.curl => 'Curl',
    ExerciseMotionKind.triceps => 'Triceps extension',
    ExerciseMotionKind.lateralRaise => 'Lateral raise',
    ExerciseMotionKind.shrug => 'Shrug',
    ExerciseMotionKind.dip => 'Dip',
    ExerciseMotionKind.pushUp => 'Push-up',
    ExerciseMotionKind.calfRaise => 'Calf raise',
    ExerciseMotionKind.legExtension => 'Leg extension',
    ExerciseMotionKind.legCurl => 'Leg curl',
    ExerciseMotionKind.legAbduction => 'Hip abduction',
    ExerciseMotionKind.crunch => 'Crunch',
    ExerciseMotionKind.hangingRaise => 'Hanging leg raise',
    ExerciseMotionKind.uprightRow => 'Upright row',
    ExerciseMotionKind.facePull => 'Face pull',
    ExerciseMotionKind.reverseFly => 'Reverse fly',
    ExerciseMotionKind.lyingLegRaise => 'Lying leg raise',
    ExerciseMotionKind.nordicCurl => 'Nordic curl',
    ExerciseMotionKind.hyperextension => 'Hyperextension',
    ExerciseMotionKind.sissySquat => 'Sissy squat',
    ExerciseMotionKind.stepUp => 'Step-up',
    ExerciseMotionKind.singleLegSquat => 'Single-leg squat',
    ExerciseMotionKind.pikePushUp => 'Pike push-up',
    ExerciseMotionKind.pullover => 'Pullover',
    ExerciseMotionKind.plank => 'Plank',
    ExerciseMotionKind.deadBug => 'Dead bug',
    ExerciseMotionKind.frontRaise => 'Front raise',
    ExerciseMotionKind.generic => 'General movement',
  };

  /// One-line coaching cue shown under the animation.
  String get cue => switch (this) {
    ExerciseMotionKind.squat =>
      'Sit the hips down and back; knees track out over the toes.',
    ExerciseMotionKind.hinge =>
      'Push the hips back and hinge; keep the bar close to your legs.',
    ExerciseMotionKind.hipThrust =>
      'Brace, then drive the hips up until your torso is level.',
    ExerciseMotionKind.legPress =>
      'Press the platform away without locking the knees out hard.',
    ExerciseMotionKind.lunge =>
      'Step into a long stride; the front leg does the work.',
    ExerciseMotionKind.horizontalPush =>
      'Lower under control to the chest, then press straight up.',
    ExerciseMotionKind.verticalPush =>
      'Press from chin height to locked-out overhead.',
    ExerciseMotionKind.horizontalPull =>
      'Pull the weight to your torso; squeeze the shoulder blades.',
    ExerciseMotionKind.verticalPull =>
      'Hang tall, then pull your chin over the bar.',
    ExerciseMotionKind.latPulldown =>
      'Pull the bar to your upper chest, elbows down.',
    ExerciseMotionKind.fly =>
      'Open the arms wide, then bring the hands together in an arc.',
    ExerciseMotionKind.curl => 'Pin the upper arm; only the forearm rotates.',
    ExerciseMotionKind.triceps =>
      'Keep the elbows pinned and straighten the arms.',
    ExerciseMotionKind.lateralRaise =>
      'Float the arms out to shoulder height, slight elbow bend.',
    ExerciseMotionKind.shrug => 'Shrug straight up toward your ears.',
    ExerciseMotionKind.dip =>
      'Lower between the bars, then press yourself back up.',
    ExerciseMotionKind.pushUp =>
      'Body in one line; lower the chest, then press up.',
    ExerciseMotionKind.calfRaise =>
      'Rise onto the balls of your feet, pause at the top.',
    ExerciseMotionKind.legExtension =>
      'Straighten the knees against the pad, pause, lower slowly.',
    ExerciseMotionKind.legCurl =>
      'Curl the heels toward you and squeeze the hamstrings.',
    ExerciseMotionKind.legAbduction =>
      'Press the knees apart against the pads, squeeze the glutes.',
    ExerciseMotionKind.crunch =>
      'Curl the ribs toward the pelvis one vertebra at a time.',
    ExerciseMotionKind.hangingRaise =>
      'Lift the legs without swinging; ribs down.',
    ExerciseMotionKind.uprightRow =>
      'Pull the bar up to your chin, elbows leading.',
    ExerciseMotionKind.facePull =>
      'Pull the rope to your face; elbows flare wide.',
    ExerciseMotionKind.reverseFly =>
      'With your chest supported, open the arms wide.',
    ExerciseMotionKind.lyingLegRaise =>
      'Lift straight legs without bending the knees.',
    ExerciseMotionKind.nordicCurl =>
      'Lower slowly from the knees, body in one line.',
    ExerciseMotionKind.hyperextension =>
      'Extend the torso up from the hips, squeezing the glutes.',
    ExerciseMotionKind.sissySquat =>
      'Lean back as the knees bend; heels stay raised.',
    ExerciseMotionKind.stepUp =>
      'Step onto the box and stand tall through the top leg.',
    ExerciseMotionKind.singleLegSquat =>
      'One leg down, the other straight ahead; arms reach forward.',
    ExerciseMotionKind.pikePushUp =>
      'Hips high in a pike; lower your head between your arms.',
    ExerciseMotionKind.pullover =>
      'Arc the weight from over your chest to behind your head.',
    ExerciseMotionKind.plank => 'Elbows under shoulders; one braced line.',
    ExerciseMotionKind.deadBug => 'Extend opposite arm and leg, ribs down.',
    ExerciseMotionKind.frontRaise =>
      'Raise the weights in front to shoulder height.',
    ExerciseMotionKind.generic =>
      'Control the movement through the full range.',
  };

  bool get isSideView => switch (this) {
    ExerciseMotionKind.hinge ||
    ExerciseMotionKind.hipThrust ||
    ExerciseMotionKind.legPress ||
    ExerciseMotionKind.lunge ||
    ExerciseMotionKind.horizontalPush ||
    ExerciseMotionKind.horizontalPull ||
    ExerciseMotionKind.curl ||
    ExerciseMotionKind.pushUp ||
    ExerciseMotionKind.calfRaise ||
    ExerciseMotionKind.legExtension ||
    ExerciseMotionKind.legCurl ||
    ExerciseMotionKind.reverseFly ||
    ExerciseMotionKind.lyingLegRaise ||
    ExerciseMotionKind.nordicCurl ||
    ExerciseMotionKind.hyperextension ||
    ExerciseMotionKind.sissySquat ||
    ExerciseMotionKind.stepUp ||
    ExerciseMotionKind.singleLegSquat ||
    ExerciseMotionKind.pikePushUp ||
    ExerciseMotionKind.pullover ||
    ExerciseMotionKind.plank ||
    ExerciseMotionKind.deadBug ||
    ExerciseMotionKind.crunch => true,
    _ => false,
  };
}

/// Classifies an exercise into the motion [kind] used to draw it.
///
/// Name keywords win in a deliberate order (specific implements and
/// single-joint machines before the big compound patterns), then the
/// muscle group, then a neutral standing figure.
ExerciseMotionKind motionKindFor({
  required String name,
  EquipmentType equipment = EquipmentType.barbell,
  String muscleGroup = '',
  String? override,
}) {
  if (override != null) {
    for (final kind in ExerciseMotionKind.values) {
      if (kind.name == override) return kind;
    }
  }
  final lower = name.toLowerCase();
  bool has(String needle) => lower.contains(needle);
  bool hasAny(List<String> needles) => needles.any(has);
  final muscle = muscleGroup.toLowerCase();

  // Movements with no dedicated pose fall back to the closest figure that is
  // drawn, so a swing reads as a hinge instead of a standing mannequin.
  if (hasAny(['kettlebell swing', 'kb swing', 'swing'])) {
    return ExerciseMotionKind.hinge;
  }
  if (hasAny(['farmer', 'carry'])) return ExerciseMotionKind.shrug;
  if (has('wall sit')) return ExerciseMotionKind.squat;
  if (has('hollow')) return ExerciseMotionKind.crunch;
  if (has('bird dog') || has('bird-dog')) return ExerciseMotionKind.deadBug;
  if (has('sled')) return ExerciseMotionKind.lunge;
  if (has('box jump')) return ExerciseMotionKind.squat;
  if (hasAny(['turkish get-up', 'turkish get up', 'get-up', 'get up'])) {
    return ExerciseMotionKind.lunge;
  }
  if (hasAny(['muscle-up', 'muscle up'])) {
    return ExerciseMotionKind.verticalPull;
  }
  // Machines and single-joint movements first: their names often also
  // contain a compound keyword ("Leg Extension", "Hanging Knee Raise").
  if (has('hip thrust')) return ExerciseMotionKind.hipThrust;
  if (has('leg press')) return ExerciseMotionKind.legPress;
  if (has('leg extension')) return ExerciseMotionKind.legExtension;
  if (has('nordic')) return ExerciseMotionKind.nordicCurl;
  if (hasAny(['leg curl', 'hamstring curl'])) {
    return ExerciseMotionKind.legCurl;
  }
  if (has('calf')) return ExerciseMotionKind.calfRaise;
  if (has('plank')) return ExerciseMotionKind.plank;
  if (hasAny(['dead bug', 'deadbug'])) return ExerciseMotionKind.deadBug;
  // A lying leg raise is supine straight-leg work, not a hang or a crunch.
  if (has('lying') && has('leg raise')) {
    return ExerciseMotionKind.lyingLegRaise;
  }
  if (hasAny(['hanging', 'knee raise', 'leg raise'])) {
    return ExerciseMotionKind.hangingRaise;
  }
  if (hasAny(['crunch', 'sit-up', 'sit up'])) {
    return ExerciseMotionKind.crunch;
  }
  if (has('pullover')) return ExerciseMotionKind.pullover;
  if (hasAny(['pulldown', 'pull down'])) {
    return ExerciseMotionKind.latPulldown;
  }
  if (hasAny(['pull-up', 'pullup', 'chin-up', 'chinup'])) {
    return ExerciseMotionKind.verticalPull;
  }
  if (has('dip')) return ExerciseMotionKind.dip;
  if (hasAny(['vertical push-up', 'vertical pushup', 'pike'])) {
    return ExerciseMotionKind.pikePushUp;
  }
  if (hasAny(['push-up', 'pushup'])) return ExerciseMotionKind.pushUp;
  if (hasAny([
    'skull crusher',
    'french press',
    'jm press',
    'pressdown',
    'pushdown',
    'triceps extension',
    'kickback',
  ])) {
    return ExerciseMotionKind.triceps;
  }
  if (has('abduction')) return ExerciseMotionKind.legAbduction;
  if (hasAny(['step-up', 'step up'])) return ExerciseMotionKind.stepUp;
  if (hasAny(['single-leg', 'single leg', 'pistol'])) {
    return ExerciseMotionKind.singleLegSquat;
  }
  if (hasAny(['lunge', 'split squat', 'bulgarian'])) {
    return ExerciseMotionKind.lunge;
  }
  if (has('sissy')) return ExerciseMotionKind.sissySquat;
  if (hasAny(['squat'])) return ExerciseMotionKind.squat;
  if (hasAny(['hyperextension', 'back extension', 'hyper extension'])) {
    return ExerciseMotionKind.hyperextension;
  }
  if (hasAny(['deadlift', 'romanian', 'good morning', 'pull-through'])) {
    return ExerciseMotionKind.hinge;
  }
  if (has('shrug')) return ExerciseMotionKind.shrug;
  if (has('upright row')) return ExerciseMotionKind.uprightRow;
  if (has('face pull')) return ExerciseMotionKind.facePull;
  if (hasAny(['reverse fly', 'rear delt']) ||
      (has('reverse') && has('crossover'))) {
    return ExerciseMotionKind.reverseFly;
  }
  if (hasAny(['flye', 'fly', 'crossover'])) return ExerciseMotionKind.fly;
  if (hasAny([
    'overhead press',
    'shoulder press',
    'military press',
    'arnold press',
  ])) {
    return ExerciseMotionKind.verticalPush;
  }
  if (hasAny([
    'bench press',
    'chest press',
    'incline press',
    'smith press',
    'press',
  ])) {
    return ExerciseMotionKind.horizontalPush;
  }
  if (has('row')) return ExerciseMotionKind.horizontalPull;
  if (has('lateral raise')) return ExerciseMotionKind.lateralRaise;
  if (has('front raise')) return ExerciseMotionKind.frontRaise;
  if (has('raise')) return ExerciseMotionKind.lateralRaise;
  if (has('curl')) return ExerciseMotionKind.curl;
  if (has('extension')) {
    return (muscle.contains('tricep') || has('tricep'))
        ? ExerciseMotionKind.triceps
        : ExerciseMotionKind.hinge;
  }

  // No keyword matched: fall back to the body part being trained so a
  // custom exercise still gets a representative figure. Specific groups
  // are checked before generic ones ("Legs" last).
  if (muscle.contains('hamstring') || muscle.contains('glut')) {
    return ExerciseMotionKind.hinge;
  }
  if (muscle.contains('calf')) return ExerciseMotionKind.calfRaise;
  if (muscle.contains('chest')) {
    return equipment == EquipmentType.bodyweight
        ? ExerciseMotionKind.pushUp
        : ExerciseMotionKind.horizontalPush;
  }
  if (muscle.contains('shoulder') || muscle.contains('delt')) {
    return ExerciseMotionKind.verticalPush;
  }
  if (muscle.contains('back') || muscle.contains('lat')) {
    return ExerciseMotionKind.verticalPull;
  }
  if (muscle.contains('bicep')) return ExerciseMotionKind.curl;
  if (muscle.contains('tricep')) return ExerciseMotionKind.triceps;
  if (muscle.contains('trap')) return ExerciseMotionKind.shrug;
  if (muscle.contains('core') || muscle.contains('abs')) {
    return ExerciseMotionKind.crunch;
  }
  if (muscle.contains('quad') || muscle.contains('leg')) {
    return ExerciseMotionKind.squat;
  }
  return ExerciseMotionKind.generic;
}
