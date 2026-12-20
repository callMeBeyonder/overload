import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/exercise_motion.dart';
import '../../domain/models.dart';

/// Animated thick-stick figure showing how an exercise moves.
///
/// The figure is drawn entirely in code ([CustomPainter]) from the
/// [ExerciseMotionKind] classified from the exercise name, so every seeded
/// and custom exercise gets a loop with zero media assets. One rep plays
/// forwards then backwards; tapping toggles pause. When the platform
/// requests reduced motion the figure holds a mid-rep pose instead.
class ExerciseAnimation extends StatefulWidget {
  const ExerciseAnimation({
    super.key,
    required this.exercise,
    this.height,
    this.showCue = true,
    this.tempoScale = 1,
  }) : _previewName = null,
       _previewEquipment = null,
       _previewMuscleGroup = null,
       _previewMotionOverride = null;

  /// Live preview (e.g. in the editor while typing a name).
  const ExerciseAnimation.preview({
    super.key,
    required String name,
    required EquipmentType equipment,
    String muscleGroup = '',
    String? motionOverride,
    this.height,
    this.showCue = true,
    this.tempoScale = 1,
  }) : exercise = null,
       _previewName = name,
       _previewEquipment = equipment,
       _previewMuscleGroup = muscleGroup,
       _previewMotionOverride = motionOverride;

  final Exercise? exercise;
  final String? _previewName;
  final EquipmentType? _previewEquipment;
  final String? _previewMuscleGroup;
  final String? _previewMotionOverride;
  final double? height;

  /// Playback speed multiplier for the rep loop (1 = the per-motion tempo).
  final double tempoScale;

  /// Whether to draw the one-line coaching cue under the figure. Callers
  /// that show the exercise's own notes hide the generic cue to avoid
  /// stacking two instruction texts.
  final bool showCue;

  @override
  State<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends State<ExerciseAnimation>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// One full rep cycle: controlled lowering (0→1), a brief pause at the
  /// turnaround when prescribed, then a crisper lift back (1→0).
  /// Widget tests that `pumpAndSettle` on screens showing this figure disable
  /// animations in their harness (see the affected test files).
  static const Duration _defaultCycle = Duration(milliseconds: 2800);

  late final AnimationController _controller;
  bool _playing = true;
  bool _started = false;
  bool _reduceMotion = false;
  bool _slowMotion = false;
  bool _resumeAfterScrub = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(vsync: this, duration: _defaultCycle);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_reduceMotion) return;
    if (state == AppLifecycleState.resumed) {
      if (_playing && !_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      // Stop ticking while the app is backgrounded; keep the pose.
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasReduced = _reduceMotion;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _controller.duration = _currentDuration;
    if (_reduceMotion) {
      if (!wasReduced) {
        _controller.stop();
        _controller.value = 0.5; // hold a mid-rep pose
        _playing = false;
      }
    } else if (!_started) {
      _started = true;
      _playing = true;
      _controller.repeat();
    } else if (wasReduced) {
      // Motion was re-allowed mid-session: resume looping.
      _playing = true;
      _controller.repeat();
    }
  }

  Duration get _currentDuration {
    final base = _cycleDurationFor(widget) * widget.tempoScale;
    return _slowMotion ? base * 4 : base;
  }

  @override
  void didUpdateWidget(covariant ExerciseAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tempoScale != widget.tempoScale) {
      _controller.duration = _currentDuration;
    }
    // A parent rebuild (timer tick, stepper tap) with the same exercise must
    // not re-run classification and variant matching.
    final sameSource =
        oldWidget.exercise?.id == widget.exercise?.id &&
        oldWidget._previewName == widget._previewName &&
        oldWidget._previewEquipment == widget._previewEquipment &&
        oldWidget._previewMuscleGroup == widget._previewMuscleGroup &&
        oldWidget._previewMotionOverride == widget._previewMotionOverride;
    if (sameSource) return;
    // Restart only when what is drawn actually changes — typing a name
    // character by character must not pin the figure at its start pose.
    if (_signatureFor(oldWidget) != _signatureFor(widget)) {
      _controller.duration = _currentDuration;
      if (!_reduceMotion) {
        _playing = true;
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_reduceMotion) return;
    if (_controller.isAnimating) {
      _controller.stop();
      setState(() => _playing = false);
    } else {
      setState(() => _playing = true);
      _controller.repeat();
    }
  }

  void _toggleSlowMotion() {
    if (_reduceMotion) return;
    setState(() => _slowMotion = !_slowMotion);
    _controller.duration = _currentDuration;
    if (_playing && !_reduceMotion) _controller.repeat();
  }

  void _scrubStart(DragStartDetails details) {
    if (_reduceMotion) return;
    _resumeAfterScrub = _controller.isAnimating;
    _controller.stop();
    if (_playing) setState(() => _playing = false);
  }

  void _scrubUpdate(DragUpdateDetails details) {
    if (_reduceMotion) return;
    final next = (_controller.value + details.delta.dx / 300).clamp(0.0, 1.0);
    _controller.value = next;
  }

  void _scrubEnd(DragEndDetails details) {
    if (_reduceMotion) return;
    // Leaving the figure paused after a scrub lets the user study the pose;
    // tapping plays it again. Resume automatically only for a tiny drag.
    if (_resumeAfterScrub && details.velocity.pixelsPerSecond.dx.abs() < 20) {
      setState(() => _playing = true);
      _controller.repeat();
    }
  }

  /// Per-motion cycle length: big compounds get a little more time, small
  /// isolation work stays snappy, tempo variants breathe slower.
  static Duration _cycleDurationFor(ExerciseAnimation widget) {
    final (kind, _, variants) = _signatureFor(widget);
    if (variants.pauseHold) return const Duration(milliseconds: 3300);
    if (variants.slowLowering) return const Duration(milliseconds: 3500);
    return switch (kind) {
      ExerciseMotionKind.plank ||
      ExerciseMotionKind.deadBug => const Duration(milliseconds: 3600),
      ExerciseMotionKind.squat ||
      ExerciseMotionKind.hinge ||
      ExerciseMotionKind.hipThrust ||
      ExerciseMotionKind.legPress ||
      ExerciseMotionKind.lunge ||
      ExerciseMotionKind.horizontalPush ||
      ExerciseMotionKind.verticalPush ||
      ExerciseMotionKind.horizontalPull ||
      ExerciseMotionKind.verticalPull ||
      ExerciseMotionKind.latPulldown ||
      ExerciseMotionKind.dip ||
      ExerciseMotionKind.pushUp ||
      ExerciseMotionKind.stepUp ||
      ExerciseMotionKind.singleLegSquat ||
      ExerciseMotionKind.pikePushUp => const Duration(milliseconds: 2950),
      ExerciseMotionKind.calfRaise ||
      ExerciseMotionKind.crunch ||
      ExerciseMotionKind.hangingRaise ||
      ExerciseMotionKind.lyingLegRaise => const Duration(milliseconds: 2350),
      _ => const Duration(milliseconds: 2600),
    };
  }

  static ({
    String name,
    EquipmentType equipment,
    String muscleGroup,
    String? motionOverride,
  })
  _sourceFor(ExerciseAnimation widget) {
    if (widget._previewName != null) {
      return (
        name: widget._previewName,
        equipment: widget._previewEquipment!,
        muscleGroup: widget._previewMuscleGroup ?? '',
        motionOverride: widget._previewMotionOverride,
      );
    }
    final exercise = widget.exercise!;
    return (
      name: exercise.name,
      equipment: exercise.equipment,
      muscleGroup: exercise.muscleGroup,
      motionOverride: exercise.motionOverride,
    );
  }

  ({
    String name,
    EquipmentType equipment,
    String muscleGroup,
    String? motionOverride,
  })
  get _source => _sourceFor(widget);

  static final RegExp _ringWord = RegExp(r'\brings?\b');

  static _Variants _variantsFor(
    ({
      String name,
      EquipmentType equipment,
      String muscleGroup,
      String? motionOverride,
    })
    source,
  ) {
    final lower = source.name.toLowerCase();
    return _Variants(
      incline: lower.contains('incline'),
      chestSupported:
          lower.contains('chest-supported') ||
          lower.contains('chest supported') ||
          lower.contains('t-bar') ||
          lower.contains('humble'),
      preacher: lower.contains('preacher'),
      seated: lower.contains('seated'),
      overheadTriceps:
          lower.contains('overhead') ||
          lower.contains('french') ||
          lower.contains('skull') ||
          (source.equipment == EquipmentType.dumbbell &&
              lower.contains('triceps extension')),
      straightLegs: lower.contains('leg raise') && !lower.contains('knee'),
      cable: source.equipment == EquipmentType.cable,
      frontRack: lower.contains('front squat'),
      bulgarian: lower.contains('bulgarian'),
      donkeyCalf: lower.contains('donkey'),
      arnold: lower.contains('arnold'),
      lyingTriceps: lower.contains('skull') || lower.contains('jm press'),
      kickback: lower.contains('kickback'),
      bicycle: lower.contains('bicycle'),
      kneelingCrunch:
          lower.contains('cable crunch') || lower.contains('kneeling'),
      machineCrunch:
          source.equipment == EquipmentType.machine && lower.contains('crunch'),
      oneArmSupported:
          lower.contains('one-arm') || lower.contains('dumbbell row'),
      seatedRow:
          (lower.contains('seated') ||
              (source.equipment == EquipmentType.cable &&
                  lower.contains('row'))) &&
          !lower.contains('t-bar'),
      invertedRow:
          lower.contains('inverted') || lower.contains('bodyweight row'),
      pendlay: lower.contains('pendlay'),
      kelso: lower.contains('kelso'),
      spiderCurl: lower.contains('spider'),
      inclineCurl: lower.contains('incline') && lower.contains('curl'),
      ringCurl: _ringWord.hasMatch(lower),
      pelicanCurl: lower.contains('pelican'),
      bodyweightExtension:
          lower.contains('bodyweight') && lower.contains('extension'),
      oneArmPulldown: lower.contains('one-arm'),
      wideGrip: lower.contains('wide'),
      goodMorning: lower.contains('good morning'),
      seatedDeadlift: lower.contains('seated') && lower.contains('deadlift'),
      pullThrough: lower.contains('pull-through'),
      standingAbduction:
          lower.contains('standing') && lower.contains('abduction'),
      bandPullover: lower.contains('band') && lower.contains('pullover'),
      luRaise: lower.contains('lu lateral') || lower.startsWith('lu '),
      lowToHigh: lower.contains('low-to-high'),
      larsen: lower.contains('larsen'),
      pauseHold: lower.contains('pause'),
      slowLowering: lower.contains('lowering'),
      closeGrip: lower.contains('close-grip') || lower.contains('close grip'),
      leanAway: lower.contains('lean-away') || lower.contains('lean away'),
      neutralGrip:
          lower.contains('neutral-grip') || lower.contains('neutral grip'),
      weighted: lower.contains('weighted'),
      assistedDip: lower.contains('assisted dip'),
      hammerCurl: lower.contains('hammer curl'),
      supinatedCurl: lower.contains('supinated'),
      bracedCurl: lower.contains('braced'),
      frontCurl:
          lower.contains('ez-bar curl') || lower.contains('barbell curl'),
      ringFly: _ringWord.hasMatch(lower) && lower.contains('fly'),
      bandHamstring: lower.contains('band') && lower.contains('hamstring'),
      bandLegExtension:
          lower.contains('band') && lower.contains('leg extension'),
      bandLateral: lower.contains('band') && lower.contains('lateral'),
      plateCrunch: lower.contains('plate') && lower.contains('crunch'),
      highCableLateral:
          lower.contains('high cable') && lower.contains('lateral'),
      smithFrame:
          source.equipment == EquipmentType.machine && lower.contains('smith'),
      tBarRow: lower.contains('t-bar'),
      reverseGrip: lower.contains('reverse-grip'),
      concentrationCurl: lower.contains('concentration'),
      fortyFiveHyperextension:
          lower.contains('45') && lower.contains('hyperextension'),
      meadows: lower.contains('meadows'),
    );
  }

  static (ExerciseMotionKind, EquipmentType, _Variants) _signatureFor(
    ExerciseAnimation widget,
  ) {
    final source = _sourceFor(widget);
    return (
      motionKindFor(
        name: source.name,
        equipment: source.equipment,
        muscleGroup: source.muscleGroup,
        override: source.motionOverride,
      ),
      source.equipment,
      _variantsFor(source),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final source = _source;
    final name = source.name.trim().isEmpty ? 'Exercise' : source.name.trim();
    final kind = motionKindFor(
      name: source.name,
      equipment: source.equipment,
      muscleGroup: source.muscleGroup,
      override: source.motionOverride,
    );
    final variants = _variantsFor(source);
    final palette = _FigurePalette.of(theme);
    assert(widget.height == null || widget.height! > 0);
    // A caller-supplied height caps the stage (centered); otherwise the
    // stage fills the available width at its natural aspect ratio.
    final stageWidth = widget.height == null
        ? null
        : widget.height! * (340 / 230);
    final stage = AspectRatio(
      aspectRatio: 340 / 230,
      child: AnimatedSwitcher(
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: RepaintBoundary(
          key: ValueKey(
            '${kind.name}-${source.equipment.name}-${variants.hashCode}',
          ),
          child: CustomPaint(
            painter: _ExerciseMotionPainter(
              kind: kind,
              equipment: source.equipment,
              variants: variants,
              palette: palette,
              animation: _controller,
              reduceMotion: _reduceMotion,
              blueprint: !_playing || _reduceMotion,
              targetLabel: source.muscleGroup,
              slowMotion: _slowMotion,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    return Semantics(
      label:
          'Animation of $name (${kind.isSideView ? 'side' : 'front'} view): '
          '${kind.cue}'
          '${_reduceMotion ? '' : (_playing ? ' Tap to pause.' : ' Tap to play.')}',
      button: !_reduceMotion,
      onTap: _reduceMotion ? null : _toggle,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _reduceMotion ? null : _toggle,
          onLongPress: _reduceMotion ? null : _toggleSlowMotion,
          onHorizontalDragStart: _reduceMotion ? null : _scrubStart,
          onHorizontalDragUpdate: _reduceMotion ? null : _scrubUpdate,
          onHorizontalDragEnd: _reduceMotion ? null : _scrubEnd,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (stageWidth == null)
                  stage
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth.isFinite
                          ? math.min(stageWidth, constraints.maxWidth)
                          : stageWidth;
                      return Center(
                        child: SizedBox(width: width, child: stage),
                      );
                    },
                  ),
                if (widget.showCue)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                    child: Row(
                      children: [
                        if (!_reduceMotion) ...[
                          AnimatedScale(
                            scale: _playing ? 1 : 0.88,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            child: Icon(
                              _playing
                                  ? Icons.pause_circle_outline
                                  : Icons.play_circle_outline,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            kind.cue,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (_slowMotion && !_reduceMotion) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '0.25×',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Name-derived drawing variants that do not change the motion kind.
class _Variants {
  const _Variants({
    this.incline = false,
    this.chestSupported = false,
    this.preacher = false,
    this.seated = false,
    this.overheadTriceps = false,
    this.straightLegs = false,
    this.cable = false,
    this.frontRack = false,
    this.bulgarian = false,
    this.donkeyCalf = false,
    this.arnold = false,
    this.lyingTriceps = false,
    this.kickback = false,
    this.bicycle = false,
    this.kneelingCrunch = false,
    this.machineCrunch = false,
    this.oneArmSupported = false,
    this.seatedRow = false,
    this.invertedRow = false,
    this.pendlay = false,
    this.kelso = false,
    this.spiderCurl = false,
    this.inclineCurl = false,
    this.ringCurl = false,
    this.pelicanCurl = false,
    this.bodyweightExtension = false,
    this.oneArmPulldown = false,
    this.wideGrip = false,
    this.goodMorning = false,
    this.seatedDeadlift = false,
    this.pullThrough = false,
    this.standingAbduction = false,
    this.bandPullover = false,
    this.luRaise = false,
    this.lowToHigh = false,
    this.larsen = false,
    this.pauseHold = false,
    this.slowLowering = false,
    this.closeGrip = false,
    this.leanAway = false,
    this.neutralGrip = false,
    this.weighted = false,
    this.assistedDip = false,
    this.hammerCurl = false,
    this.supinatedCurl = false,
    this.bracedCurl = false,
    this.frontCurl = false,
    this.ringFly = false,
    this.bandHamstring = false,
    this.bandLegExtension = false,
    this.bandLateral = false,
    this.plateCrunch = false,
    this.highCableLateral = false,
    this.smithFrame = false,
    this.tBarRow = false,
    this.reverseGrip = false,
    this.concentrationCurl = false,
    this.fortyFiveHyperextension = false,
    this.meadows = false,
  });

  final bool incline;
  final bool chestSupported;
  final bool preacher;
  final bool seated;
  final bool overheadTriceps;
  final bool straightLegs;
  final bool cable;
  final bool frontRack;
  final bool bulgarian;
  final bool donkeyCalf;
  final bool arnold;
  final bool lyingTriceps;
  final bool kickback;
  final bool bicycle;
  final bool kneelingCrunch;
  final bool machineCrunch;
  final bool oneArmSupported;
  final bool seatedRow;
  final bool invertedRow;
  final bool pendlay;
  final bool kelso;
  final bool spiderCurl;
  final bool inclineCurl;
  final bool ringCurl;
  final bool pelicanCurl;
  final bool bodyweightExtension;
  final bool oneArmPulldown;
  final bool wideGrip;
  final bool goodMorning;
  final bool seatedDeadlift;
  final bool pullThrough;
  final bool standingAbduction;
  final bool bandPullover;
  final bool luRaise;
  final bool lowToHigh;
  final bool larsen;
  final bool pauseHold;
  final bool slowLowering;
  final bool closeGrip;
  final bool leanAway;
  final bool neutralGrip;
  final bool weighted;
  final bool assistedDip;
  final bool hammerCurl;
  final bool supinatedCurl;
  final bool bracedCurl;
  final bool frontCurl;
  final bool ringFly;
  final bool bandHamstring;
  final bool bandLegExtension;
  final bool bandLateral;
  final bool plateCrunch;
  final bool highCableLateral;
  final bool smithFrame;
  final bool tBarRow;
  final bool reverseGrip;
  final bool concentrationCurl;
  final bool fortyFiveHyperextension;
  final bool meadows;

  @override
  bool operator ==(Object other) =>
      other is _Variants &&
      other.incline == incline &&
      other.chestSupported == chestSupported &&
      other.preacher == preacher &&
      other.seated == seated &&
      other.overheadTriceps == overheadTriceps &&
      other.straightLegs == straightLegs &&
      other.cable == cable &&
      other.frontRack == frontRack &&
      other.bulgarian == bulgarian &&
      other.donkeyCalf == donkeyCalf &&
      other.arnold == arnold &&
      other.lyingTriceps == lyingTriceps &&
      other.kickback == kickback &&
      other.bicycle == bicycle &&
      other.kneelingCrunch == kneelingCrunch &&
      other.machineCrunch == machineCrunch &&
      other.oneArmSupported == oneArmSupported &&
      other.seatedRow == seatedRow &&
      other.invertedRow == invertedRow &&
      other.pendlay == pendlay &&
      other.kelso == kelso &&
      other.spiderCurl == spiderCurl &&
      other.inclineCurl == inclineCurl &&
      other.ringCurl == ringCurl &&
      other.pelicanCurl == pelicanCurl &&
      other.bodyweightExtension == bodyweightExtension &&
      other.oneArmPulldown == oneArmPulldown &&
      other.wideGrip == wideGrip &&
      other.goodMorning == goodMorning &&
      other.seatedDeadlift == seatedDeadlift &&
      other.pullThrough == pullThrough &&
      other.standingAbduction == standingAbduction &&
      other.bandPullover == bandPullover &&
      other.luRaise == luRaise &&
      other.lowToHigh == lowToHigh &&
      other.larsen == larsen &&
      other.pauseHold == pauseHold &&
      other.slowLowering == slowLowering &&
      other.closeGrip == closeGrip &&
      other.leanAway == leanAway &&
      other.neutralGrip == neutralGrip &&
      other.weighted == weighted &&
      other.assistedDip == assistedDip &&
      other.hammerCurl == hammerCurl &&
      other.supinatedCurl == supinatedCurl &&
      other.bracedCurl == bracedCurl &&
      other.frontCurl == frontCurl &&
      other.ringFly == ringFly &&
      other.bandHamstring == bandHamstring &&
      other.bandLegExtension == bandLegExtension &&
      other.bandLateral == bandLateral &&
      other.plateCrunch == plateCrunch &&
      other.highCableLateral == highCableLateral &&
      other.smithFrame == smithFrame &&
      other.tBarRow == tBarRow &&
      other.reverseGrip == reverseGrip &&
      other.concentrationCurl == concentrationCurl &&
      other.fortyFiveHyperextension == fortyFiveHyperextension &&
      other.meadows == meadows;

  @override
  int get hashCode => Object.hashAll([
    incline,
    chestSupported,
    preacher,
    seated,
    overheadTriceps,
    straightLegs,
    cable,
    frontRack,
    bulgarian,
    donkeyCalf,
    arnold,
    lyingTriceps,
    kickback,
    bicycle,
    kneelingCrunch,
    machineCrunch,
    oneArmSupported,
    seatedRow,
    invertedRow,
    pendlay,
    kelso,
    spiderCurl,
    inclineCurl,
    ringCurl,
    pelicanCurl,
    bodyweightExtension,
    oneArmPulldown,
    wideGrip,
    goodMorning,
    seatedDeadlift,
    pullThrough,
    standingAbduction,
    bandPullover,
    luRaise,
    lowToHigh,
    larsen,
    pauseHold,
    slowLowering,
    closeGrip,
    leanAway,
    neutralGrip,
    weighted,
    assistedDip,
    hammerCurl,
    supinatedCurl,
    bracedCurl,
    frontCurl,
    ringFly,
    bandHamstring,
    bandLegExtension,
    bandLateral,
    plateCrunch,
    highCableLateral,
    smithFrame,
    tBarRow,
    reverseGrip,
    concentrationCurl,
    fortyFiveHyperextension,
    meadows,
  ]);
}

class _FigurePalette {
  const _FigurePalette({
    required this.body,
    required this.ghost,
    required this.shirt,
    required this.shorts,
    required this.hair,
    required this.shoe,
    required this.equipment,
    required this.bench,
    required this.line,
    required this.primary,
    required this.stretch,
    required this.shadow,
    required this.plateRed,
    required this.plateBlue,
    required this.plateGreen,
  });

  factory _FigurePalette.of(ThemeData theme) {
    final scheme = theme.colorScheme;
    // Two-tone athletic figure: bright limbs, a cooler shirt, dark shorts,
    // hair cap, dark shoes with a signal-orange sole. Equipment stays muted
    // except for the plate colours borrowed from the plate calculator.
    if (theme.brightness == Brightness.dark) {
      const body = Color(0xFFF3F5F8);
      return _FigurePalette(
        body: body,
        ghost: body.withValues(alpha: 0.3),
        shirt: const Color(0xFFD6DFEC),
        shorts: const Color(0xFF66738A),
        hair: const Color(0xFF9BA7BC),
        shoe: const Color(0xFFB8C3D4),
        equipment: const Color(0xFF9BA7BC),
        bench: const Color(0xFF46536B),
        line: scheme.outlineVariant,
        primary: scheme.primary,
        stretch: scheme.tertiary,
        shadow: const Color(0x47000000),
        plateRed: const Color(0xFFE24A4A),
        plateBlue: const Color(0xFF3E7BFA),
        plateGreen: const Color(0xFF2FA36B),
      );
    }
    const body = Color(0xFF0D1015);
    return _FigurePalette(
      body: body,
      ghost: body.withValues(alpha: 0.28),
      shirt: const Color(0xFF2B303B),
      shorts: const Color(0xFF5A6270),
      hair: const Color(0xFF3A404C),
      shoe: const Color(0xFF1B1E25),
      equipment: const Color(0xFF5A6270),
      bench: const Color(0xFF8A93A3),
      line: scheme.outlineVariant,
      primary: scheme.primary,
      stretch: scheme.tertiary,
      shadow: const Color(0x1F000000),
      plateRed: const Color(0xFFD64545),
      plateBlue: const Color(0xFF3569D6),
      plateGreen: const Color(0xFF2A8C5C),
    );
  }

  /// Faded copy used for motion trails and blueprint poses. [strength] scales
  /// the whole ghost from invisible (0) to the normal faint frame (1).
  _FigurePalette ghostFrame({double strength = 1}) {
    final s = strength.clamp(0.0, 1.0).toDouble();
    Color fade(Color color, double alpha) =>
        color.withValues(alpha: (alpha * s).clamp(0.0, 1.0).toDouble());
    return _FigurePalette(
      body: fade(body, 0.16),
      ghost: fade(body, 0.06),
      shirt: fade(shirt, 0.16),
      shorts: fade(shorts, 0.16),
      hair: fade(hair, 0.16),
      shoe: fade(shoe, 0.16),
      equipment: fade(equipment, 0.16),
      bench: fade(bench, 0.06),
      line: fade(line, 0),
      primary: fade(primary, 0.16),
      stretch: fade(stretch, 0.16),
      shadow: fade(shadow, 0),
      plateRed: fade(plateRed, 0.16),
      plateBlue: fade(plateBlue, 0.16),
      plateGreen: fade(plateGreen, 0.16),
    );
  }

  final Color body;
  final Color ghost;
  final Color shirt;
  final Color shorts;
  final Color hair;
  final Color shoe;
  final Color equipment;
  final Color bench;
  final Color line;
  final Color primary;
  final Color stretch;
  final Color shadow;
  final Color plateRed;
  final Color plateBlue;
  final Color plateGreen;

  @override
  bool operator ==(Object other) =>
      other is _FigurePalette &&
      other.body == body &&
      other.ghost == ghost &&
      other.shirt == shirt &&
      other.shorts == shorts &&
      other.hair == hair &&
      other.shoe == shoe &&
      other.equipment == equipment &&
      other.bench == bench &&
      other.line == line &&
      other.primary == primary &&
      other.stretch == stretch &&
      other.shadow == shadow &&
      other.plateRed == plateRed &&
      other.plateBlue == plateBlue &&
      other.plateGreen == plateGreen;

  @override
  int get hashCode => Object.hashAll([
    body,
    ghost,
    shirt,
    shorts,
    hair,
    shoe,
    equipment,
    bench,
    line,
    primary,
    stretch,
    shadow,
    plateRed,
    plateBlue,
    plateGreen,
  ]);
}

enum _TempoPhase { lower, rest, lift }

class _Camera {
  const _Camera({required this.centerX, required this.scale});

  final double centerX;
  final double scale;
}

/// Dry-run canvas that tracks the union of everything a pose draws, used to
/// compute the auto-framing camera once per motion signature.
class _BoundsCanvas implements Canvas {
  Rect? _bounds;
  Rect? get bounds => _bounds;
  final List<Matrix4> _stack = <Matrix4>[];
  Matrix4 _transform = Matrix4.identity();

  void _add(Rect rect) {
    final corners = [
      MatrixUtils.transformPoint(_transform, rect.topLeft),
      MatrixUtils.transformPoint(_transform, rect.topRight),
      MatrixUtils.transformPoint(_transform, rect.bottomLeft),
      MatrixUtils.transformPoint(_transform, rect.bottomRight),
    ];
    var minX = corners.first.dx;
    var maxX = corners.first.dx;
    var minY = corners.first.dy;
    var maxY = corners.first.dy;
    for (final point in corners.skip(1)) {
      minX = math.min(minX, point.dx);
      maxX = math.max(maxX, point.dx);
      minY = math.min(minY, point.dy);
      maxY = math.max(maxY, point.dy);
    }
    final next = Rect.fromLTRB(minX, minY, maxX, maxY);
    _bounds = _bounds == null ? next : _bounds!.expandToInclude(next);
  }

  void _addPoint(Offset point) {
    final transformed = MatrixUtils.transformPoint(_transform, point);
    final next = Rect.fromPoints(transformed, transformed);
    _bounds = _bounds == null ? next : _bounds!.expandToInclude(next);
  }

  @override
  void save() => _stack.add(_transform.clone());

  @override
  void restore() {
    if (_stack.isNotEmpty) _transform = _stack.removeLast();
  }

  @override
  void translate(double dx, double dy) {
    _transform.multiply(Matrix4.translationValues(dx, dy, 0));
  }

  @override
  void scale(double sx, [double? sy]) {
    _transform.multiply(Matrix4.diagonal3Values(sx, sy ?? sx, 1));
  }

  @override
  void rotate(double radians) {
    _transform.multiply(Matrix4.rotationZ(radians));
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    _addPoint(p1);
    _addPoint(p2);
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    _add(Rect.fromCircle(center: c, radius: radius));
  }

  @override
  void drawRect(Rect rect, Paint paint) => _add(rect);

  @override
  void drawRRect(RRect rrect, Paint paint) => _add(rrect.outerRect);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Tempo mapping shared by the widget, the painter and the phase bar.
class _Tempo {
  const _Tempo._();

  static ({double lower, double bottomHold, double lift, double topHold})
  splits(_Variants variants) {
    final pause = variants.pauseHold;
    final lower = variants.slowLowering ? 0.62 : (pause ? 0.38 : 0.54);
    final bottomHold = pause ? 0.10 : 0.0;
    final topHold = pause ? 0.10 : 0.0;
    final lift = 1.0 - lower - bottomHold - topHold;
    return (lower: lower, bottomHold: bottomHold, lift: lift, topHold: topHold);
  }

  /// Normalized cycle phase (0..1) -> rep pose (0 = start, 1 = end).
  static double poseAt(double v, _Variants variants) {
    final s = splits(variants);
    if (v <= s.lower) {
      final x = (v / s.lower).clamp(0.0, 1.0);
      // Controlled eccentric: smooth acceleration into a soft turnaround.
      return const Cubic(0.42, 0.0, 0.58, 1.0).transform(x);
    }
    if (v <= s.lower + s.bottomHold) return 1.0;
    if (v <= s.lower + s.bottomHold + s.lift) {
      final x = ((v - s.lower - s.bottomHold) / s.lift).clamp(0.0, 1.0);
      // Two-stage concentric: slow break from the bottom, faster middle,
      // deceleration into lockout (sticking-point feel).
      final breakX = const Cubic(
        0.25,
        0.0,
        0.45,
        0.6,
      ).transform((x / 0.38).clamp(0.0, 1.0));
      final drive = const Cubic(0.15, 0.75, 0.25, 1.0).transform(x);
      final eased = x < 0.38 ? breakX * 0.42 : 0.42 + drive * 0.58;
      return 1.0 - eased.clamp(0.0, 1.0);
    }
    return 0.0;
  }

  /// How hard the target muscle is contracting at this cycle phase: peaks
  /// during the concentric lift, rests near zero during the lowering.
  static double contraction(double phase, _Variants variants) {
    final s = splits(variants);
    final v = phase.clamp(0.0, 1.0).toDouble();
    final liftStart = s.lower + s.bottomHold;
    if (v > liftStart && v < liftStart + s.lift) {
      final x = (v - liftStart) / s.lift;
      return math.sin(x * math.pi).clamp(0.0, 1.0);
    }
    if (v <= s.lower && s.lower > 0) {
      // Slight stretch signal while lengthening under load.
      return -0.35 * math.sin((v / s.lower) * math.pi);
    }
    return 0.0;
  }
}

class _ExerciseMotionPainter extends CustomPainter {
  _ExerciseMotionPainter({
    required this.kind,
    required this.equipment,
    required this.variants,
    required this.animation,
    required this.reduceMotion,
    required this.blueprint,
    required this.targetLabel,
    required this.slowMotion,
    required _FigurePalette palette,
  }) : _basePalette = palette,
       _palette = palette,
       super(repaint: animation);

  final ExerciseMotionKind kind;
  final EquipmentType equipment;
  final _Variants variants;
  final Animation<double> animation;
  final bool reduceMotion;
  final bool blueprint;
  final String targetLabel;
  final bool slowMotion;
  final _FigurePalette _basePalette;
  _FigurePalette _palette;
  _FigurePalette get palette => _palette;

  late Canvas _c;
  static const double _w = 340;
  static const double _h = 230;
  static const double _floorY = 204;
  static final Map<String, _Camera> _cameraCache = <String, _Camera>{};
  static final Map<String, Shader> _glowCache = <String, Shader>{};
  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  double _p = 0;
  double get p => _p;
  double _phase = 0;
  double _lerp(double a, double b, double x) => a + (b - a) * x;
  Offset _lp(Offset a, Offset b, double x) => Offset.lerp(a, b, x)!;
  Offset _pt(double x, double y) => Offset(x, y);

  double _liftForKind() => switch (kind) {
    ExerciseMotionKind.crunch => -16.0,
    ExerciseMotionKind.deadBug => -20.0,
    ExerciseMotionKind.lyingLegRaise => -18.0,
    ExerciseMotionKind.plank => -12.0,
    ExerciseMotionKind.nordicCurl => -8.0,
    ExerciseMotionKind.hyperextension => -10.0,
    ExerciseMotionKind.legCurl => variants.seated ? 0.0 : -12.0,
    ExerciseMotionKind.pullover => variants.bandPullover ? 0.0 : -12.0,
    ExerciseMotionKind.hipThrust => -4.0,
    _ => 0.0,
  };

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _phase = reduceMotion ? 0.5 : animation.value.clamp(0.0, 1.0).toDouble();
    _p = _Tempo.poseAt(_phase, variants);
    _palette = _basePalette;
    canvas.save();
    // Uniform scale + centering so tight constraints can never distort
    // stroke widths into ellipses.
    final scale = math.min(size.width / _w, size.height / _h);
    canvas.translate(
      (size.width - _w * scale) / 2,
      (size.height - _h * scale) / 2,
    );
    canvas.scale(scale);
    // Soft spotlight behind the figure gives the stage depth and breathes
    // gently with the rep.
    final breath = math.sin(_p * math.pi);
    final glowCenter = _pt(_w / 2, 116);
    // Quantized shader cache: the spotlight alpha breathes with the rep, so
    // round it into steps instead of building a new shader every frame.
    final glowStep = (breath * 12).round();
    final glowKey = '${palette.primary.toARGB32()}-$glowStep';
    final glowShader = _glowCache.putIfAbsent(
      glowKey,
      () => RadialGradient(
        colors: [
          palette.primary.withValues(alpha: 0.05 + 0.03 * glowStep / 12),
          palette.primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: 168)),
    );
    _c.drawCircle(glowCenter, 168, Paint()..shader = glowShader);
    // Lying/core poses live in the bottom of the stage; lift the whole
    // scene (floor included) so they fill the frame like standing poses.
    final dy = _liftForKind();
    canvas.save();
    canvas.translate(0, dy);
    _floor();
    // Soft ground shadow grounds the figure; it tightens slightly through the
    // rep so the motion reads against the floor.
    canvas.drawOval(
      Rect.fromCenter(
        center: _pt(172, _floorY + 5),
        width: 160 - 10 * breath,
        height: 11 - 1.5 * breath,
      ),
      Paint()
        ..color = const Color(
          0xFF000000,
        ).withValues(alpha: 0.09 + 0.025 * breath),
    );
    final camera = _cameraFor();
    canvas.save();
    // Auto-framing camera: zoom about the floor line so feet stay planted
    // while the figure fills the stage width and height.
    canvas.translate(_w / 2, _floorY);
    canvas.scale(camera.scale);
    canvas.translate(-camera.centerX, -_floorY);
    if (blueprint) {
      // Textbook blueprint: faint start and end outlines behind the pose.
      _drawGhostAt(0.0, 0.8);
      _drawGhostAt(1.0, 0.8);
    } else if (!reduceMotion) {
      // Velocity-aware trail: only moving poses leave a smear; holds and
      // turnarounds draw none.
      const dt = 0.035;
      final previous = _Tempo.poseAt((_phase - dt + 1.0) % 1.0, variants);
      final speed = (_p - previous).abs();
      final strength = (speed / 0.055).clamp(0.0, 1.0).toDouble();
      if (strength > 0.06) {
        _drawGhostAt((_phase - dt + 1.0) % 1.0, 0.9 * strength);
        _drawGhostAt((_phase - 2 * dt + 1.0) % 1.0, 0.45 * strength);
      }
    }
    _drawPose();
    canvas.restore(); // camera
    canvas.restore(); // dy
    _tempoBar();
    _stageChrome();
    canvas.restore(); // stage
  }

  void _drawGhostAt(double phaseValue, double strength) {
    if (strength <= 0.01) return;
    final savedP = _p;
    final savedPalette = _palette;
    _palette = _basePalette.ghostFrame(strength: strength);
    _p = _Tempo.poseAt(phaseValue, variants);
    _drawPose();
    _p = savedP;
    _palette = savedPalette;
  }

  _Camera _cameraFor() {
    final key = '${kind.name}-${equipment.name}-${variants.hashCode}';
    final cached = _cameraCache[key];
    if (cached != null) return cached;
    final tracker = _BoundsCanvas();
    final savedC = _c;
    final savedP = _p;
    final savedPhase = _phase;
    final savedPalette = _palette;
    _c = tracker;
    _palette = _basePalette;
    for (final sample in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      _p = sample;
      _phase = sample * 0.5;
      _drawPose();
    }
    _c = savedC;
    _p = savedP;
    _phase = savedPhase;
    _palette = savedPalette;
    final bounds = tracker.bounds;
    if (bounds == null || bounds.width <= 0 || bounds.height <= 0) {
      const fallback = _Camera(centerX: _w / 2, scale: 1);
      _cameraCache[key] = fallback;
      return fallback;
    }
    // Stroke widths and joint radii are not part of geometric bounds; pad
    // so the camera never crops a limb or plate at the stage edge.
    final padded = bounds.inflate(11);
    const padX = 16.0;
    const topMargin = 8.0;
    final dy = _liftForKind();
    final availW = _w - padX * 2;
    final availH = _floorY - (topMargin - dy);
    final heightAboveFloor = math.max(1.0, _floorY - padded.top);
    final scaleH = availH / heightAboveFloor;
    final scaleW = availW / padded.width;
    final zoom = math.min(scaleH, scaleW).clamp(0.85, 1.36).toDouble();
    final centerX = padded.center.dx.clamp(40.0, _w - 40.0).toDouble();
    final camera = _Camera(centerX: centerX, scale: zoom);
    _cameraCache[key] = camera;
    return camera;
  }

  void _drawPose() {
    switch (kind) {
      case ExerciseMotionKind.squat:
        _squat();
      case ExerciseMotionKind.hinge:
        _hinge();
      case ExerciseMotionKind.hipThrust:
        _hipThrust();
      case ExerciseMotionKind.legPress:
        _legPress();
      case ExerciseMotionKind.lunge:
        _lunge();
      case ExerciseMotionKind.horizontalPush:
        _horizontalPush();
      case ExerciseMotionKind.verticalPush:
        _verticalPush();
      case ExerciseMotionKind.horizontalPull:
        _horizontalPull();
      case ExerciseMotionKind.verticalPull:
        _verticalPull();
      case ExerciseMotionKind.latPulldown:
        _latPulldown();
      case ExerciseMotionKind.fly:
        _fly();
      case ExerciseMotionKind.curl:
        _curl();
      case ExerciseMotionKind.triceps:
        _triceps();
      case ExerciseMotionKind.lateralRaise:
        _lateralRaise();
      case ExerciseMotionKind.shrug:
        _shrug();
      case ExerciseMotionKind.dip:
        _dip();
      case ExerciseMotionKind.pushUp:
        _pushUp();
      case ExerciseMotionKind.calfRaise:
        _calfRaise();
      case ExerciseMotionKind.legExtension:
        _legExtension();
      case ExerciseMotionKind.legCurl:
        _legCurl();
      case ExerciseMotionKind.legAbduction:
        _legAbduction();
      case ExerciseMotionKind.crunch:
        _crunch();
      case ExerciseMotionKind.hangingRaise:
        _hangingRaise();
      case ExerciseMotionKind.uprightRow:
        _uprightRow();
      case ExerciseMotionKind.facePull:
        _facePull();
      case ExerciseMotionKind.reverseFly:
        _reverseFly();
      case ExerciseMotionKind.lyingLegRaise:
        _lyingLegRaise();
      case ExerciseMotionKind.nordicCurl:
        _nordicCurl();
      case ExerciseMotionKind.hyperextension:
        _hyperextension();
      case ExerciseMotionKind.sissySquat:
        _sissySquat();
      case ExerciseMotionKind.stepUp:
        _stepUp();
      case ExerciseMotionKind.singleLegSquat:
        _singleLegSquat();
      case ExerciseMotionKind.pikePushUp:
        _pikePushUp();
      case ExerciseMotionKind.pullover:
        _pullover();
      case ExerciseMotionKind.plank:
        _plank();
      case ExerciseMotionKind.deadBug:
        _deadBug();
      case ExerciseMotionKind.frontRaise:
        _frontRaise();
      case ExerciseMotionKind.generic:
        _generic();
    }
  }

  /// Two-part tempo bar under the floor: eccentric (lowering) on the left,
  /// pause in the middle when prescribed, concentric (lift) on the right.
  /// The current phase fills bright and a playhead tracks the cycle.
  void _tempoBar() {
    final left = 70.0;
    final right = _w - 70;
    final width = right - left;
    final y = 215.0;
    final splits = _Tempo.splits(variants);
    final lowerEnd = left + width * splits.lower;
    final holdEnd = lowerEnd + width * splits.bottomHold;
    final phaseClamped = _phase.clamp(0.0, 1.0).toDouble();
    final headX = left + width * phaseClamped;
    final active = blueprint || reduceMotion ? _TempoPhase.rest : _phaseKind();

    final track = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    // Eccentric segment.
    track.color = active == _TempoPhase.lower
        ? palette.primary
        : palette.line.withValues(alpha: 0.8);
    _c.drawLine(_pt(left, y), _pt(lowerEnd, y), track);
    // Bottom pause (only when prescribed).
    if (splits.bottomHold > 0) {
      track.color = palette.line.withValues(alpha: 0.55);
      _c.drawLine(_pt(lowerEnd + 2, y), _pt(holdEnd - 2, y), track);
    }
    // Concentric segment.
    track.color = active == _TempoPhase.lift
        ? palette.primary
        : palette.line.withValues(alpha: 0.8);
    _c.drawLine(_pt(holdEnd, y), _pt(right, y), track);
    // Progress fill over the travelled portion.
    final fill = Paint()
      ..color = palette.primary.withValues(alpha: 0.9)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    _c.drawLine(_pt(left, y), _pt(headX, y), fill);
    _c.drawCircle(_pt(headX, y), 3.4, Paint()..color = palette.primary);

    final labelStyle = TextStyle(
      fontFamily: 'JetBrainsMono',
      fontSize: 8.2,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.7,
      color: palette.line.withValues(alpha: 0.95),
    );
    _paintText(
      'LOWER',
      Offset(left, y + 5),
      labelStyle.copyWith(
        color: active == _TempoPhase.lower ? palette.primary : labelStyle.color,
      ),
    );
    _paintText(
      'LIFT',
      Offset(right, y + 5),
      labelStyle.copyWith(
        color: active == _TempoPhase.lift ? palette.primary : labelStyle.color,
      ),
      rightAlign: true,
    );
  }

  _TempoPhase _phaseKind() {
    final s = _Tempo.splits(variants);
    if (_phase <= s.lower) return _TempoPhase.lower;
    if (_phase <= s.lower + s.bottomHold) return _TempoPhase.rest;
    if (_phase <= s.lower + s.bottomHold + s.lift) return _TempoPhase.lift;
    return _TempoPhase.rest;
  }

  /// Small stage annotations: view label top-left, target muscle top-right,
  /// and a slow-motion badge when active.
  void _stageChrome() {
    final viewLabel = kind.isSideView ? 'SIDE VIEW' : 'FRONT VIEW';
    final chromeStyle = TextStyle(
      fontFamily: 'JetBrainsMono',
      fontSize: 9,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.9,
      color: palette.line.withValues(alpha: 0.95),
    );
    _paintText(viewLabel, const Offset(14, 11), chromeStyle);
    if (slowMotion && !reduceMotion) {
      _paintText(
        '0.25×',
        const Offset(14, 23),
        chromeStyle.copyWith(color: palette.primary),
      );
    }
    final target = targetLabel.trim().toUpperCase();
    if (target.isNotEmpty) {
      _paintText(
        'TARGET · $target',
        Offset(_w - 14, 11),
        chromeStyle.copyWith(color: palette.primary.withValues(alpha: 0.9)),
        rightAlign: true,
        maxWidth: 170,
      );
    }
  }

  void _paintText(
    String text,
    Offset anchor,
    TextStyle style, {
    bool rightAlign = false,
    double maxWidth = 160,
  }) {
    // Text layout is one of the most expensive canvas operations and these
    // labels repeat every frame, so reuse laid-out painters.
    final key = '${style.hashCode}|$maxWidth|$text';
    var painter = _textCache[key];
    if (painter == null) {
      painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      if (_textCache.length >= 64) _textCache.clear();
      _textCache[key] = painter;
    }
    final dx = rightAlign ? anchor.dx - painter.width : anchor.dx;
    painter.paint(_c, Offset(dx, anchor.dy));
  }

  @override
  bool shouldRepaint(covariant _ExerciseMotionPainter old) {
    return old.kind != kind ||
        old.equipment != equipment ||
        old.variants != variants ||
        old.reduceMotion != reduceMotion ||
        old.blueprint != blueprint ||
        old.slowMotion != slowMotion ||
        old.targetLabel != targetLabel ||
        old._basePalette != _basePalette;
  }

  // ---------------------------------------------------------------- helpers

  void _floor() {
    final paint = Paint()
      ..color = palette.line
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    _c.drawLine(_pt(16, _floorY), _pt(_w - 16, _floorY), paint);
    paint.strokeWidth = 1.2;
    for (var x = 28.0; x < _w - 20; x += 26) {
      _c.drawLine(_pt(x, _floorY + 4), _pt(x - 6, _floorY + 9), paint);
    }
  }

  /// Target-muscle overlay colour: saturates during the concentric lift and
  /// cools to the stretch tint while lengthening under load.
  Color _target(double alpha) {
    final contraction = _Tempo.contraction(_phase, variants);
    final base = contraction < 0
        ? Color.lerp(palette.primary, palette.stretch, 0.45)!
        : palette.primary;
    final intensity = contraction >= 0
        ? 0.5 + 0.5 * contraction
        : 0.5 + 0.22 * contraction;
    final ghostFade = palette.primary.a;
    return base.withValues(
      alpha: (alpha * intensity * ghostFade).clamp(0.0, 1.0).toDouble(),
    );
  }

  void _capsule(Offset a, Offset b, double width, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    _c.drawLine(a, b, paint);
  }

  /// Soft drop shadow under a body capsule for depth.
  void _shadowCapsule(Offset a, Offset b, double width) {
    final shadow = Paint()
      ..color = palette.shadow
      ..strokeWidth = width + 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const offset = Offset(0, 2.4);
    _c.drawLine(a + offset, b + offset, shadow);
  }

  /// Thick stick limb: one flat capsule, optional target-muscle overlay.
  void _limb(
    Offset a,
    Offset b,
    double width, {
    Color? color,
    bool target = false,
    double targetFrom = 0.12,
    double targetTo = 0.92,
    double targetWidth = 0.62,
  }) {
    final base = color ?? palette.body;
    if (base == palette.body) _shadowCapsule(a, b, width);
    _capsule(a, b, width, base);
    if (target) {
      _capsule(
        _lp(a, b, targetFrom),
        _lp(a, b, targetTo),
        width * targetWidth,
        _target(0.92),
      );
    }
  }

  void _joint(Offset point, double radius, Color color) {
    _c.drawCircle(point, radius, Paint()..color = color);
  }

  void _head(Offset center, {double r = 13, bool side = false}) {
    _c.drawCircle(
      center + const Offset(0, 2.2),
      r + 0.4,
      Paint()..color = palette.shadow,
    );
    _c.drawCircle(center, r, Paint()..color = palette.body);
  }

  void _shoe(Offset ankle, double dir) {
    _capsule(ankle, ankle + Offset(dir * 15, 0), 7, palette.shoe);
  }

  void _hand(Offset point, {Color? color}) {
    _joint(point, 5.5, color ?? palette.body);
  }

  void _rrect(Offset topLeft, Size size, double radius, Color color) {
    final rect = Rect.fromLTWH(topLeft.dx, topLeft.dy, size.width, size.height);
    _c.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color,
    );
  }

  void _bench(Offset a, Offset b, {double thickness = 10}) {
    _shadowCapsule(a, b, thickness + 4);
    _capsule(a, b, thickness + 4, palette.bench.withValues(alpha: 0.85));
    final legPaint = Paint()..color = palette.bench;
    // Each leg hangs from its own end of the (possibly angled) bench.
    for (final top in [a, b]) {
      final legTop = top.dy + thickness / 2;
      _c.drawRect(
        Rect.fromLTWH(top.dx - 4, legTop, 8, _floorY - legTop),
        legPaint,
      );
    }
  }

  void _barFront(double cx, double cy, double half) {
    final paint = Paint()
      ..color = palette.equipment
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    _c.drawLine(_pt(cx - half, cy), _pt(cx + half, cy), paint);
    for (final s in [-1.0, 1.0]) {
      final x = cx + s * half;
      // Colour-coded plates match the plate calculator: red 10s inside,
      // blue 5s outside, with a grey sleeve hub.
      _rrect(_pt(x - 6, cy - 24), const Size(12, 48), 5, palette.plateRed);
      _rrect(
        _pt(x + s * -16 - 5, cy - 17),
        const Size(10, 34),
        4,
        palette.plateBlue,
      );
      _c.drawCircle(
        _pt(x, cy),
        3.2,
        Paint()..color = palette.equipment.withValues(alpha: 0.9),
      );
    }
  }

  void _barSide(Offset center, double r) {
    // Side-profile plate: a vertical capsule with the bar shaft running
    // through its hub. Colours follow the plate calculator so loaded weight
    // reads at a glance.
    final shaft = Paint()
      ..color = palette.equipment
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    _c.drawLine(
      _pt(center.dx - r * 1.7, center.dy),
      _pt(center.dx + r * 1.7, center.dy),
      shaft,
    );
    _rrect(
      _pt(center.dx - r * 0.3, center.dy - r),
      Size(r * 0.6, r * 2),
      r * 0.3,
      palette.plateRed,
    );
    _rrect(
      _pt(center.dx - r * 0.16, center.dy - r * 0.55),
      Size(r * 0.32, r * 1.1),
      r * 0.16,
      palette.plateBlue,
    );
    _c.drawCircle(
      center,
      math.max(3, r * 0.18),
      Paint()..color = palette.equipment,
    );
    _c.drawCircle(
      center,
      math.max(1.4, r * 0.08),
      Paint()..color = palette.line,
    );
  }

  void _dumbbell(Offset center, double angle, {double scale = 1}) {
    _c.save();
    _c.translate(center.dx, center.dy);
    _c.rotate(angle);
    _c.scale(scale);
    final paint = Paint()
      ..color = palette.equipment
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    _c.drawLine(_pt(-13, 0), _pt(13, 0), paint);
    _rrect(_pt(-17, -11), const Size(7, 22), 3, palette.equipment);
    _rrect(_pt(10, -11), const Size(7, 22), 3, palette.equipment);
    _c.restore();
  }

  void _pad(Offset center, double angle, double w, double h) {
    _c.save();
    _c.translate(center.dx, center.dy);
    _c.rotate(angle);
    _rrect(_pt(-w / 2, -h / 2), Size(w, h), 5, palette.equipment);
    _c.restore();
  }

  void _cable(Offset from, Offset anchor) {
    final paint = Paint()
      ..color = palette.equipment.withValues(alpha: 0.75)
      ..strokeWidth = 2.5;
    _c.drawLine(from, anchor, paint);
    _joint(anchor, 4, palette.equipment);
  }

  /// Front-view legs with shorts and an optional quad/calf highlight.
  void _frontLegs(
    Offset hipL,
    Offset kneeL,
    Offset ankL,
    Offset hipR,
    Offset kneeR,
    Offset ankR, {
    bool quadTarget = false,
    bool calfTarget = false,
  }) {
    void one(Offset hip, Offset knee, Offset ankle, double dir) {
      _limb(hip, knee, 11, target: quadTarget, targetWidth: 0.7);
      _limb(
        knee,
        ankle,
        9.5,
        target: calfTarget,
        targetFrom: 0.05,
        targetTo: 0.5,
        targetWidth: 0.7,
      );
      _shoe(ankle, dir);
    }

    one(hipL, kneeL, ankL, -1);
    one(hipR, kneeR, ankR, 1);
  }

  /// Side-view leg (near side), with shorts and a thigh highlight.
  void _sideLeg(
    Offset hip,
    Offset knee,
    Offset ankle, {
    bool thighTarget = false,
    bool calfTarget = false,
    Color? color,
  }) {
    final base = color ?? palette.body;
    // Far-side (ghost) legs are thinner so they read as depth, not clutter.
    final thighW = color == null ? 11.5 : 9.0;
    final shinW = color == null ? 9.5 : 8.0;
    _limb(
      hip,
      knee,
      thighW,
      color: base,
      target: thighTarget && color == null,
      targetWidth: 0.7,
    );
    _limb(
      knee,
      ankle,
      shinW,
      color: base,
      target: calfTarget,
      targetFrom: 0.05,
      targetTo: 0.5,
      targetWidth: 0.7,
    );
    if (color == null) _shoe(ankle, 1);
  }

  void _torsoFront(Offset hipC, Offset shoulderC, Offset shL, Offset shR) {
    _shadowCapsule(hipC, shoulderC, 17);
    _shadowCapsule(shL, shR, 12);
    _capsule(hipC, shoulderC, 17, palette.shirt);
    _capsule(shL, shR, 12, palette.shirt);
    _capsule(
      Offset(hipC.dx - 17, hipC.dy),
      Offset(hipC.dx + 17, hipC.dy),
      12,
      palette.shorts,
    );
  }

  void _torsoSide(Offset hip, Offset shoulder) {
    _shadowCapsule(hip, shoulder, 15);
    _capsule(hip, shoulder, 15, palette.shirt);
  }

  void _arm(
    Offset shoulder,
    Offset elbow,
    Offset hand, {
    bool upperTarget = false,
    bool forearmTarget = false,
    Color? color,
  }) {
    final base = color ?? palette.body;
    _limb(
      shoulder,
      elbow,
      9.5,
      color: base,
      target: upperTarget,
      targetWidth: 0.65,
    );
    _limb(
      elbow,
      hand,
      8.5,
      color: base,
      target: forearmTarget,
      targetWidth: 0.7,
    );
    _hand(hand, color: base);
  }

  void _ghostLimb(Offset a, Offset b, Offset c) {
    _capsule(a, b, 7.5, palette.ghost);
    _capsule(b, c, 7, palette.ghost);
  }

  // ------------------------------------------------------------------- poses

  void _squat() {
    final cx = _w / 2;
    final hipY = _lerp(118, 138, p);
    final sy = hipY - 54;
    final hipL = _pt(cx - 19, hipY), hipR = _pt(cx + 19, hipY);
    final kneeL = _pt(_lerp(cx - 30, cx - 54, p), _lerp(162, 168, p));
    final kneeR = _pt(_lerp(cx + 30, cx + 54, p), _lerp(162, 168, p));
    final ankL = _pt(cx - 36, _floorY - 4), ankR = _pt(cx + 36, _floorY - 4);
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR, quadTarget: true);
    final shL = _pt(cx - 24, sy + 3), shR = _pt(cx + 24, sy + 3);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    // arms pin the implement at the shoulders / chest
    if (equipment == EquipmentType.dumbbell) {
      final handL = _pt(cx - 12, sy + 14), handR = _pt(cx + 12, sy + 14);
      _arm(shL, _pt(cx - 40, sy + 22), handL);
      _arm(shR, _pt(cx + 40, sy + 22), handR);
      _dumbbell(_pt(cx, sy + 16), math.pi / 2, scale: 1.15);
    } else if (equipment == EquipmentType.bodyweight ||
        equipment == EquipmentType.machine ||
        equipment == EquipmentType.cable) {
      final handL = _pt(cx - 14, sy + 16), handR = _pt(cx + 14, sy + 16);
      _arm(shL, _pt(cx - 38, sy + 26), handL);
      _arm(shR, _pt(cx + 38, sy + 26), handR);
    } else if (variants.frontRack) {
      // Bar racked across the front delts, elbows high and forward.
      final handL = _pt(cx - 26, sy - 2), handR = _pt(cx + 26, sy - 2);
      _arm(shL, _pt(cx - 42, sy + 14), handL);
      _arm(shR, _pt(cx + 42, sy + 14), handR);
      _head(_pt(cx, sy - 24));
      _barFront(cx, sy - 4, 92);
      return;
    } else {
      final handL = _pt(cx - 30, sy - 8), handR = _pt(cx + 30, sy - 8);
      _arm(shL, _pt(cx - 44, sy + 24), handL);
      _arm(shR, _pt(cx + 44, sy + 24), handR);
      _head(_pt(cx, sy - 24));
      _barFront(cx, sy - 10, 98);
      return;
    }
    _head(_pt(cx, sy - 24));
  }

  void _hinge() {
    if (variants.seatedDeadlift) {
      // Seated at a low cable: fold forward from the hips, then extend.
      final hip = _pt(165, 160);
      final shoulder = _pt(_lerp(185, 218, p), _lerp(102, 140, p));
      final headP = _pt(shoulder.dx + 10, shoulder.dy - 16);
      final knee = _pt(206, 164), ankle = _pt(210, _floorY - 2);
      _rrect(_pt(108, 170), const Size(92, 9), 4, palette.bench);
      _capsule(_pt(124, 179), _pt(124, _floorY), 7, palette.bench);
      _sideLeg(hip, knee, ankle, thighTarget: true);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final hand = _pt(_lerp(202, 212, p), _lerp(150, 182, p));
      _arm(shoulder, _lp(shoulder, hand, 0.5), hand);
      _cable(hand, _pt(242, 194));
      _pad(hand, 0.3, 18, 10);
      return;
    }
    final ankle = _pt(168, _floorY - 4);
    // Constant-length thigh/shin through the hinge (hip drives the arc).
    final hip = variants.goodMorning
        ? _pt(_lerp(168, 152, p), _lerp(116, 120, p))
        : _pt(_lerp(169, 137, p), _lerp(114, 144, p));
    final knee = variants.goodMorning
        ? _pt(_lerp(171, 174, p), _lerp(160, 162, p))
        : _pt(_lerp(171, 181, p), 158);
    final ang = _lerp(0.12, variants.goodMorning ? 1.38 : 1.18, p);
    final shoulder = _pt(
      hip.dx + math.sin(ang) * 54,
      hip.dy - math.cos(ang) * 54,
    );
    final headP = _pt(
      shoulder.dx + math.sin(ang) * 19 + 4,
      shoulder.dy - math.cos(ang) * 19,
    );
    final hand = variants.pullThrough
        ? _pt(_lerp(152, 202, p), _lerp(178, 148, p))
        : _pt(_lerp(182, 194, p), _lerp(120, 184, p));
    _sideLeg(
      _pt(hip.dx - 8, hip.dy - 2),
      _pt(knee.dx - 8, knee.dy),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _capsule(
      _lp(hip, shoulder, 0.05),
      _lp(hip, shoulder, 0.28),
      8,
      _target(0.85),
    ); // glutes
    _head(headP, side: true);
    if (variants.goodMorning) {
      // Bar rested on the traps, hands gripping it at the shoulders.
      final grip = _pt(shoulder.dx - 6, shoulder.dy + 2);
      _arm(
        _pt(shoulder.dx - 4, shoulder.dy + 4),
        _pt(shoulder.dx - 16, shoulder.dy + 18),
        grip,
      );
      _barSide(_pt(shoulder.dx - 4, shoulder.dy - 8), 17);
      return;
    }
    _arm(
      _pt(shoulder.dx - 4, shoulder.dy + 4),
      _lp(_pt(shoulder.dx - 4, shoulder.dy + 4), hand, 0.5),
      hand,
    );
    _ghostLimb(
      _pt(shoulder.dx - 13, shoulder.dy),
      _lp(
        _pt(shoulder.dx - 13, shoulder.dy),
        _pt(hand.dx - 9, hand.dy - 4),
        0.5,
      ),
      _pt(hand.dx - 9, hand.dy - 4),
    );
    if (variants.cable) {
      _cable(hand, variants.pullThrough ? _pt(84, 194) : _pt(268, 196));
      _pad(hand, 0.4, 18, 10);
    } else if (equipment == EquipmentType.dumbbell &&
        !equipment.isBarbellLike) {
      _dumbbell(hand, 0.5);
    } else {
      _barSide(hand, 19);
    }
  }

  void _hipThrust() {
    final hip = _pt(178, _lerp(162, 126, p));
    final shoulder = _pt(122, 146);
    final headP = _pt(104, 138);
    final knee = _pt(_lerp(220, 208, p), _lerp(160, 164, p));
    final ankle = _pt(228, _floorY - 2);
    // bench under the shoulder blades
    _bench(_pt(84, 158), _pt(150, 150), thickness: 8);
    _sideLeg(
      _pt(hip.dx - 7, hip.dy - 2),
      _pt(knee.dx - 7, knee.dy),
      _pt(ankle.dx - 7, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    final hand = _pt(hip.dx - 4, hip.dy - 6);
    // Arm first so the torso covers the upper arm; only the forearm
    // reaching to the bar shows over the hips.
    _arm(shoulder, _lp(shoulder, hand, 0.5) + const Offset(0, 10), hand);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    _barSide(_pt(hip.dx + 4, hip.dy - 8), 17);
    _joint(hip, 8, _target(0.85));
  }

  void _legPress() {
    final hip = _pt(148, 166);
    final shoulder = _pt(126, 122);
    final headP = _pt(116, 102);
    final knee = _pt(_lerp(190, 196, p), _lerp(138, 156, p));
    final ankle = _pt(_lerp(232, 236, p), _lerp(122, 150, p));
    // machine: back pad, rails and sled
    _capsule(_pt(112, 166), _pt(140, 116), 15, palette.bench);
    _capsule(
      _pt(176, 190),
      _pt(268, 168),
      6,
      palette.equipment.withValues(alpha: 0.7),
    );
    _capsule(
      _pt(176, 198),
      _pt(268, 176),
      6,
      palette.equipment.withValues(alpha: 0.7),
    );
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    _capsule(
      _pt(ankle.dx + 16, ankle.dy - 34),
      _pt(ankle.dx + 24, ankle.dy + 30),
      12,
      palette.equipment,
    );
    _shoe(ankle, 1);
  }

  void _lunge() {
    final hip = _pt(_lerp(168, 182, p), _lerp(116, 144, p));
    final shoulder = _pt(hip.dx + _lerp(4, 10, p), hip.dy - 52);
    final headP = _pt(shoulder.dx + 4, shoulder.dy - 22);
    final frontKnee = _pt(_lerp(204, 230, p), _lerp(158, 160, p));
    final frontAnkle = _pt(218, _floorY - 4);
    final backKnee = variants.bulgarian
        ? _pt(152, _lerp(165, 172, p))
        : _pt(_lerp(142, 140, p), _lerp(160, 172, p));
    final backAnkle = variants.bulgarian
        ? _pt(122, 148)
        : _pt(106, _floorY - 4);
    if (variants.bulgarian) _bench(_pt(92, 152), _pt(154, 152), thickness: 7);
    _sideLeg(
      _pt(hip.dx - 8, hip.dy - 2),
      _pt(backKnee.dx - 6, backKnee.dy),
      _pt(backAnkle.dx - 6, backAnkle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, backKnee, backAnkle);
    _sideLeg(hip, frontKnee, frontAnkle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(hip.dx + 4, hip.dy + 16);
    _arm(shoulder, _pt(hip.dx + 16, hip.dy - 18), hand);
    if (equipment == EquipmentType.barbell) {
      _barSide(_pt(shoulder.dx - 2, shoulder.dy - 6), 16);
    } else if (equipment == EquipmentType.dumbbell) {
      _dumbbell(hand, 0.15);
    }
  }

  void _horizontalPush() {
    if (equipment == EquipmentType.machine &&
        !variants.incline &&
        !variants.smithFrame) {
      // Seated machine press: upright torso, handles pressed forward.
      final hipM = _pt(165, 160);
      final shoulderM = _pt(150, 104);
      final kneeM = _pt(202, 166), ankleM = _pt(206, _floorY - 2);
      _rrect(_pt(104, 168), const Size(92, 9), 4, palette.bench);
      _capsule(_pt(116, 168), _pt(140, 104), 14, palette.bench);
      _capsule(_pt(122, 177), _pt(122, _floorY), 7, palette.bench);
      _sideLeg(hipM, kneeM, ankleM);
      _torsoSide(hipM, shoulderM);
      _capsule(
        _lp(shoulderM, hipM, 0.08),
        _lp(shoulderM, hipM, 0.38),
        8,
        _target(0.85),
      );
      _head(_pt(143, 82), side: true);
      final handM = _pt(_lerp(188, 208, p), _lerp(122, 118, p));
      final elbowM = _pt(_lerp(160, 172, p), _lerp(132, 130, p));
      _arm(shoulderM, elbowM, handM);
      _pad(handM, 0, 16, 26);
      return;
    }
    final incline = variants.incline;
    final shoulder = incline ? _pt(136, 130) : _pt(122, 156);
    final hip = incline ? _pt(196, 162) : _pt(192, 164);
    final headP = incline ? _pt(116, 120) : _pt(102, 154);
    // Larsen press: legs straight along the bench, feet up on it.
    final knee = variants.larsen ? _pt(228, 166) : _pt(232, 168);
    final ankle = variants.larsen ? _pt(260, 166) : _pt(240, _floorY - 2);
    if (incline) {
      _bench(_pt(96, 168), _pt(206, 154), thickness: 7);
      _capsule(_pt(104, 142), _pt(198, 168), 14, palette.bench);
      if (variants.smithFrame) {
        // Smith rails: the bar travels a fixed vertical path.
        _capsule(_pt(150, 62), _pt(150, 170), 5, palette.bench);
        _capsule(_pt(188, 62), _pt(188, 170), 5, palette.bench);
      }
    } else {
      _bench(_pt(62, 172), _pt(262, 172), thickness: 8);
      if (variants.smithFrame) {
        _capsule(_pt(142, 62), _pt(142, 172), 5, palette.bench);
        _capsule(_pt(172, 62), _pt(172, 172), 5, palette.bench);
      }
    }
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 4),
      _pt(knee.dx - 7, knee.dy - 3),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    var hand = incline
        ? _pt(_lerp(168, 172, p), _lerp(92, 128, p))
        : _pt(_lerp(158, 152, p), _lerp(100, 142, p));
    var elbow = incline
        ? _pt(_lerp(166, 123, p), _lerp(156, 154, p))
        : _pt(_lerp(136, 149, p), _lerp(126, 174, p));
    if (variants.closeGrip && !incline) {
      // Narrow grip: hands over the mid-chest, elbows tucked to the ribs.
      hand = _pt(_lerp(150, 146, p), _lerp(102, 144, p));
      elbow = _pt(_lerp(138, 128, p), _lerp(140, 182, p));
    }
    _arm(shoulder, elbow, hand, upperTarget: false);
    _capsule(shoulder, _lp(shoulder, hip, 0.3), 8, _target(0.85)); // chest
    _capsule(
      _pt(shoulder.dx - 5, shoulder.dy - 5),
      _pt(elbow.dx - 6, elbow.dy - 5),
      12,
      palette.ghost,
    );
    switch (equipment) {
      case EquipmentType.dumbbell:
        _dumbbell(hand, 0.4);
      case EquipmentType.machine:
        if (variants.smithFrame) {
          _barSide(hand, 17);
        } else {
          _pad(hand, 0.2, 22, 26);
        }
      case EquipmentType.cable:
        _cable(hand, _pt(286, 60));
        _pad(hand, 0.3, 18, 12);
      default:
        _barSide(hand, 19);
    }
  }

  void _verticalPush() {
    final cx = _w / 2;
    // Machine shoulder presses are seated even though the name has no
    // "seated" in it.
    final seatedPress = variants.seated || equipment == EquipmentType.machine;
    final dip = seatedPress ? 0.0 : math.sin(p * math.pi) * 4;
    final hipY = seatedPress ? 162.0 : 150 + dip;
    final sy = seatedPress ? 102.0 : 92 + dip;
    final hipL = _pt(cx - 18, hipY), hipR = _pt(cx + 18, hipY);
    final kneeL = seatedPress
        ? _pt(cx - 44, 182)
        : _pt(cx - 26 - dip * 0.4, 182 - dip * 0.5);
    final kneeR = seatedPress
        ? _pt(cx + 44, 182)
        : _pt(cx + 26 + dip * 0.4, 182 - dip * 0.5);
    final ankL = seatedPress
        ? _pt(cx - 40, _floorY - 2)
        : _pt(cx - 32, _floorY - 4);
    final ankR = seatedPress
        ? _pt(cx + 40, _floorY - 2)
        : _pt(cx + 32, _floorY - 4);
    if (seatedPress) {
      _rrect(_pt(cx - 68, 174), const Size(136, 9), 4, palette.bench);
      if (equipment == EquipmentType.machine) {
        _capsule(_pt(cx - 58, 172), _pt(cx - 58, 92), 6, palette.bench);
        _capsule(_pt(cx + 58, 172), _pt(cx + 58, 92), 6, palette.bench);
      }
    }
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR);
    final shL = _pt(cx - 24, sy + 2), shR = _pt(cx + 24, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    final barY = _lerp(30, 112, p);
    var haL = _pt(cx - 30, barY + 4), haR = _pt(cx + 30, barY + 4);
    var elL = _pt(_lerp(cx - 34, cx - 46, p), _lerp(66, 128, p));
    var elR = _pt(_lerp(cx + 34, cx + 46, p), _lerp(66, 128, p));
    if (variants.arnold) {
      // Palms-in at the chin rotating to palms-forward overhead.
      haL = _pt(_lerp(cx - 20, cx - 28, p), _lerp(118, 40, p));
      haR = _pt(_lerp(cx + 20, cx + 28, p), _lerp(118, 40, p));
      elL = _pt(_lerp(cx - 42, cx - 30, p), _lerp(126, 70, p));
      elR = _pt(_lerp(cx + 42, cx + 30, p), _lerp(126, 70, p));
    }
    _head(_pt(cx, _lerp(sy - 26, sy - 17, p)));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    switch (equipment) {
      case EquipmentType.dumbbell:
        _dumbbell(haL, variants.arnold ? _lerp(1.2, 0.1, p) : 0.1);
        _dumbbell(haR, variants.arnold ? _lerp(-1.2, -0.1, p) : -0.1);
      case EquipmentType.machine:
        _pad(haL, 0, 16, 24);
        _pad(haR, 0, 16, 24);
      default:
        _barFront(cx, barY, 92);
    }
  }

  void _horizontalPull() {
    if (variants.meadows) {
      // Meadows row: hinged over a bench with the free hand braced, one arm
      // rows a landmine barbell from the floor pivot toward the hip.
      final hip = _pt(174, 142);
      final shoulder = _pt(214, 122);
      final headP = _pt(228, 111);
      final knee = _pt(184, 168), ankle = _pt(176, _floorY - 4);
      _bench(_pt(92, 178), _pt(172, 178), thickness: 7);
      _sideLeg(
        _pt(hip.dx - 7, hip.dy - 2),
        _pt(knee.dx - 7, knee.dy),
        _pt(ankle.dx - 7, ankle.dy),
        color: palette.ghost,
      );
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.85),
      );
      _head(headP, side: true);
      _arm(shoulder, _pt(186, 150), _pt(154, 175));
      final pivot = _pt(84, 198);
      final hand = _pt(_lerp(242, 202, p), _lerp(180, 140, p));
      final elbow = _pt(_lerp(232, 232, p), _lerp(152, 148, p));
      _capsule(pivot, hand, 5.5, palette.equipment);
      _joint(pivot, 6, palette.bench);
      _arm(shoulder, elbow, hand);
      _barSide(hand, 15);
      return;
    }
    if (variants.tBarRow) {
      // T-bar row: straddling the pivoted bar, chest into the pad.
      _capsule(_pt(148, 170), _pt(192, 118), 16, palette.bench);
      _capsule(_pt(118, 198), _pt(188, 156), 7, palette.equipment);
      final hip = _pt(198, 160);
      final shoulder = _pt(162, 124);
      final headP = _pt(144, 112);
      _sideLeg(hip, _pt(224, 174), _pt(230, _floorY - 2));
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      _head(headP, side: true);
      final hand = _pt(_lerp(192, 186, p), _lerp(160, 158, p));
      final elbow = _pt(_lerp(188, 192, p), _lerp(134, 140, p));
      _arm(shoulder, elbow, hand);
      _pad(hand, 0.3, 18, 12);
      return;
    }
    if (variants.invertedRow) {
      // Bodyweight row: straight body diagonal under a bar, chest to bar.
      final bar = _pt(128, 92);
      final shoulder = _pt(152, 116);
      final hip = _pt(206, 150);
      final headP = _pt(134, 104);
      final knee = _pt(228, 172), ankle = _pt(256, 198);
      _capsule(_pt(104, 92), _pt(104, _floorY), 6, palette.bench);
      _capsule(_pt(152, 92), _pt(152, _floorY), 6, palette.bench);
      _joint(bar, 7, palette.equipment);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      _head(headP, side: true);
      final elbow = _pt(_lerp(140, 123, p), _lerp(104, 121, p));
      _arm(shoulder, elbow, bar);
      _hand(bar);
      return;
    }
    if (variants.seatedRow && !variants.chestSupported) {
      // Seated cable row: upright, handle pulled to the abdomen.
      final hip = _pt(160, 162);
      final shoulder = _pt(155, 104);
      final headP = _pt(158, 81);
      final knee = _pt(196, 168), ankle = _pt(200, _floorY - 2);
      _rrect(_pt(102, 172), const Size(92, 9), 4, palette.bench);
      _capsule(_pt(118, 181), _pt(118, _floorY), 7, palette.bench);
      _capsule(_pt(216, 176), _pt(226, 200), 7, palette.equipment);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      _head(headP, side: true);
      final hand = _pt(_lerp(198, 190, p), _lerp(140, 148, p));
      final elbow = _pt(_lerp(165, 158, p), _lerp(135, 138, p));
      _arm(shoulder, elbow, hand);
      _cable(hand, _pt(268, 166));
      _pad(hand, 0.2, 18, 11);
      return;
    }
    if (variants.oneArmSupported &&
        !variants.chestSupported &&
        equipment == EquipmentType.dumbbell) {
      // One-arm dumbbell row: knee + hand supported on the bench.
      final hip = _pt(175, 142);
      final shoulder = _pt(216, 124);
      final headP = _pt(233, 112);
      _bench(_pt(112, 178), _pt(198, 178), thickness: 7);
      _sideLeg(
        _pt(hip.dx - 7, hip.dy - 2),
        _pt(205, 172),
        _pt(214, _floorY - 2),
        color: palette.ghost,
      );
      // Supported leg: knee on the bench, toe on the floor behind.
      _sideLeg(hip, _pt(162, 170), _pt(148, _floorY - 2));
      _sideLeg(hip, _pt(206, 172), _pt(215, _floorY - 2));
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      _head(headP, side: true);
      _arm(shoulder, _pt(188, 150), _pt(164, 174));
      final hand = _pt(_lerp(226, 202, p), _lerp(180, 142, p));
      final elbow = _pt(_lerp(222, 228, p), _lerp(152, 148, p));
      _arm(shoulder, elbow, hand);
      _dumbbell(hand, 0.3);
      return;
    }
    if (variants.pendlay) {
      // Pendlay row: torso parallel, bar dead-stops on the floor.
      final hip = _pt(140, 148);
      final shoulder = _pt(202, 142);
      final headP = _pt(220, 132);
      final knee = _pt(150, 172), ankle = _pt(144, _floorY - 2);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      _head(headP, side: true);
      final hand = _pt(_lerp(216, 192, p), _lerp(192, 170, p));
      final elbow = _pt(_lerp(218, 228, p), _lerp(162, 160, p));
      _arm(shoulder, elbow, hand);
      _barSide(hand, 17);
      return;
    }
    if (variants.chestSupported) {
      final hip = _pt(196, 158);
      final shoulder = _pt(138, 124);
      final headP = _pt(120, 112);
      final knee = _pt(214, 172), ankle = _pt(218, _floorY - 2);
      _bench(_pt(92, 176), _pt(204, 150), thickness: 7);
      _capsule(_pt(130, 138), _pt(192, 168), 13, palette.bench);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final hand = _pt(_lerp(150, 184, p), _lerp(178, 160, p));
      final elbow = _pt(_lerp(150, 168, p), _lerp(150, 134, p));
      _arm(shoulder, elbow, hand);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.42),
        8,
        _target(0.8),
      );
      switch (equipment) {
        case EquipmentType.dumbbell:
          _dumbbell(hand, 0.3);
        case EquipmentType.cable:
          _cable(hand, _pt(272, 190));
          _pad(hand, 0.3, 18, 11);
        case EquipmentType.machine:
          _pad(hand, 0.3, 20, 14);
        default:
          _barSide(hand, 15);
      }
      return;
    }
    final hip = _pt(150, 146);
    final shoulder = _pt(196, 108);
    final headP = _pt(214, 96);
    final knee = _pt(160, 170), ankle = _pt(152, _floorY - 4);
    _sideLeg(
      _pt(hip.dx - 7, hip.dy - 2),
      _pt(knee.dx - 7, knee.dy),
      _pt(ankle.dx - 7, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(_lerp(204, 188, p), _lerp(172, 156, p));
    final elbow = _pt(_lerp(210, 212, p), _lerp(142, 132, p));
    _arm(shoulder, elbow, hand);
    _capsule(
      _lp(shoulder, hip, 0.08),
      _lp(shoulder, hip, 0.42),
      8,
      _target(0.8),
    );
    switch (equipment) {
      case EquipmentType.dumbbell:
        _dumbbell(hand, 0.3);
      case EquipmentType.cable:
        _cable(hand, _pt(276, 188));
        _pad(hand, 0.3, 18, 11);
      case EquipmentType.machine:
        _pad(hand, 0.3, 20, 14);
      default:
        _barSide(hand, 17);
    }
  }

  void _verticalPull() {
    final cx = _w / 2;
    const barY = 54.0;
    _capsule(_pt(52, barY), _pt(_w - 52, barY), 6, palette.equipment);
    _capsule(_pt(52, barY), _pt(52, 30), 6, palette.bench);
    _capsule(_pt(_w - 52, barY), _pt(_w - 52, 30), 6, palette.bench);
    final sy = _lerp(120, 86, p);
    final hipY = sy + 46;
    final shL = _pt(cx - 27, sy), shR = _pt(cx + 27, sy);
    final grip = variants.neutralGrip
        ? 16.0
        : variants.wideGrip
        ? 56.0
        : 44.0;
    final handY = variants.neutralGrip ? barY + 22 : barY;
    if (variants.neutralGrip) {
      // Short parallel handles hanging under the bar.
      _capsule(
        _pt(cx - 16, barY),
        _pt(cx - 16, barY + 24),
        5,
        palette.equipment,
      );
      _capsule(
        _pt(cx + 16, barY),
        _pt(cx + 16, barY + 24),
        5,
        palette.equipment,
      );
    }
    final haL = _pt(cx - grip, handY), haR = _pt(cx + grip, handY);
    final elbowEndY = variants.neutralGrip ? sy + 18 : sy - 4;
    final elbowEndOff = variants.neutralGrip ? 30.0 : grip + 2;
    final elL = _pt(
      _lerp(cx - grip * 0.9, cx - elbowEndOff, p),
      _lerp((sy + handY) / 2, elbowEndY, p),
    );
    final elR = _pt(
      _lerp(cx + grip * 0.9, cx + elbowEndOff, p),
      _lerp((sy + handY) / 2, elbowEndY, p),
    );
    final kneeL = _pt(cx - 20, hipY + 28);
    final kneeR = _pt(cx + 20, hipY + 28);
    final ankL = _pt(cx - 8, hipY + 44), ankR = _pt(cx + 10, hipY + 42);
    _frontLegs(
      _pt(cx - 15, hipY),
      kneeL,
      ankL,
      _pt(cx + 15, hipY),
      kneeR,
      ankR,
    );
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    if (variants.weighted) {
      // Belt plate hanging at the waist between the crossed legs.
      _capsule(_pt(cx, hipY + 2), _pt(cx, hipY + 16), 4, palette.equipment);
      _joint(_pt(cx, hipY + 22), 9, palette.equipment);
    }
    // lats along the torso sides
    _capsule(_pt(cx - 15, sy + 8), _pt(cx - 14, hipY - 6), 7, _target(0.9));
    _capsule(_pt(cx + 15, sy + 8), _pt(cx + 14, hipY - 6), 7, _target(0.9));
    _head(_pt(cx, sy - 24));
    _arm(shL, elL, haL);
    _arm(shR, elR, haR);
  }

  void _latPulldown() {
    if (variants.oneArmPulldown) {
      // Kneeling one-arm cable pulldown, free hand braced on the thigh.
      final hip = _pt(182, 150);
      final shoulder = _pt(188, 96);
      final headP = _pt(191, 73);
      final knee = _pt(182, 196), ankle = _pt(136, 198);
      _rrect(_pt(150, 196), const Size(74, 8), 3, palette.bench);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.45),
        8,
        _target(0.85),
      );
      _head(headP, side: true);
      _arm(shoulder, _pt(194, 128), _pt(184, 160));
      final hand = _pt(_lerp(228, 214, p), _lerp(78, 140, p));
      final elbow = _pt(_lerp(220, 216, p), _lerp(104, 118, p));
      _arm(shoulder, elbow, hand);
      _cable(hand, _pt(258, 34));
      _pad(hand, 0.3, 16, 10);
      return;
    }
    final cx = _w / 2;
    final sy = 102.0;
    final hipY = 168.0;
    // machine frame: top beam, seat, thigh pad
    _capsule(_pt(86, 30), _pt(_w - 86, 30), 7, palette.bench);
    _capsule(_pt(cx - 36, 30), _pt(cx - 36, 52), 5, palette.equipment);
    _capsule(_pt(cx + 36, 30), _pt(cx + 36, 52), 5, palette.equipment);
    _rrect(_pt(cx - 46, 180), const Size(92, 9), 4, palette.bench);
    _rrect(
      _pt(cx - 34, 158),
      const Size(68, 8),
      4,
      palette.equipment.withValues(alpha: 0.8),
    );
    final hipL = _pt(cx - 16, hipY), hipR = _pt(cx + 16, hipY);
    final kneeL = _pt(cx - 32, 184), kneeR = _pt(cx + 32, 184);
    final ankL = _pt(cx - 30, _floorY - 2), ankR = _pt(cx + 30, _floorY - 2);
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR);
    final shL = _pt(cx - 24, sy + 2), shR = _pt(cx + 24, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _capsule(_pt(cx - 15, sy + 10), _pt(cx - 14, hipY - 8), 7, _target(0.9));
    _capsule(_pt(cx + 15, sy + 10), _pt(cx + 14, hipY - 8), 7, _target(0.9));
    _head(_pt(cx, sy - 24));
    final barY = _lerp(52, 98, p);
    // Reverse grip: narrow underhand grip, elbows tucked to the ribs.
    final gripHalf = variants.reverseGrip ? 26.0 : 52.0;
    final haL = _pt(cx - gripHalf, barY), haR = _pt(cx + gripHalf, barY);
    final elbowHalf = variants.reverseGrip ? 38.0 : 44.0;
    final elbowEndY = variants.reverseGrip ? sy + 22 : sy + 16;
    final elL = _pt(cx - elbowHalf, _lerp((sy + barY) / 2, elbowEndY, p));
    final elR = _pt(cx + elbowHalf, _lerp((sy + barY) / 2, elbowEndY, p));
    _arm(shL, elL, haL);
    _arm(shR, elR, haR);
    _cable(haL, _pt(cx - 36, 52));
    _cable(haR, _pt(cx + 36, 52));
    _barFront(cx, barY, 86);
  }

  void _fly() {
    if (variants.ringFly) {
      // Ring fly: inclined plank suspended from overhead rings.
      _capsule(_pt(88, 38), _pt(208, 38), 6, palette.bench);
      _capsule(_pt(100, 38), _pt(100, _floorY), 6, palette.bench);
      final hip = _pt(205, 150);
      final shoulder = _pt(150, 115);
      final headP = _pt(132, 102);
      _sideLeg(hip, _pt(232, 174), _pt(258, 198));
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(shoulder, hip, 0.08),
        _lp(shoulder, hip, 0.36),
        8,
        _target(0.85),
      );
      _head(headP, side: true);
      final hand = _pt(_lerp(188, 178, p), _lerp(142, 104, p));
      final elbow = _pt(172, _lerp(130, 132, p));
      _arm(shoulder, elbow, hand);
      _ghostLimb(
        shoulder,
        _pt(shoulder.dx + 18, shoulder.dy + 16),
        _pt(hand.dx + 16, hand.dy - 10),
      );
      _cable(hand, _pt(162, 38));
      _cable(_pt(hand.dx + 16, hand.dy - 10), _pt(190, 38));
      _joint(hand, 6, palette.equipment);
      _joint(_pt(hand.dx + 16, hand.dy - 10), 6, palette.equipment);
      return;
    }
    if (equipment == EquipmentType.dumbbell && !variants.lowToHigh) {
      // Lying dumbbell fly: supine arc from wide to above the chest.
      _bench(_pt(62, 172), _pt(262, 172), thickness: 8);
      final hip = _pt(192, 164);
      final shoulder = _pt(122, 156);
      final headP = _pt(102, 154);
      _sideLeg(hip, _pt(232, 168), _pt(240, _floorY - 2));
      _torsoSide(hip, shoulder);
      _capsule(shoulder, _lp(shoulder, hip, 0.3), 8, _target(0.85));
      _head(headP, side: true);
      final hand = _pt(_lerp(142, 162, p), _lerp(154, 98, p));
      final elbow = _pt(
        _lerp(136, 138, p) + 18 * math.sin(p * math.pi),
        _lerp(182, 126, p),
      );
      _arm(shoulder, elbow, hand);
      _dumbbell(hand, 0.4);
      return;
    }
    final cx = _w / 2;
    final hipY = 158.0, sy = 100.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 182), ankL, hipR, _pt(cx + 22, 182), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _capsule(
      _pt(cx - 16, sy + 16),
      _pt(cx + 16, sy + 16),
      8,
      _target(0.9),
    ); // chest
    _head(_pt(cx, sy - 24));
    final haL = variants.lowToHigh
        ? _pt(_lerp(cx - 66, cx - 18, p), _lerp(158, 118, p))
        : _pt(_lerp(cx - 94, cx - 18, p), _lerp(sy + 4, sy + 20, p));
    final haR = variants.lowToHigh
        ? _pt(_lerp(cx + 66, cx + 18, p), _lerp(158, 118, p))
        : _pt(_lerp(cx + 94, cx + 18, p), _lerp(sy + 4, sy + 20, p));
    final elStartY = variants.lowToHigh ? 128.0 : sy + 16;
    final elL = _pt(
      _lerp(cx - (variants.lowToHigh ? 52 : 58), cx - 46, p),
      _lerp(elStartY, sy + 26, p) + 6 * (1 - p),
    );
    final elR = _pt(
      _lerp(cx + (variants.lowToHigh ? 52 : 58), cx + 46, p),
      _lerp(elStartY, sy + 26, p) + 6 * (1 - p),
    );
    _arm(shL, elL, haL);
    _arm(shR, elR, haR);
    if (variants.cable || variants.lowToHigh) {
      if (variants.lowToHigh) {
        _cable(haL, _pt(40, 168));
        _cable(haR, _pt(_w - 40, 168));
      } else {
        _cable(haL, _pt(48, 56));
        _cable(haR, _pt(_w - 48, 56));
      }
    } else if (equipment == EquipmentType.machine) {
      _pad(haL, 0.2, 16, 20);
      _pad(haR, -0.2, 16, 20);
    } else {
      _dumbbell(haL, 0.2);
      _dumbbell(haR, -0.2);
    }
  }

  void _curl() {
    if (variants.bracedCurl) {
      // BB braced curl: back pinned to a vertical post, elbows behind torso.
      _capsule(_pt(138, 56), _pt(138, _floorY), 12, palette.bench);
      final hip = _pt(175, 150);
      final shoulder = _pt(158, 100);
      final headP = _pt(152, 78);
      _sideLeg(hip, _pt(187, 168), _pt(194, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final elbow = _pt(148, 132);
      final thetaB = _lerp(0.12, 2.24, p);
      final hand = _pt(
        elbow.dx + 33 * math.sin(thetaB),
        elbow.dy + 33 * math.cos(thetaB),
      );
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      _barSide(hand, 13);
      return;
    }
    if (variants.concentrationCurl) {
      // Concentration curl: seated, elbow braced on the inner thigh.
      _rrect(_pt(104, 172), const Size(94, 9), 4, palette.bench);
      final hip = _pt(160, 160);
      final shoulder = _pt(192, 122);
      final headP = _pt(206, 94);
      _sideLeg(hip, _pt(218, 166), _pt(220, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final elbow = _pt(206, 158);
      final thetaC = _lerp(0.2, 2.6, p);
      final hand = _pt(
        elbow.dx + 32 * math.sin(thetaC),
        elbow.dy + 32 * math.cos(thetaC),
      );
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      if (variants.cable) {
        _cable(hand, _pt(254, 196));
        _pad(hand, 0.3, 16, 10);
      } else {
        _dumbbell(hand, _lerp(1.2, 0.4, p));
      }
      return;
    }
    if (variants.frontCurl) {
      // EZ/barbell curl from the front: bar travels waist -> shoulders.
      final cx = _w / 2;
      final hipY = 158.0, sy = 98.0;
      final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
      final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
      _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
      final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
      _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
      _head(_pt(cx, sy - 24));
      final handY = _lerp(162, 102, p);
      final haL = _pt(cx - 24, handY), haR = _pt(cx + 24, handY);
      final elL = _pt(cx - 32, 132), elR = _pt(cx + 32, 132);
      _arm(shL, elL, haL, forearmTarget: true);
      _arm(shR, elR, haR, forearmTarget: true);
      if (variants.cable) {
        _cable(haL, _pt(cx - 12, _floorY));
        _cable(haR, _pt(cx + 12, _floorY));
        _pad(_pt(cx, handY), 0, 44, 11);
      } else {
        _barFront(cx, handY, 64);
      }
      return;
    }
    if (variants.spiderCurl) {
      // Spider curl: face-down on an incline bench, arms hang vertical.
      _capsule(_pt(142, 164), _pt(188, 128), 16, palette.bench);
      final hip = _pt(204, 160);
      final shoulder = _pt(150, 122);
      final headP = _pt(132, 108);
      _sideLeg(hip, _pt(224, 182), _pt(228, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final elbow = _pt(150, 152);
      final hand = _pt(_lerp(158, 186, p), _lerp(188, 152, p));
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      _dumbbell(hand, _lerp(1.1, 0.4, p));
      return;
    }
    if (variants.inclineCurl && !variants.preacher) {
      // Incline curl: reclined on a bench, arms hanging behind the torso.
      _capsule(_pt(122, 168), _pt(152, 104), 16, palette.bench);
      final hip = _pt(168, 160);
      final shoulder = _pt(152, 106);
      final headP = _pt(146, 83);
      _rrect(_pt(112, 170), const Size(92, 9), 4, palette.bench);
      _sideLeg(hip, _pt(202, 168), _pt(206, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final elbow = _pt(146, 136);
      final hand = _pt(_lerp(140, 178, p), _lerp(168, 134, p));
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      _dumbbell(hand, _lerp(1.0, 0.35, p));
      return;
    }
    if (variants.ringCurl) {
      // Ring curls: straight body leaning back from hanging rings; the
      // pelican curl is the prone, more horizontal version.
      final pelican = variants.pelicanCurl;
      _capsule(_pt(88, 38), _pt(186, 38), 6, palette.bench);
      _capsule(_pt(104, 38), _pt(104, _floorY), 6, palette.bench);
      final hip = pelican ? _pt(216, 142) : _pt(206, 152);
      final shoulder = pelican ? _pt(152, 126) : _pt(150, 112);
      final headP = pelican ? _pt(130, 118) : _pt(132, 94);
      final ankle = _pt(258, 198);
      _sideLeg(hip, _pt(234, 174), ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final anchor = _pt(136, 38);
      final hand = pelican
          ? _pt(_lerp(166, 148, p), _lerp(152, 124, p))
          : _pt(_lerp(172, 162, p), _lerp(142, 110, p));
      final elbow = pelican
          ? _pt(_lerp(142, 140, p), _lerp(144, 146, p))
          : _pt(_lerp(146, 138, p), _lerp(138, 128, p));
      _arm(shoulder, elbow, hand, forearmTarget: true);
      _cable(hand, anchor);
      _joint(hand, 6, palette.equipment);
      return;
    }
    if (variants.preacher) {
      final hip = _pt(150, 166);
      final shoulder = _pt(162, 106);
      final headP = _pt(166, 84);
      final knee = _pt(192, 176), ankle = _pt(196, _floorY - 2);
      _rrect(_pt(118, 176), const Size(86, 9), 4, palette.bench);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      // incline pad supporting the upper arm
      _capsule(_pt(158, 156), _pt(192, 118), 15, palette.bench);
      final elbow = _pt(190, 124);
      final thetaP = _lerp(0.19, -2.11, p);
      final hand = _pt(
        elbow.dx + 32 * math.sin(thetaP),
        elbow.dy + 32 * math.cos(thetaP),
      );
      _arm(shoulder, elbow, hand, forearmTarget: true);
      _dumbbell(hand, _lerp(1.2, 0.3, p));
      return;
    }
    final cx = _w / 2 - 14;
    final ankle = _pt(cx + 4, _floorY - 4);
    final knee = _pt(cx + 10, 172);
    final hip = _pt(cx + 4, 140);
    final shoulder = _pt(cx + 5, 88);
    _sideLeg(
      _pt(cx - 10, hip.dy),
      _pt(cx - 8, 172),
      _pt(cx - 12, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _head(_pt(cx + 7, 64), side: true);
    final elbow = _pt(cx + 8, 118);
    final thetaD = _lerp(0.2, 2.2, p);
    final hand = _pt(
      elbow.dx + 32 * math.sin(thetaD),
      elbow.dy + 32 * math.cos(thetaD),
    );
    _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
    // Far arm curls in mirror so bilateral curls don't look one-sided.
    final farHand = _pt(_lerp(cx - 2, cx + 28, p), _lerp(166, 122, p));
    _ghostLimb(_pt(cx - 8, 92), _lp(_pt(cx - 8, 92), farHand, 0.55), farHand);
    switch (equipment) {
      case EquipmentType.barbell:
        _barSide(hand, 13);
      case EquipmentType.cable:
        _cable(hand, _pt(cx + 108, 196));
        _pad(hand, 0.4, 16, 10);
      default:
        // Hammer grip keeps a neutral wrist (extra quarter-turn);
        // supinated curls rotate the wrist as the forearm rises.
        final gripExtra =
            (variants.hammerCurl ? 0.8 : 0.0) +
            (variants.supinatedCurl ? 0.9 * p : 0.0);
        // Side view: only the near dumbbell is drawn (far arm is ghosted).
        _dumbbell(hand, _lerp(1.25, 0.35, p) + gripExtra);
    }
  }

  void _triceps() {
    if (variants.lyingTriceps) {
      // Skull crusher (overhead flag set) folds to the forehead; the JM
      // press lowers to the upper chest with elbows tucked.
      final isSkull = variants.overheadTriceps;
      if (variants.smithFrame) {
        // Rails must sit under the bar path of the active branch.
        for (final rx in isSkull ? [104.0, 130.0] : [150.0, 176.0]) {
          _capsule(_pt(rx, 58), _pt(rx, 166), 5, palette.bench);
        }
      }
      _bench(_pt(66, 166), _pt(264, 166), thickness: 7);
      final hip = _pt(190, 158);
      final shoulder = _pt(120, 152);
      final headP = _pt(94, 148);
      _sideLeg(hip, _pt(230, 168), _pt(238, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final elbow = isSkull ? _pt(126, 118) : _pt(138, 122);
      final hand = isSkull
          ? _pt(_lerp(132, 106, p), _lerp(92, 138, p))
          : _pt(_lerp(166, 158, p), _lerp(98, 140, p));
      _arm(shoulder, elbow, hand, upperTarget: true);
      if (equipment == EquipmentType.dumbbell && isSkull) {
        _dumbbell(hand, 0.5);
      } else {
        _barSide(hand, isSkull ? 14 : 17);
      }
      return;
    }
    if (variants.kickback) {
      // Kickback: torso hinged and supported, upper arm pointing back.
      _bench(_pt(100, 178), _pt(192, 178), thickness: 7);
      final hip = _pt(165, 140);
      final shoulder = _pt(206, 112);
      final headP = _pt(223, 100);
      _sideLeg(hip, _pt(140, 170), _pt(126, _floorY - 2));
      _sideLeg(hip, _pt(174, 170), _pt(160, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _arm(shoulder, _pt(190, 146), _pt(174, 174));
      final elbow = _pt(232, 118);
      final hand = _pt(_lerp(228, 264, p), _lerp(154, 116, p));
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      _dumbbell(hand, _lerp(1.3, 0.2, p));
      return;
    }
    if (variants.bodyweightExtension) {
      // Bodyweight extension: inclined straight body, hands on a bench.
      _rrect(_pt(96, 150), const Size(64, 10), 4, palette.bench);
      final hand = _pt(132, 148);
      final shoulder = _pt(_lerp(150, 158, p), _lerp(128, 140, p));
      final headP = _pt(shoulder.dx - 14, shoulder.dy - 12);
      final elbow = _pt(_lerp(129, 127, p), _lerp(150, 158, p));
      final hip = _pt(214, _lerp(162, 172, p));
      final knee = _pt(238, _lerp(180, 188, p));
      final ankle = _pt(258, 200);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _arm(shoulder, elbow, hand, upperTarget: true, forearmTarget: true);
      return;
    }
    final cx = _w / 2;
    final hipY = 154.0, sy = 94.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    if (variants.overheadTriceps) {
      final elL = _pt(cx - 30, sy - 30), elR = _pt(cx + 30, sy - 30);
      final haL = _pt(_lerp(cx - 12, cx - 10, p), _lerp(sy - 14, sy - 66, p));
      final haR = _pt(_lerp(cx + 12, cx + 10, p), _lerp(sy - 14, sy - 66, p));
      _arm(shL, elL, haL, upperTarget: true);
      _arm(shR, elR, haR, upperTarget: true);
      if (variants.cable) {
        _cable(haL, _pt(cx - 28, 28));
        _cable(haR, _pt(cx + 28, 28));
      } else {
        _dumbbell(
          _pt(haL.dx + (haR.dx - haL.dx) / 2, (haL.dy + haR.dy) / 2),
          0.1,
          scale: 1.1,
        );
      }
    } else {
      final elL = _pt(cx - 32, sy + 24), elR = _pt(cx + 32, sy + 24);
      final haL = _pt(cx - 26, _lerp(sy, sy + 52, p));
      final haR = _pt(cx + 26, _lerp(sy, sy + 52, p));
      _arm(shL, elL, haL, upperTarget: true);
      _arm(shR, elR, haR, upperTarget: true);
      if (variants.cable) {
        _cable(haL, _pt(cx - 44, 28));
        _cable(haR, _pt(cx + 44, 28));
      } else {
        _dumbbell(haL, 0.15);
        _dumbbell(haR, -0.15);
      }
    }
  }

  void _lateralRaise() {
    if (variants.luRaise) {
      // Lu raise: prone on an incline bench, arms hang then lift out-back.
      _capsule(_pt(140, 162), _pt(188, 124), 16, palette.bench);
      final hip = _pt(202, 158);
      final shoulder = _pt(154, 122);
      final headP = _pt(136, 108);
      _sideLeg(hip, _pt(220, 180), _pt(224, _floorY - 2));
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final hand = _pt(_lerp(154, 116, p), _lerp(180, 138, p));
      final elbow = _pt(_lerp(152, 136, p), _lerp(152, 132, p));
      _arm(shoulder, elbow, hand, upperTarget: true);
      _dumbbell(hand, 0.4);
      return;
    }
    if (equipment == EquipmentType.machine) {
      // Machine lateral raise: seated, pads lift the outer upper arms.
      final cx = _w / 2;
      final hipY = 164.0, sy = 100.0;
      _rrect(_pt(cx - 52, 174), const Size(104, 9), 4, palette.bench);
      _frontLegs(
        _pt(cx - 16, hipY),
        _pt(cx - 34, 182),
        _pt(cx - 28, _floorY - 2),
        _pt(cx + 16, hipY),
        _pt(cx + 34, 182),
        _pt(cx + 28, _floorY - 2),
      );
      final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
      _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
      _head(_pt(cx, sy - 24));
      final haL = _pt(_lerp(cx - 40, cx - 88, p), _lerp(158, 102, p));
      final haR = _pt(_lerp(cx + 40, cx + 88, p), _lerp(158, 102, p));
      final elL = _pt((shL.dx + haL.dx) / 2, (shL.dy + haL.dy) / 2 + 6);
      final elR = _pt((shR.dx + haR.dx) / 2, (shR.dy + haR.dy) / 2 + 6);
      _arm(shL, elL, haL, upperTarget: true);
      _arm(shR, elR, haR, upperTarget: true);
      _pad(elL, 0.2, 14, 24);
      _pad(elR, -0.2, 14, 24);
      return;
    }
    if (variants.highCableLateral) {
      // High-cable lateral raise: one arm sweeps across from the opposite
      // high pulley while the other hand braces at the hip.
      final cx = _w / 2;
      final hipY = 166.0, sy = 96.0;
      _frontLegs(
        _pt(cx - 17, hipY),
        _pt(cx - 22, 182),
        _pt(cx - 26, _floorY - 4),
        _pt(cx + 17, hipY),
        _pt(cx + 22, 182),
        _pt(cx + 26, _floorY - 4),
      );
      final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
      _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
      _head(_pt(cx, sy - 24));
      _arm(shL, _pt(cx - 32, 130), _pt(cx - 28, 158));
      final haR = _pt(_lerp(cx - 6, cx + 94, p), _lerp(152, 102, p));
      final elR = _pt((shR.dx + haR.dx) / 2, (shR.dy + haR.dy) / 2 + 10);
      _arm(shR, elR, haR, upperTarget: true);
      _cable(haR, _pt(52, 40));
      _pad(haR, -0.2, 16, 10);
      return;
    }
    final cx = _w / 2;
    final hipY = 166.0, sy = 96.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 182), ankL, hipR, _pt(cx + 22, 182), ankR);
    final leanDx = variants.leanAway ? 24.0 : 0.0;
    if (variants.leanAway) {
      _capsule(_pt(cx - 52, 104), _pt(cx - 52, _floorY), 7, palette.bench);
    }
    final shL = _pt(cx - 23 + leanDx, sy + 2),
        shR = _pt(cx + 23 + leanDx, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx + leanDx, sy), shL, shR);
    _head(_pt(cx + leanDx, sy - 24));
    var haL = _pt(_lerp(cx - 30, cx - 84, p), _lerp(166, sy, p));
    final haR = _pt(
      _lerp(cx + 30 + leanDx, cx + 84 + leanDx, p),
      _lerp(166, sy - 3, p),
    );
    var elL = _pt(_lerp(cx - 27, cx - 54, p), _lerp(134, 100, p));
    final elR = _pt(
      _lerp(cx + 27 + leanDx, cx + 54 + leanDx, p),
      _lerp(134, 101, p),
    );
    if (variants.leanAway) {
      haL = _pt(cx - 52, 142);
      elL = _pt(cx - 18, 122);
    }
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    if (equipment == EquipmentType.cable) {
      if (variants.bandLateral) {
        _cable(haL, _pt(cx - 28, _floorY));
        _cable(haR, _pt(cx + 28, _floorY));
      } else {
        _cable(haL, _pt(44, 40));
        _cable(haR, _pt(_w - 44, 40));
      }
    } else if (equipment == EquipmentType.barbell) {
      _barFront(cx, _lerp(176, sy + 2, p), _lerp(44, 90, p));
    } else {
      if (!variants.leanAway) _dumbbell(haL, 0.15);
      _dumbbell(haR, -0.15);
    }
  }

  void _shrug() {
    if (variants.kelso) {
      // Kelso shrug: prone face-down on an incline bench, arms hanging,
      // shoulders retract and elevate.
      _capsule(_pt(148, 166), _pt(196, 128), 16, palette.bench);
      final hip = _pt(206, 162);
      // Kelso: retract and depress — shoulders pinch down and back.
      final shoulder = _pt(160 - p * 6, 122 + p * 4);
      final headP = _pt(142 - p * 3, 110 + p * 2);
      _sideLeg(hip, _pt(222, 182), _pt(226, _floorY - 2));
      _torsoSide(hip, shoulder);
      _capsule(shoulder, _lp(shoulder, headP, 0.7), 8, _target(0.9));
      _head(headP, side: true);
      final hand = _pt(_lerp(160, 156, p), _lerp(176, 178, p));
      _arm(shoulder, _pt(162, 150), hand);
      _dumbbell(hand, 0.2);
      return;
    }
    final cx = _w / 2;
    final hipY = 160.0;
    final sy = _lerp(104, 88, p);
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    // traps: neck-to-shoulder slope highlighted
    _capsule(_pt(cx - 8, sy - 10), shL, 10, _target(0.9));
    _capsule(_pt(cx + 8, sy - 10), shR, 10, _target(0.9));
    // Hands and implement travel up with the shoulders.
    final handY = _lerp(168, 154, p);
    final haL = _pt(cx - 36, handY), haR = _pt(cx + 36, handY);
    _arm(shL, _pt(cx - 34, _lerp(134, 120, p)), haL);
    _arm(shR, _pt(cx + 34, _lerp(134, 120, p)), haR);
    if (equipment == EquipmentType.barbell) {
      _barFront(cx, handY + 4, 74);
    } else if (equipment == EquipmentType.dumbbell) {
      _dumbbell(haL, 0.1);
      _dumbbell(haR, -0.1);
    } else if (equipment == EquipmentType.machine) {
      _pad(haL, 0, 16, 12);
      _pad(haR, 0, 16, 12);
    } else if (variants.cable) {
      _cable(haL, _pt(52, 196));
      _cable(haR, _pt(_w - 52, 196));
    }
  }

  void _dip() {
    final cx = _w / 2;
    final sy = _lerp(92, 108, p);
    final hipY = sy + 50;
    // parallel bars + supports
    _capsule(_pt(cx - 80, 150), _pt(cx - 26, 150), 7, palette.equipment);
    _capsule(_pt(cx + 26, 150), _pt(cx + 80, 150), 7, palette.equipment);
    _capsule(_pt(cx - 74, 150), _pt(cx - 74, _floorY), 6, palette.bench);
    _capsule(_pt(cx + 74, 150), _pt(cx + 74, _floorY), 6, palette.bench);
    if (variants.assistedDip) {
      // Knees supported on the assist pad.
      _rrect(_pt(cx - 34, hipY + 28), const Size(68, 9), 4, palette.equipment);
      _capsule(_pt(cx, hipY + 49), _pt(cx, _floorY), 6, palette.bench);
    }
    final hipL = _pt(cx - 16, hipY), hipR = _pt(cx + 16, hipY);
    final kneeL = _pt(cx - 18, hipY + 24), kneeR = _pt(cx + 18, hipY + 24);
    final ankL = _pt(cx + 6, hipY + 44), ankR = _pt(cx - 6, hipY + 44);
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR);
    final shL = _pt(cx - 24, sy + 2), shR = _pt(cx + 24, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _capsule(_pt(cx - 15, sy + 16), _pt(cx + 15, sy + 16), 8, _target(0.9));
    _head(_pt(cx, sy - 24));
    final haL = _pt(cx - 52, 150), haR = _pt(cx + 52, 150);
    final elL = _pt(_lerp(cx - 38, cx - 54, p), _lerp(122, 119, p));
    final elR = _pt(_lerp(cx + 38, cx + 54, p), _lerp(122, 119, p));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    if (variants.weighted) {
      // Belt plate hanging between the crossed feet.
      _joint(_pt(cx, math.min(ankL.dy + 4, 196.0)), 10, palette.equipment);
    }
  }

  void _pushUp() {
    final hand = _pt(142, 196);
    final shoulder = _pt(_lerp(158, 160, p), _lerp(130, 148, p));
    final headP = _pt(shoulder.dx - 16, shoulder.dy - 10);
    final elbow = _pt(_lerp(150, 134, p), _lerp(164, 172, p));
    final hip = _pt(222, _lerp(158, 172, p));
    final knee = _pt(248, _lerp(180, 190, p));
    final ankle = _pt(272, 202);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 4),
      _pt(knee.dx - 7, knee.dy - 2),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    _arm(shoulder, elbow, hand);
    _capsule(shoulder, _lp(shoulder, hip, 0.24), 8, _target(0.85));
    _ghostLimb(
      _pt(shoulder.dx - 6, shoulder.dy - 5),
      _pt(elbow.dx - 6, elbow.dy - 4),
      _pt(hand.dx - 6, hand.dy),
    );
  }

  void _calfRaise() {
    if (equipment == EquipmentType.machine &&
        !variants.seated &&
        !variants.donkeyCalf) {
      // Standing calf machine: yoke across the traps, heels off the platform.
      final hip = _pt(172, _lerp(118, 114, p));
      final shoulder = _pt(174, _lerp(70, 66, p));
      final headP = _pt(176, _lerp(48, 44, p));
      final knee = _pt(174, _lerp(152, 148, p));
      final ankle = _pt(174, _lerp(196, 190, p));
      final toe = _pt(192, 200);
      _capsule(_pt(134, 74), _pt(134, _floorY), 9, palette.bench);
      _capsule(_pt(216, 74), _pt(216, _floorY), 9, palette.bench);
      _rrect(_pt(122, 196), const Size(110, 8), 3, palette.bench);
      _sideLeg(
        _pt(hip.dx - 8, hip.dy - 2),
        _pt(knee.dx - 8, knee.dy),
        _pt(ankle.dx - 8, ankle.dy),
        color: palette.ghost,
      );
      _sideLeg(hip, knee, ankle, calfTarget: true);
      _torsoSide(hip, shoulder);
      _rrect(_pt(148, 56), const Size(54, 11), 5, palette.equipment);
      _head(headP, side: true);
      _arm(shoulder, _pt(186, 96), _pt(184, 120));
      _capsule(ankle, toe, 7, palette.shoe);
      return;
    }
    if (variants.donkeyCalf) {
      // Donkey calf raise: torso hinged ~90° and supported, heels rise.
      final hip = _pt(150, _lerp(108, 104, p));
      final shoulder = _pt(198, 102);
      final headP = _pt(216, 98);
      final knee = _pt(154, _lerp(152, 148, p));
      final ankle = _pt(158, _lerp(194, 190, p));
      final toe = _pt(176, 200);
      _rrect(_pt(106, 196), const Size(104, 8), 3, palette.bench);
      _capsule(_pt(196, 104), _pt(198, 150), 12, palette.bench);
      _sideLeg(hip, knee, ankle, calfTarget: true);
      _torsoSide(hip, shoulder);
      _rrect(_pt(140, 90), const Size(44, 10), 4, palette.equipment);
      _head(headP, side: true);
      _arm(shoulder, _pt(200, 128), _pt(198, 152));
      _capsule(ankle, toe, 7, palette.shoe);
      return;
    }
    if (variants.seated) {
      final hip = _pt(150, 152);
      final shoulder = _pt(148, 100);
      final headP = _pt(150, 78);
      final knee = _pt(204, _lerp(154, 150, p));
      final ankle = _pt(208, _lerp(196, 190, p));
      _rrect(_pt(104, 164), const Size(96, 9), 4, palette.bench);
      _rrect(_pt(186, 198), const Size(64, 6), 3, palette.bench);
      _capsule(_pt(118, 164), _pt(118, _floorY), 7, palette.bench);
      _sideLeg(
        _pt(hip.dx - 7, hip.dy - 2),
        _pt(knee.dx - 7, knee.dy),
        _pt(ankle.dx - 7, ankle.dy),
        color: palette.ghost,
      );
      _sideLeg(hip, knee, ankle, calfTarget: true);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _rrect(_pt(178, 134), const Size(52, 10), 4, palette.equipment);
      _capsule(ankle, _pt(224, 198), 7, palette.shoe);
      return;
    }
    final hip = _pt(166, _lerp(116, 110, p));
    final shoulder = _pt(168, _lerp(58, 52, p));
    final headP = _pt(171, _lerp(36, 30, p));
    final knee = _pt(170, _lerp(154, 150, p));
    final ankle = _pt(169, _lerp(196, 190, p));
    final toe = _pt(186, 198);
    _rrect(_pt(118, 196), const Size(102, 8), 3, palette.bench);
    _sideLeg(
      _pt(hip.dx - 8, hip.dy - 2),
      _pt(knee.dx - 8, knee.dy),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle, calfTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(172, 116);
    _arm(shoulder, _pt(172, 90), hand);
    if (equipment == EquipmentType.dumbbell) {
      _dumbbell(hand, 0.15);
      _dumbbell(_pt(158, 118), 0.15);
    }
    _capsule(ankle, toe, 7, palette.shoe);
  }

  void _legExtension() {
    if (variants.bandLegExtension) {
      // Seated band leg extension: band looped at the ankle, anchored low
      // behind the seat; no machine pad or backrest.
      final hip = _pt(150, 158);
      final shoulder = _pt(142, 104);
      final headP = _pt(136, 82);
      final knee = _pt(206, 160);
      final ankle = _pt(_lerp(210, 252, p), _lerp(198, 164, p));
      _rrect(_pt(102, 166), const Size(92, 9), 4, palette.bench);
      _sideLeg(hip, knee, ankle, thighTarget: true);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _cable(ankle, _pt(100, 196));
      _shoe(ankle, 1);
      return;
    }
    final hip = _pt(150, 158);
    final shoulder = _pt(140, 104);
    final headP = _pt(134, 82);
    final knee = _pt(206, 160);
    final ankle = _pt(_lerp(210, 246, p), _lerp(198, 160, p));
    _rrect(_pt(102, 166), const Size(92, 9), 4, palette.bench);
    _capsule(_pt(114, 166), _pt(128, 112), 13, palette.bench);
    _capsule(_pt(122, 175), _pt(122, _floorY), 7, palette.bench);
    _sideLeg(
      _pt(hip.dx - 7, hip.dy - 2),
      _pt(knee.dx - 7, knee.dy),
      _pt(ankle.dx - 7, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final pad = _lp(knee, ankle, 0.78);
    _pad(
      pad,
      math.atan2(ankle.dy - knee.dy, ankle.dx - knee.dx) + math.pi / 2,
      12,
      26,
    );
    _shoe(ankle, 1);
  }

  void _legCurl() {
    if (variants.bandHamstring) {
      // Standing band hamstring curl: heel curls to the glute against a
      // low front anchor; support leg planted.
      final hip = _pt(165, 128);
      final shoulder = _pt(168, 76);
      final headP = _pt(170, 54);
      final kneeW = _pt(_lerp(176, 184, p), _lerp(162, 168, p));
      final ankleW = _pt(_lerp(182, 148, p), _lerp(198, 150, p));
      _sideLeg(hip, _pt(170, 165), _pt(170, _floorY - 2));
      _sideLeg(hip, kneeW, ankleW, thighTarget: true);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _arm(shoulder, _pt(172, 112), _pt(174, 138));
      _cable(ankleW, _pt(258, 196));
      return;
    }
    if (variants.seated) {
      final hip = _pt(150, 158);
      final shoulder = _pt(140, 104);
      final headP = _pt(134, 82);
      final knee = _pt(206, 160);
      final ankle = _pt(_lerp(250, 212, p), _lerp(164, 196, p));
      _rrect(_pt(102, 166), const Size(92, 9), 4, palette.bench);
      _capsule(_pt(114, 166), _pt(128, 112), 13, palette.bench);
      _sideLeg(hip, knee, ankle, thighTarget: true);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      _pad(_lp(knee, ankle, 0.8), 0.4, 12, 24);
      _shoe(ankle, 1);
      return;
    }
    final hip = _pt(182, 152);
    final shoulder = _pt(116, 150);
    final headP = _pt(94, 146);
    final knee = _pt(226, 154);
    final ankle = _pt(_lerp(264, 234, p), _lerp(158, 190, p));
    _bench(_pt(66, 162), _pt(268, 162), thickness: 7);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 4),
      _pt(knee.dx - 7, knee.dy - 2),
      _pt(ankle.dx - 7, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    _pad(_lp(knee, ankle, 0.85), 0.2, 12, 22);
    final hand = _pt(112, 198);
    _arm(shoulder, _pt(116, 178), hand);
  }

  void _legAbduction() {
    if (variants.standingAbduction) {
      // Standing plate abduction: upright, one leg lifts out to the side
      // with a plate squeezed between the feet.
      final cx = _w / 2;
      final hipY = 150.0, sy = 94.0;
      final lift = _lerp(0, 42, p);
      final hipL = _pt(cx - 16, hipY), hipR = _pt(cx + 16, hipY);
      final ankL = _pt(cx - 24, _floorY - 4);
      final ankR = _pt(cx + 22 + lift, _floorY - 4 - lift * 1.1);
      final kneeR = _pt((hipR.dx + ankR.dx) / 2, (hipR.dy + ankR.dy) / 2);
      _capsule(_pt(cx - 78, 120), _pt(cx - 78, _floorY), 7, palette.bench);
      _frontLegs(
        hipL,
        _pt(cx - 22, 176),
        ankL,
        hipR,
        kneeR,
        ankR,
        quadTarget: false,
      );
      _capsule(_lp(hipR, kneeR, 0.2), _lp(hipR, kneeR, 0.9), 8, _target(0.9));
      final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
      _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
      _head(_pt(cx, sy - 24));
      _arm(shL, _pt(cx - 52, 122), _pt(cx - 78, 128));
      _arm(shR, _pt(cx + 34, 126), _pt(cx + 32, 156));
      // Plate clamped at the working foot, carried sideways with the leg.
      _pad(_pt(ankR.dx - 12, ankR.dy - 6), 0.25, 18, 30);
      return;
    }
    final cx = _w / 2;
    final hipY = 150.0, sy = 94.0;
    final spread = _lerp(0, 34, p);
    final hipL = _pt(cx - 16, hipY), hipR = _pt(cx + 16, hipY);
    final ankL = _pt(cx - 12 - spread, _floorY - 2),
        ankR = _pt(cx + 12 + spread, _floorY - 2);
    final kneeL = _pt((hipL.dx + ankL.dx) / 2, 176),
        kneeR = _pt((hipR.dx + ankR.dx) / 2, 176);
    _rrect(_pt(cx - 48, 160), const Size(96, 9), 4, palette.bench);
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR, quadTarget: true);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    final haL = _pt(cx - 34, 158), haR = _pt(cx + 34, 158);
    _arm(shL, _pt(cx - 32, 126), haL);
    _arm(shR, _pt(cx + 32, 126), haR);
    _pad(_pt(kneeL.dx - 12, kneeL.dy), 0.2, 10, 24);
    _pad(_pt(kneeR.dx + 12, kneeR.dy), -0.2, 10, 24);
  }

  void _crunch() {
    if (variants.bicycle) {
      final hip = _pt(206, 184);
      final shoulder = _pt(_lerp(168, 182, p), _lerp(176, 146, p));
      final headP = _pt(_lerp(150, 174, p), _lerp(168, 130, p));
      _capsule(_pt(96, 198), _pt(272, 198), 5, palette.bench);
      // Legs pedal at constant segment lengths: bent (238,158)/(230,196)
      // swaps with extended (248,180)/(282,192).
      final kneeA = _pt(_lerp(238, 248, p), _lerp(158, 180, p));
      final ankleA = _pt(_lerp(230, 282, p), _lerp(196, 192, p));
      final kneeB = _pt(_lerp(248, 238, p), _lerp(180, 158, p));
      final ankleB = _pt(_lerp(282, 230, p), _lerp(192, 196, p));
      _sideLeg(
        _pt(hip.dx - 5, hip.dy - 2),
        kneeB,
        ankleB,
        color: palette.ghost,
      );
      _sideLeg(hip, kneeA, ankleA);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(hip, shoulder, 0.35),
        _lp(hip, shoulder, 0.7),
        8,
        _target(0.9),
      );
      _head(headP, side: true);
      _arm(
        shoulder,
        _pt(shoulder.dx - 22, shoulder.dy + 4),
        _pt(headP.dx - 8, headP.dy + 5),
      );
      return;
    }
    if (variants.kneelingCrunch) {
      // Kneeling cable crunch: face the stack, curl ribs to pelvis.
      final hip = _pt(178, 152);
      final shoulder = _pt(_lerp(188, 218, p), _lerp(96, 114, p));
      final headP = _pt(_lerp(194, 234, p), _lerp(74, 104, p));
      final knee = _pt(176, 198), ankle = _pt(130, 200);
      _capsule(_pt(104, 200), _pt(246, 200), 5, palette.bench);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(hip, shoulder, 0.3),
        _lp(hip, shoulder, 0.72),
        8,
        _target(0.9),
      );
      _head(headP, side: true);
      final hand = _lp(shoulder, headP, 0.55);
      _arm(shoulder, _pt(shoulder.dx + 8, shoulder.dy - 4), hand);
      _cable(hand, _pt(84, 42));
      return;
    }
    if (variants.machineCrunch) {
      // Seated machine crunch: flex forward against the pad stack.
      final hip = _pt(178, 164);
      final shoulder = _pt(_lerp(164, 216, p), _lerp(104, 120, p));
      final headP = _pt(_lerp(160, 230, p), _lerp(82, 106, p));
      final knee = _pt(212, 170), ankle = _pt(214, _floorY - 2);
      _capsule(_pt(146, 168), _pt(138, 104), 15, palette.bench);
      _rrect(_pt(128, 172), const Size(84, 9), 4, palette.equipment);
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(hip, shoulder, 0.3),
        _lp(hip, shoulder, 0.72),
        8,
        _target(0.9),
      );
      _head(headP, side: true);
      _pad(_pt(shoulder.dx - 4, shoulder.dy + 2), 0.3, 14, 20);
      _arm(
        shoulder,
        _pt(shoulder.dx + 16, shoulder.dy + 8),
        _pt(shoulder.dx - 4, shoulder.dy + 2),
      );
      return;
    }
    final hip = _pt(206, 182);
    final shoulder = _pt(_lerp(164, 180, p), _lerp(178, 138, p));
    final headP = _pt(_lerp(146, 170, p), _lerp(170, 120, p));
    final knee = _pt(236, 158), ankle = _pt(248, 196);
    _capsule(_pt(96, 198), _pt(268, 198), 5, palette.bench);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 3),
      _pt(knee.dx - 7, knee.dy),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _capsule(
      _lp(hip, shoulder, 0.35),
      _lp(hip, shoulder, 0.7),
      8,
      _target(0.9),
    );
    _head(headP, side: true);
    final hand = _lp(shoulder, hip, 0.42);
    _arm(shoulder, _lp(shoulder, hand, 0.5) + const Offset(6, 8), hand);
    if (variants.plateCrunch) {
      // Plate held flat on the chest.
      _pad(hand, -0.7, 30, 18);
    }
    if (variants.cable) _cable(hand, _pt(88, 36));
  }

  void _hangingRaise() {
    final cx = _w / 2;
    const barY = 44.0;
    _capsule(_pt(52, barY), _pt(_w - 52, barY), 6, palette.equipment);
    _capsule(_pt(52, barY), _pt(52, 22), 6, palette.bench);
    _capsule(_pt(_w - 52, barY), _pt(_w - 52, 22), 6, palette.bench);
    final sy = _lerp(100, 94, p);
    final hipY = sy + 50;
    final shL = _pt(cx - 25, sy), shR = _pt(cx + 25, sy);
    final haL = _pt(cx - 42, barY), haR = _pt(cx + 42, barY);
    final elL = _pt(cx - 38, (sy + barY) / 2),
        elR = _pt(cx + 38, (sy + barY) / 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _capsule(
      _pt(cx - 13, hipY - 16),
      _pt(cx + 13, hipY - 16),
      10,
      _target(0.9),
    );
    _head(_pt(cx, sy - 24));
    _arm(shL, elL, haL);
    _arm(shR, elR, haR);
    final hipL = _pt(cx - 14, hipY), hipR = _pt(cx + 14, hipY);
    Offset kneeOf(double s) => variants.straightLegs
        ? _pt(cx + s * 14, _lerp(hipY + 24, hipY + 8, p))
        : _pt(cx + s * _lerp(16, 20, p), _lerp(hipY + 22, hipY + 6, p));
    Offset ankleOf(double s) => variants.straightLegs
        ? _pt(cx + s * 13, _lerp(_floorY - 2, hipY + 14, p))
        : _pt(cx + s * 10, _lerp(_floorY - 2, hipY + 36, p));
    _frontLegs(hipL, kneeOf(-1), ankleOf(-1), hipR, kneeOf(1), ankleOf(1));
  }

  void _generic() {
    final cx = _w / 2;
    final hipY = 158.0, sy = 98.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 182), ankL, hipR, _pt(cx + 22, 182), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    final haL = _pt(cx - 30, _lerp(168, 102, p));
    final haR = _pt(cx + 30, _lerp(168, 102, p));
    final elL = _pt(cx - 36, _lerp(134, 130, p));
    final elR = _pt(cx + 36, _lerp(134, 130, p));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    switch (equipment) {
      case EquipmentType.barbell:
        _barFront(cx, _lerp(168, 118, p), 72);
      case EquipmentType.machine:
        _pad(haL, 0, 16, 20);
        _pad(haR, 0, 16, 20);
      case EquipmentType.cable:
        _cable(haL, _pt(cx - 60, 36));
        _cable(haR, _pt(cx + 60, 36));
      case EquipmentType.bodyweight:
        break;
      case EquipmentType.dumbbell:
        _dumbbell(haL, 0.1);
        _dumbbell(haR, -0.1);
    }
  }

  // ---------------------------------------------------------- new templates

  void _uprightRow() {
    final cx = _w / 2;
    final hipY = 152.0, sy = 96.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _capsule(_pt(cx - 9, sy - 8), shL, 9, _target(0.9));
    _capsule(_pt(cx + 9, sy - 8), shR, 9, _target(0.9));
    _head(_pt(cx, sy - 24));
    final barY = _lerp(154, 106, p);
    final grip = variants.cable ? 14.0 : 28.0;
    final haL = _pt(cx - grip, barY), haR = _pt(cx + grip, barY);
    final elL = _pt(_lerp(cx - 36, cx - 52, p), _lerp(130, 94, p));
    final elR = _pt(_lerp(cx + 36, cx + 52, p), _lerp(130, 94, p));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    if (variants.cable) {
      _cable(haL, _pt(cx - 34, 32));
      _cable(haR, _pt(cx + 34, 32));
      _pad(_pt(cx, barY), 0, 36, 12);
    } else if (equipment == EquipmentType.dumbbell) {
      _dumbbell(haL, 0.15);
      _dumbbell(haR, -0.15);
    } else {
      _barFront(cx, barY, 66);
    }
  }

  void _facePull() {
    final cx = _w / 2;
    final hipY = 164.0, sy = 100.0;
    // seated on a bench facing the cable stack
    _rrect(_pt(cx - 50, 176), const Size(100, 9), 4, palette.bench);
    final hipL = _pt(cx - 16, hipY), hipR = _pt(cx + 16, hipY);
    final kneeL = _pt(cx - 30, 182), kneeR = _pt(cx + 30, 182);
    final ankL = _pt(cx - 28, _floorY - 2), ankR = _pt(cx + 28, _floorY - 2);
    _frontLegs(hipL, kneeL, ankL, hipR, kneeR, ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    final haL = _pt(_lerp(cx - 20, cx - 28, p), _lerp(122, 100, p));
    final haR = _pt(_lerp(cx + 20, cx + 28, p), _lerp(122, 100, p));
    final elL = _pt(_lerp(cx - 38, cx - 54, p), _lerp(120, 98, p));
    final elR = _pt(_lerp(cx + 38, cx + 54, p), _lerp(120, 98, p));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    _cable(haL, _pt(cx - 10, 36));
    _cable(haR, _pt(cx + 10, 36));
    _pad(_pt(cx, (haL.dy + haR.dy) / 2), 0, 56, 12);
  }

  void _reverseFly() {
    if (variants.ringCurl) {
      // Ring rear-delt fly: hinged torso, rings sweep out and back.
      _capsule(_pt(88, 38), _pt(208, 38), 6, palette.bench);
      _capsule(_pt(100, 38), _pt(100, _floorY), 6, palette.bench);
      final hip = _pt(165, 145);
      final shoulder = _pt(205, 108);
      final headP = _pt(222, 96);
      final knee = _pt(172, 170), ankle = _pt(168, _floorY - 4);
      _sideLeg(
        _pt(hip.dx - 7, hip.dy - 2),
        _pt(knee.dx - 7, knee.dy),
        _pt(ankle.dx - 8, ankle.dy),
        color: palette.ghost,
      );
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final hand = _pt(_lerp(215, 160, p), _lerp(150, 132, p));
      final elbow = _pt(_lerp(218, 182, p), _lerp(128, 120, p));
      _arm(shoulder, elbow, hand, upperTarget: true);
      _cable(hand, _pt(162, 38));
      _joint(hand, 6, palette.equipment);
      return;
    }
    if (variants.cable) {
      // Standing cable reverse fly: hinged torso, hands sweep out and back.
      final hip = _pt(165, 145);
      final shoulder = _pt(205, 108);
      final headP = _pt(222, 96);
      final knee = _pt(172, 170), ankle = _pt(168, _floorY - 4);
      _sideLeg(
        _pt(hip.dx - 7, hip.dy - 2),
        _pt(knee.dx - 7, knee.dy),
        _pt(ankle.dx - 8, ankle.dy),
        color: palette.ghost,
      );
      _sideLeg(hip, knee, ankle);
      _torsoSide(hip, shoulder);
      _head(headP, side: true);
      final hand = _pt(_lerp(215, 160, p), _lerp(150, 132, p));
      final elbow = _pt(_lerp(218, 182, p), _lerp(128, 120, p));
      _arm(shoulder, elbow, hand, upperTarget: true);
      _cable(hand, _pt(258, 92));
      _pad(hand, 0.3, 16, 10);
      return;
    }
    // Chest-supported dumbbell reverse fly on an incline bench.
    _capsule(_pt(138, 164), _pt(190, 124), 16, palette.bench);
    final hip = _pt(204, 160);
    final shoulder = _pt(152, 122);
    final headP = _pt(134, 108);
    _sideLeg(hip, _pt(222, 182), _pt(226, _floorY - 2));
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(_lerp(150, 108, p), _lerp(172, 138, p));
    final elbow = _pt(_lerp(146, 128, p), _lerp(148, 128, p));
    _arm(shoulder, elbow, hand, upperTarget: true);
    _dumbbell(hand, 0.4);
  }

  void _lyingLegRaise() {
    final hip = _pt(205, 184);
    final shoulder = _pt(138, 180);
    final headP = _pt(118, 176);
    final knee = _pt(_lerp(248, 222, p), _lerp(190, 142, p));
    final ankle = _pt(_lerp(286, 228, p), _lerp(194, 100, p));
    _capsule(_pt(92, 198), _pt(282, 198), 5, palette.bench);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 3),
      _pt(knee.dx - 7, knee.dy),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _capsule(hip, shoulder, 15, palette.shirt);
    _capsule(
      _lp(hip, shoulder, 0.3),
      _lp(hip, shoulder, 0.68),
      8,
      _target(0.9),
    );
    _head(headP, side: true);
    _arm(shoulder, _pt(160, 186), _pt(192, 190));
  }

  void _nordicCurl() {
    final knee = _pt(202, 194);
    final ang = _lerp(0.05, 0.92, p);
    final hip = _pt(knee.dx + math.sin(ang) * 56, knee.dy - math.cos(ang) * 56);
    final shoulder = _pt(
      hip.dx + math.sin(ang) * 52,
      hip.dy - math.cos(ang) * 52,
    );
    final headP = _pt(
      shoulder.dx + math.sin(ang) * 18 + 3,
      shoulder.dy - math.cos(ang) * 18,
    );
    final ankle = _pt(252, 198);
    _rrect(_pt(172, 194), const Size(66, 9), 4, palette.bench);
    _rrect(_pt(244, 182), const Size(14, 18), 4, palette.equipment);
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _lp(hip, shoulder, 0.25) + const Offset(12, 4);
    _arm(shoulder, _lp(shoulder, hand, 0.5) + const Offset(0, 6), hand);
  }

  void _hyperextension() {
    if (variants.fortyFiveHyperextension) {
      // 45° bench: pad inclined, legs locked along it, torso extends inline.
      _capsule(_pt(140, 196), _pt(216, 136), 15, palette.bench);
      _capsule(_pt(212, 140), _pt(212, _floorY), 7, palette.bench);
      final hip = _pt(210, 140);
      final shoulder = _pt(_lerp(154, 166, p), _lerp(172, 98, p));
      final headP = _pt(
        shoulder.dx + (shoulder.dx - hip.dx) * 0.3,
        shoulder.dy + (shoulder.dy - hip.dy) * 0.3,
      );
      _sideLeg(hip, _pt(182, 166), _pt(156, 192), thighTarget: true);
      _torsoSide(hip, shoulder);
      _capsule(
        _lp(hip, shoulder, 0.05),
        _lp(hip, shoulder, 0.3),
        8,
        _target(0.85),
      );
      _head(headP, side: true);
      final hand = _lp(hip, shoulder, 0.45) + const Offset(-6, 8);
      _arm(shoulder, _pt(shoulder.dx + 6, shoulder.dy + 16), hand);
      return;
    }
    _bench(_pt(82, 168), _pt(222, 168), thickness: 8);
    _capsule(_pt(214, 158), _pt(214, 172), 10, palette.equipment);
    final hip = _pt(212, 158);
    // Torso pivots at the hips: hanging flexed -> extended up and back.
    final shoulder = _pt(_lerp(150, 170, p), _lerp(184, 110, p));
    final headP = _pt(
      shoulder.dx + (shoulder.dx - hip.dx) * 0.3,
      shoulder.dy + (shoulder.dy - hip.dy) * 0.3,
    );
    final knee = _pt(246, 178), ankle = _pt(266, 200);
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _capsule(
      _lp(hip, shoulder, 0.05),
      _lp(hip, shoulder, 0.3),
      8,
      _target(0.85),
    );
    _head(headP, side: true);
    final hand = _lp(hip, shoulder, 0.45) + const Offset(-6, 8);
    _arm(shoulder, _pt(shoulder.dx + 6, shoulder.dy + 16), hand);
    // Hooked foot: toes point down along the pad, not flat on the floor.
    _capsule(ankle, _pt(ankle.dx + 6, ankle.dy + 12), 7, palette.shoe);
  }

  void _sissySquat() {
    final ankle = _pt(186, 190);
    final toe = _pt(202, 202);
    final knee = _pt(_lerp(202, 228, p), _lerp(150, 164, p));
    final hip = _pt(_lerp(184, 196, p), _lerp(104, 132, p));
    final shoulder = _pt(hip.dx - _lerp(6, 36, p), hip.dy - _lerp(52, 40, p));
    final headP = _pt(
      shoulder.dx - _lerp(2, 14, p),
      shoulder.dy - _lerp(20, 16, p),
    );
    _rrect(_pt(168, 196), const Size(36, 8), 3, palette.bench);
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(_lerp(212, 248, p), _lerp(96, 122, p));
    _arm(
      shoulder,
      _pt((shoulder.dx + hand.dx) / 2, (shoulder.dy + hand.dy) / 2),
      hand,
    );
    _capsule(ankle, toe, 7, palette.shoe);
  }

  void _stepUp() {
    _rrect(_pt(196, 168), const Size(72, 36), 6, palette.bench);
    final hip = _pt(_lerp(174, 210, p), _lerp(112, 92, p));
    final shoulder = _pt(hip.dx + 6, hip.dy - 44);
    final headP = _pt(shoulder.dx + 4, shoulder.dy - 22);
    final frontKnee = _pt(_lerp(206, 222, p), _lerp(140, 128, p));
    final frontAnkle = _pt(228, 164);
    final backKnee = _pt(_lerp(152, 188, p), _lerp(160, 140, p));
    final backAnkle = _pt(_lerp(138, 172, p), _lerp(200, 180, p));
    _sideLeg(
      _pt(hip.dx - 8, hip.dy - 2),
      _pt(backKnee.dx - 6, backKnee.dy),
      _pt(backAnkle.dx - 6, backAnkle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, backKnee, backAnkle);
    _sideLeg(hip, frontKnee, frontAnkle, thighTarget: true);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(hip.dx + 8, hip.dy + 18);
    _arm(shoulder, _pt(hip.dx + 14, hip.dy - 16), hand);
    if (equipment == EquipmentType.dumbbell) _dumbbell(hand, 0.15);
  }

  void _singleLegSquat() {
    final ankle = _pt(165, _floorY - 4);
    final knee = _pt(_lerp(168, 200, p), _lerp(152, 172, p));
    final hip = _pt(_lerp(166, 178, p), _lerp(110, 138, p));
    final shoulder = _pt(hip.dx + _lerp(10, 22, p), hip.dy - 52);
    final headP = _pt(shoulder.dx + 4, shoulder.dy - 22);
    final freeKnee = _pt(_lerp(205, 225, p), _lerp(150, 140, p));
    final freeAnkle = _pt(_lerp(248, 262, p), _lerp(148, 138, p));
    _sideLeg(hip, knee, ankle, thighTarget: true);
    _sideLeg(hip, freeKnee, freeAnkle);
    _torsoSide(hip, shoulder);
    _head(headP, side: true);
    final hand = _pt(_lerp(215, 248, p), _lerp(100, 122, p));
    _arm(
      shoulder,
      _pt((shoulder.dx + hand.dx) / 2, (shoulder.dy + hand.dy) / 2 + 4),
      hand,
    );
    _arm(
      shoulder,
      _pt(shoulder.dx - 2, shoulder.dy + 20),
      _pt(hip.dx + 2, hip.dy + 14),
    );
  }

  void _pikePushUp() {
    final hand = _pt(148, 196);
    final shoulder = _pt(_lerp(160, 164, p), _lerp(124, 140, p));
    final headP = _pt(shoulder.dx - 12, shoulder.dy - 12);
    final elbow = _pt(_lerp(144, 142, p), _lerp(158, 166, p));
    final hip = _pt(205, _lerp(138, 146, p));
    final knee = _pt(222, _lerp(172, 178, p));
    final ankle = _pt(240, 200);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 4),
      _pt(knee.dx - 7, knee.dy - 2),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _capsule(shoulder, _lp(shoulder, hip, 0.3), 8, _target(0.85));
    _head(headP, side: true);
    _arm(shoulder, elbow, hand, upperTarget: true);
  }

  void _pullover() {
    if (variants.bandPullover) {
      // Standing band pullover: arms sweep from overhead down to thighs.
      final cx = _w / 2;
      final hipY = 156.0, sy = 98.0;
      final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
      final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
      _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
      final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
      _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
      _capsule(_pt(cx - 14, sy + 8), _pt(cx - 13, hipY - 8), 7, _target(0.9));
      _capsule(_pt(cx + 14, sy + 8), _pt(cx + 13, hipY - 8), 7, _target(0.9));
      _head(_pt(cx, sy - 24));
      final haL = _pt(_lerp(cx - 36, cx - 30, p), _lerp(52, 166, p));
      final haR = _pt(_lerp(cx + 36, cx + 30, p), _lerp(52, 166, p));
      final elL = _pt((shL.dx + haL.dx) / 2 - 14, (shL.dy + haL.dy) / 2 + 10);
      final elR = _pt((shR.dx + haR.dx) / 2 + 14, (shR.dy + haR.dy) / 2 + 10);
      _arm(shL, elL, haL);
      _arm(shR, elR, haR);
      _cable(haL, _pt(cx - 44, 40));
      _cable(haR, _pt(cx + 44, 40));
      return;
    }
    // Supine dumbbell pullover across a bench.
    _bench(_pt(68, 166), _pt(262, 166), thickness: 7);
    final hip = _pt(188, 158);
    final shoulder = _pt(120, 152);
    final headP = _pt(96, 148);
    final knee = _pt(232, 168), ankle = _pt(240, _floorY - 2);
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _capsule(
      _lp(shoulder, hip, 0.08),
      _lp(shoulder, hip, 0.4),
      8,
      _target(0.85),
    );
    _head(headP, side: true);
    final hand = _pt(_lerp(158, 102, p), _lerp(116, 112, p));
    final elbow = _lp(shoulder, hand, 0.5);
    _arm(shoulder, elbow, hand, upperTarget: true);
    if (equipment == EquipmentType.cable) {
      _cable(hand, _pt(84, 60));
      _pad(hand, 0.4, 16, 10);
    } else {
      _dumbbell(hand, _lerp(0.3, 1.2, p));
    }
  }

  void _plank() {
    final bob = math.sin(p * math.pi) * 2;
    final hand = _pt(150, 194);
    final shoulder = _pt(158, 126 + bob);
    final headP = _pt(140, 112 + bob);
    // Shoulder-hip-knee-ankle on one straight line (no hip peak).
    final hip = _pt(214, 164 + bob);
    final knee = _pt(238, 182 + bob);
    final ankle = _pt(262, 200);
    _capsule(_pt(96, 198), _pt(272, 198), 5, palette.bench);
    _sideLeg(
      _pt(hip.dx - 6, hip.dy - 4),
      _pt(knee.dx - 7, knee.dy - 2),
      _pt(ankle.dx - 8, ankle.dy),
      color: palette.ghost,
    );
    _sideLeg(hip, knee, ankle);
    _torsoSide(hip, shoulder);
    _capsule(
      _lp(hip, shoulder, 0.25),
      _lp(hip, shoulder, 0.75),
      8,
      _target(0.9),
    );
    _head(headP, side: true);
    _arm(shoulder, _pt(152, 166 + bob), hand);
    _ghostLimb(
      _pt(shoulder.dx - 6, shoulder.dy - 5),
      _pt(146, 164 + bob),
      _pt(hand.dx - 6, hand.dy),
    );
  }

  void _deadBug() {
    final hip = _pt(202, 184);
    final shoulder = _pt(140, 180);
    final headP = _pt(120, 176);
    // Opposite arm + leg extend low while the other pair stays tabletop:
    // far leg held tabletop (knee up, shin horizontal forward).
    final kneeA = _pt(_lerp(230, 236, p), _lerp(156, 188, p));
    final ankleA = _pt(_lerp(222, 272, p), _lerp(118, 190, p));
    final kneeB = _pt(216, 146);
    final ankleB = _pt(252, 140);
    _capsule(_pt(92, 198), _pt(272, 198), 5, palette.bench);
    _sideLeg(_pt(hip.dx - 5, hip.dy - 3), kneeB, ankleB, color: palette.ghost);
    _sideLeg(hip, kneeA, ankleA);
    _capsule(hip, shoulder, 15, palette.shirt);
    _capsule(
      _lp(hip, shoulder, 0.3),
      _lp(hip, shoulder, 0.68),
      8,
      _target(0.9),
    );
    _head(headP, side: true);
    final handA = _pt(_lerp(152, 112, p), _lerp(118, 164, p));
    _arm(
      shoulder,
      _pt((shoulder.dx + handA.dx) / 2, (shoulder.dy + handA.dy) / 2),
      handA,
    );
    _ghostLimb(shoulder, _pt(132, 148), _pt(146, 122));
  }

  void _frontRaise() {
    final cx = _w / 2;
    final hipY = 160.0, sy = 98.0;
    final hipL = _pt(cx - 17, hipY), hipR = _pt(cx + 17, hipY);
    final ankL = _pt(cx - 26, _floorY - 4), ankR = _pt(cx + 26, _floorY - 4);
    _frontLegs(hipL, _pt(cx - 22, 180), ankL, hipR, _pt(cx + 22, 180), ankR);
    final shL = _pt(cx - 23, sy + 2), shR = _pt(cx + 23, sy + 2);
    _torsoFront(_pt(cx, hipY), _pt(cx, sy), shL, shR);
    _head(_pt(cx, sy - 24));
    final haL = _pt(_lerp(cx - 30, cx - 32, p), _lerp(168, 108, p));
    final haR = _pt(_lerp(cx + 30, cx + 32, p), _lerp(168, 108, p));
    final elL = _pt(_lerp(cx - 34, cx - 36, p), _lerp(140, 120, p));
    final elR = _pt(_lerp(cx + 34, cx + 36, p), _lerp(140, 120, p));
    _arm(shL, elL, haL, upperTarget: true);
    _arm(shR, elR, haR, upperTarget: true);
    if (equipment == EquipmentType.barbell) {
      _barFront(cx, _lerp(172, 104, p), 58);
    } else if (equipment == EquipmentType.cable) {
      _cable(haL, _pt(cx - 70, 196));
      _cable(haR, _pt(cx + 70, 196));
    } else {
      _dumbbell(haL, 0.15);
      _dumbbell(haR, -0.15);
    }
  }
}

extension _EquipmentMotionX on EquipmentType {
  bool get isBarbellLike =>
      this == EquipmentType.barbell || this == EquipmentType.machine;
}
