import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'equipment.dart';
import 'exercise_profile.dart';
import 'models.dart';
import 'training_block.dart';

/// The kind of decision the autoprogression engine made.
enum AutoAction {
  initial,
  addReps,
  expandRepRange,
  loadJump,
  hold,
  adjustDown,
  deload,
  plannedDeload,
  maxLoadEffort,
  effortStep,
  maxLoadReps,
  maxLoadHeld,
  repeatIncomplete,
  repeatMissingData,
  repeatMixedWeights,
}

enum AutoTone { info, positive, caution, equipment }

enum AutoGrade { largeMiss, smallMiss, hold, smallProgress, largeProgress }

/// One line in the "why this target" explanation.
class AutoReason extends Equatable {
  const AutoReason({
    required this.title,
    required this.detail,
    this.tone = AutoTone.info,
  });

  final String title;
  final String detail;
  final AutoTone tone;

  factory AutoReason.fromJson(Map<String, dynamic> json) {
    final rawTone = json['tone'];
    return AutoReason(
      title: json['title'] as String? ?? '',
      detail: json['detail'] as String? ?? '',
      tone: AutoTone.values.firstWhere(
        (tone) => tone.name == rawTone,
        orElse: () => AutoTone.info,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'title': title,
    'detail': detail,
    'tone': tone.name,
  };

  @override
  List<Object?> get props => [title, detail, tone];
}

AutoReason _gradeReason(AutoGrade grade, AutoAction action) {
  final detail = switch (grade) {
    AutoGrade.largeMiss => 'The session fell well below target.',
    AutoGrade.smallMiss => 'The session was one rep under target.',
    AutoGrade.hold => 'The session landed near target without a clear move.',
    AutoGrade.smallProgress =>
      action == AutoAction.loadJump
          ? 'The session cleared the progress benchmark and earned a load increase.'
          : action == AutoAction.maxLoadHeld
          ? 'The session earned a progression, but the rep ceiling at max load is reached.'
          : 'The session earned a one-rep progression.',
    AutoGrade.largeProgress =>
      action == AutoAction.loadJump
          ? 'The session cleared the progress benchmark and earned a load increase.'
          : action == AutoAction.maxLoadHeld
          ? 'The session earned a progression, but the rep ceiling at max load is reached.'
          : 'The session earned a two-rep progression.',
  };
  final tone = switch (grade) {
    AutoGrade.largeMiss => AutoTone.caution,
    AutoGrade.smallMiss => AutoTone.caution,
    AutoGrade.hold => AutoTone.info,
    AutoGrade.smallProgress => AutoTone.positive,
    AutoGrade.largeProgress => AutoTone.positive,
  };
  return AutoReason(
    title: 'Grade',
    detail: '${grade.name}: $detail',
    tone: tone,
  );
}

enum AutoWarningKind {
  equipment,
  repRange,
  noOptimalTarget,
  dataQuality,
  mixedLoads,
  stalled,
}

/// A suggested repair for a progression warning.
class AutoFix extends Equatable {
  const AutoFix({required this.label, this.detail});

  final String label;
  final String? detail;

  factory AutoFix.fromJson(Map<String, dynamic> json) {
    return AutoFix(
      label: json['label'] as String? ?? '',
      detail: json['detail'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'label': label,
    if (detail != null) 'detail': detail,
  };

  @override
  List<Object?> get props => [label, detail];
}

/// A smart-progression warning that the UI can show with fix suggestions.
class AutoWarning extends Equatable {
  const AutoWarning({
    required this.title,
    required this.detail,
    this.kind = AutoWarningKind.dataQuality,
    this.tone = AutoTone.caution,
    this.fixes = const [],
  });

  final String title;
  final String detail;
  final AutoWarningKind kind;
  final AutoTone tone;
  final List<AutoFix> fixes;

  factory AutoWarning.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind'] as String?;
    final rawTone = json['tone'] as String?;
    final rawFixes = json['fixes'];
    final fixes = <AutoFix>[];
    if (rawFixes is List) {
      for (final raw in rawFixes) {
        if (raw is Map) {
          fixes.add(AutoFix.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return AutoWarning(
      title: json['title'] as String? ?? '',
      detail: json['detail'] as String? ?? '',
      kind: AutoWarningKind.values.firstWhere(
        (kind) => kind.name == rawKind,
        orElse: () => AutoWarningKind.dataQuality,
      ),
      tone: AutoTone.values.firstWhere(
        (tone) => tone.name == rawTone,
        orElse: () => AutoTone.caution,
      ),
      fixes: fixes,
    );
  }

  Map<String, Object?> toJson() => {
    'title': title,
    'detail': detail,
    'kind': kind.name,
    'tone': tone.name,
    'fixes': [for (final fix in fixes) fix.toJson()],
  };

  @override
  List<Object?> get props => [title, detail, kind, tone, fixes];
}

/// RIR-adjusted estimated one-rep max for one working set.
///
/// Effective reps = reps + RIR, clamped to 15. The clamp matters: typical
/// working sets (e.g. 10 reps at RIR 3) exceed the classic 10-rep Epley
/// domain, and returning zero for them excluded most normal sessions from
/// the trend history — leaving only unusually hard, low-rep sets to feed
/// predictions (a selection bias). Clamping at 15 effective reps understates
/// very high-rep sets instead of discarding them, which keeps the trend
/// representative while remaining conservative. Zero (bodyweight with no
/// added load) is not a meaningful e1RM and returns zero.
double rirAdjustedE1Rm({
  required double weight,
  required int reps,
  required int rir,
}) {
  if (!weight.isFinite || weight <= 0 || reps <= 0 || rir < 0) return 0;
  final effectiveReps = math.min(15, math.max(1, reps + rir));
  return weight * (1 + effectiveReps / 30);
}

/// Epley estimate used for descriptive charts and personal records.
///
/// Identical to [rirAdjustedE1Rm]: both accept normal 8–12 rep working sets
/// and clamp very high-rep sets at 15 effective reps, so a 20-rep set
/// understates rather than inflates the estimate. Charts therefore show the
/// same strength signal the progression engine trends.
double displayE1Rm({
  required double weight,
  required int reps,
  required int rir,
}) {
  return rirAdjustedE1Rm(weight: weight, reps: reps, rir: rir);
}

/// One completed session's strength signal for an exercise.
///
/// The best set is used for load decisions; the median set is used to judge
/// how consistent the session was. Both are built from RIR-adjusted e1RMs.
class PerformancePoint extends Equatable {
  const PerformancePoint({
    required this.date,
    required this.bestE1rm,
    required this.medianE1rm,
    required this.topWeight,
    required this.topReps,
    required this.topRir,
    required this.sets,
  });

  final DateTime date;
  final double bestE1rm;
  final double medianE1rm;
  final double topWeight;
  final int topReps;
  final int topRir;
  final int sets;

  @override
  List<Object?> get props => [
    date,
    bestE1rm,
    medianE1rm,
    topWeight,
    topReps,
    topRir,
    sets,
  ];
}

/// A persisted, human-readable trace of why a target was chosen.
class AutoExplanation extends Equatable {
  const AutoExplanation({
    required this.headline,
    required this.summary,
    this.reasons = const [],
    this.warnings = const [],
    this.benchmark,
    this.equipmentNote,
  });

  final String headline;
  final String summary;
  final List<AutoReason> reasons;
  final List<AutoWarning> warnings;

  /// A transparent readout such as
  /// "Set 1: 9 + 2 = 11 vs 10 · Set 2: 8 + 2 = 10 vs 10".
  final String? benchmark;
  final String? equipmentNote;

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() => {
    'headline': headline,
    'summary': summary,
    'reasons': [for (final reason in reasons) reason.toJson()],
    if (warnings.isNotEmpty)
      'warnings': [for (final warning in warnings) warning.toJson()],
    if (benchmark != null) 'benchmark': benchmark,
    if (equipmentNote != null) 'equipmentNote': equipmentNote,
  };

  factory AutoExplanation.fromJson(Map<String, dynamic> json) {
    final reasons = <AutoReason>[];
    final rawReasons = json['reasons'];
    if (rawReasons is List) {
      for (final raw in rawReasons) {
        if (raw is Map) {
          reasons.add(AutoReason.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    final warnings = <AutoWarning>[];
    final rawWarnings = json['warnings'];
    if (rawWarnings is List) {
      for (final raw in rawWarnings) {
        if (raw is Map) {
          warnings.add(AutoWarning.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return AutoExplanation(
      headline: json['headline'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      reasons: reasons,
      warnings: warnings,
      benchmark: json['benchmark'] as String?,
      equipmentNote: json['equipmentNote'] as String?,
    );
  }

  static AutoExplanation? decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AutoExplanation.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // A corrupt trace should never block a workout.
    }
    return null;
  }

  @override
  List<Object?> get props => [
    headline,
    summary,
    reasons,
    warnings,
    benchmark,
    equipmentNote,
  ];
}

/// One set's prescribed weight, reps and RIR.
class AutoSetTarget extends Equatable {
  const AutoSetTarget({
    required this.setNumber,
    required this.reps,
    required this.rir,
    this.weight,
  });

  final int setNumber;
  final double? weight;
  final int reps;
  final int rir;

  AutoSetTarget copyWith({
    int? setNumber,
    double? weight,
    bool clearWeight = false,
    int? reps,
    int? rir,
  }) {
    return AutoSetTarget(
      setNumber: setNumber ?? this.setNumber,
      weight: clearWeight ? null : (weight ?? this.weight),
      reps: reps ?? this.reps,
      rir: rir ?? this.rir,
    );
  }

  Map<String, Object?> toJson() => {
    'set': setNumber,
    if (weight != null) 'weight': weight,
    'reps': reps,
    'rir': rir,
  };

  factory AutoSetTarget.fromJson(Map<String, dynamic> json) {
    return AutoSetTarget(
      setNumber: (json['set'] as num?)?.toInt() ?? 1,
      weight: (json['weight'] as num?)?.toDouble(),
      reps: (json['reps'] as num?)?.toInt() ?? 1,
      rir: (json['rir'] as num?)?.toInt() ?? 2,
    );
  }

  @override
  List<Object?> get props => [setNumber, weight, reps, rir];
}

/// The complete next prescription for one exercise.
class AutoPrescription extends Equatable {
  const AutoPrescription({
    required this.action,
    this.grade,
    required this.nextWeight,
    required this.sets,
    required this.failureCount,
    required this.atMaxLoad,
    required this.effortPhase,
    required this.explanation,
    this.confidence = 0,
    this.trendE1rm,
    this.rirOverride,
  });

  final AutoAction action;
  final AutoGrade? grade;
  final double? nextWeight;
  final List<AutoSetTarget> sets;
  final int failureCount;
  final bool atMaxLoad;
  final int effortPhase;
  final AutoExplanation explanation;

  /// 0–1 confidence in the strength trend. Low confidence means the engine
  /// keeps changes conservative; it is surfaced in the why sheet.
  final double confidence;

  /// RIR-adjusted best-set e1RM trend used for predicted-rep load selection.
  final double? trendE1rm;

  /// One-session RIR target replacing the block ramp for the next session.
  ///
  /// Block mode's weekly ramp is otherwise authoritative (the repository
  /// preview overwrites stored RIRs with the current week's target), so a
  /// deliberate session-level easing — a large-miss repeat at RIR 2 — must be
  /// carried explicitly or it is silently discarded. Null means no override.
  final int? rirOverride;

  List<int> get nextReps => [for (final set in sets) set.reps];

  List<int> get nextRirs => [for (final set in sets) set.rir];

  int get rirTarget => sets.isEmpty ? 2 : sets.first.rir;

  bool get loadIncreased => action == AutoAction.loadJump;

  bool get deloaded =>
      action == AutoAction.deload || action == AutoAction.plannedDeload;

  @override
  List<Object?> get props => [
    action,
    grade,
    nextWeight,
    sets,
    failureCount,
    atMaxLoad,
    effortPhase,
    explanation,
    confidence,
    trendE1rm,
    rirOverride,
  ];
}

/// A quiet in-session change to the remaining sets of the current exercise.
class AutoAdjustment extends Equatable {
  const AutoAdjustment({
    required this.changed,
    required this.original,
    required this.adjusted,
    required this.headline,
    required this.detail,
    required this.reason,
  });

  final bool changed;
  final AutoSetTarget original;
  final AutoSetTarget adjusted;
  final String headline;
  final String detail;
  final String reason;

  int get repsDelta => adjusted.reps - original.reps;

  @override
  List<Object?> get props => [
    changed,
    original,
    adjusted,
    headline,
    detail,
    reason,
  ];
}

/// Shared assessment of whether the next achievable load is jumpable.
///
/// Computed identically by the block and legacy branches (they differ only
/// in the RIR used for the rep prediction); keeping it in one place prevents
/// the two copies from drifting apart.
class _JumpAssessment {
  const _JumpAssessment({
    required this.ratio,
    required this.predictedAtNext,
    required this.predictedNextReps,
    required this.needsRepExtension,
    required this.predictionText,
  });

  /// Fractional size of the jump, `(next - current) / current` (1.0 from
  /// bodyweight, where there is no denominator).
  final double ratio;

  /// Raw (unrounded) predicted reps at the next load, or null when no
  /// reliable prediction exists.
  final double? predictedAtNext;

  final int? predictedNextReps;

  /// True when the heavier load is not yet justified and reps should be
  /// added at the current load first.
  final bool needsRepExtension;

  final String predictionText;
}

/// Overload's MacroFactor-style autoprogression engine.
///
/// The engine is deliberately pure Dart and deterministic. It compares each
/// completed set against the midpoint of the prescribed rep range plus the
/// target RIR, then chooses the smallest honest change:
///
/// 1. Add a rep at the same load when the rep range still has room.
/// 2. Expand the rep range a little when the next plate jump is coarse.
/// 3. Add the next achievable load only when that jump is proportionate.
/// 4. At the equipment maximum, periodize RIR down and then progress reps.
/// 5. Trim one load step immediately on a clear miss (reps unchanged);
///    deload after repeated misses, or when no lighter load exists.
class AutoProgressionEngine {
  const AutoProgressionEngine(this.inventory);

  final EquipmentInventory inventory;

  static const int minRir = 0;
  static const int maxRir = 6;
  static const int startingRir = 3;
  static const int maxRepExtension = 5;
  static const int coarseJumpRepExtension = 2;
  static const double _epsilon = 0.0001;
  static const double _minimumPredictionConfidence = 0.25;

  int midpoint(int repMin, int repMax) {
    final low = math.max(1, repMin);
    final high = math.max(low, repMax);
    return ((low + high) / 2).round();
  }

  int rirForPhase(int phase) {
    return math.max(minRir, startingRir - phase.clamp(0, 3));
  }

  /// Snap a load to the closest achievable load at or below the requested
  /// weight, or the lightest available load when the request is too small.
  double? normalizeLoad(EquipmentType equipment, double? weight) {
    if (weight == null) return null;
    return inventory.ladderFor(equipment).normalizeLoad(weight);
  }

  int _targetRir({
    required BlockContext? block,
    required int effortPhase,
    required int deloadCooldown,
    required int startingRir,
    required bool reentryMode,
  }) {
    if (reentryMode) return 4;
    if (block != null) {
      if (deloadCooldown > 0) return 3;
      return math.max(minRir, math.min(maxRir, block.targetRir));
    }
    return rirForPhase(effortPhase);
  }

  /// The first target for an exercise. The lifter only supplies a starting
  /// weight; the engine starts in the middle of the range at RIR 3.
  AutoPrescription initialPrescription({
    required EquipmentType equipment,
    required int plannedSets,
    required int repMin,
    required int repMax,
    required double? startingWeight,
    int? targetRir,
    ExerciseProfile profile = ExerciseProfile.generic,
    BlockContext? block,
    bool reentryMode = false,
  }) {
    final count = math.max(1, plannedSets);
    final low = math.max(1, repMin);
    final high = math.max(low, repMax);
    final mid = midpoint(low, high);
    final isDeload = block?.isDeload == true;
    final rir = _clampRir(
      reentryMode || isDeload
          ? 4
          : (block?.targetRir ?? targetRir ?? startingRir),
    );
    final startReps = isDeload
        ? low
        : reentryMode
        ? math.max(low, math.min(high, 8))
        : mid;
    final weight = normalizeLoad(
      equipment,
      equipment == EquipmentType.bodyweight
          ? (startingWeight ?? 0.0)
          : startingWeight,
    );
    final atMax = _isAtMaxLoad(equipment, weight);
    final hasWeight = equipment == EquipmentType.bodyweight || weight != null;

    final targets = <AutoSetTarget>[
      for (var index = 0; index < count; index++)
        AutoSetTarget(
          setNumber: index + 1,
          weight: weight,
          reps: startReps,
          rir: rir,
        ),
    ];

    return AutoPrescription(
      action: AutoAction.initial,
      nextWeight: weight,
      sets: targets,
      failureCount: 0,
      atMaxLoad: atMax,
      effortPhase: 0,
      explanation: AutoExplanation(
        headline: hasWeight
            ? 'Start at ${_weightLabel(weight)} × $startReps'
            : 'Set a starting weight',
        summary: hasWeight
            ? (isDeload
                  ? 'The planned deload starts at the bottom of your '
                        '$low–$high range at RIR 4. Keep the load easy; this week '
                        'does not feed progression.'
                  : reentryMode
                  ? 'Welcome back. Start with no more than 8 reps at RIR 4 '
                        'while you rebuild a training rhythm.'
                  : 'Begin around the middle of your $low–$high range, leaving '
                        '$rir ${rir == 1 ? 'rep' : 'reps'} in reserve. Log what you '
                        'actually do and Overload adjusts from there.')
            : 'Enter a starting weight once. Overload remembers it and builds '
                  'every later target from it.',
        reasons: [
          AutoReason(
            title: 'Rep range',
            detail: isDeload
                ? 'Your target range is $low–$high reps. The deload starts at '
                      '$low reps.'
                : 'Your target range is $low–$high reps. Starting in the '
                      'middle leaves room to add reps before adding load.',
          ),
          AutoReason(
            title: 'Effort',
            detail:
                'RIR $rir means stop with $rir '
                '${rir == 1 ? 'rep' : 'reps'} still in reserve. The real RIR '
                'you log is what drives the next target.',
          ),
          AutoReason(
            title: 'Exercise model',
            detail: '${profile.label}. ${profile.fatigueNote}',
          ),
          if (block != null)
            AutoReason(
              title: 'Block',
              detail: isDeload
                  ? 'Week ${block.week} of ${block.lengthWeeks} is the '
                        'planned deload.'
                  : 'Week ${block.week} of ${block.lengthWeeks} targets '
                        'RIR ${block.targetRir}.',
            ),
          if (reentryMode)
            AutoReason(
              title: 'Return after a break',
              detail:
                  'The first sessions back use $startReps reps at RIR 4, and '
                  'the load is stepped down one achievable step for the '
                  'first of them. This is a conservative re-entry '
                  'heuristic, not a tested detraining formula.',
              tone: AutoTone.caution,
            ),
          if (isDeload)
            AutoReason(
              title: 'Planned deload',
              detail:
                  'This week does not feed progression. Use RIR 4 and the '
                  'same load.',
              tone: AutoTone.caution,
            ),
          if (atMax)
            AutoReason(
              title: 'Equipment maximum',
              detail:
                  '${_weightLabel(weight)} is your heaviest available '
                  'load. Overload will progress reps instead of load.',
              tone: AutoTone.equipment,
            ),
        ],
        equipmentNote: _equipmentNote(equipment),
      ),
    );
  }

  /// Calculate the next prescription after a completed (or partially
  /// completed) workout.
  AutoPrescription nextPrescription({
    required EquipmentType equipment,
    required int plannedSets,
    required int repMin,
    required int repMax,
    required double? previousWeight,
    required List<int> previousTargetReps,
    required List<int> previousTargetRirs,
    required List<SetLog> lastSets,
    required int failureCount,
    required int effortPhase,
    List<PerformancePoint> history = const [],
    ExerciseProfile profile = ExerciseProfile.generic,
    BlockContext? block,
    int deloadCooldown = 0,
    bool reentryMode = false,
  }) {
    final count = math.max(1, plannedSets);
    final low = math.max(1, repMin);
    final high = math.max(low, repMax);
    final mid = midpoint(low, high);
    final phase = effortPhase.clamp(0, 3);
    final nextRir = _targetRir(
      block: block,
      effortPhase: phase,
      deloadCooldown: deloadCooldown,
      startingRir: startingRir,
      reentryMode: reentryMode,
    );

    final ordered = [...lastSets]
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
    final workingOrdered = ordered.where((set) => !set.isWarmup).toList();
    final sessionReps = _fitInts(
      [for (final set in workingOrdered) set.targetReps],
      count,
      previousTargetReps.isEmpty ? mid : previousTargetReps.last,
      1,
      high + profile.maxRepExtension,
    );
    final sessionRirs = _fitInts(
      [for (final set in workingOrdered) set.targetRir],
      count,
      previousTargetRirs.isEmpty ? nextRir : previousTargetRirs.last,
      minRir,
      maxRir,
    );

    final completed = ordered
        .where((set) => set.completed && !set.isWarmup)
        .toList();
    double? firstCompletedWeight() {
      for (final set in completed) {
        final weight = set.actualWeight ?? set.targetWeight;
        if (weight != null) return weight;
      }
      return null;
    }

    final fallbackWeight = normalizeLoad(
      equipment,
      previousWeight ?? firstCompletedWeight(),
    );
    final note = _equipmentNote(equipment);
    var currentBestE1rm = equipment == EquipmentType.bodyweight
        ? null
        : _bestE1Rm(completed);
    var trendE1rm = _trendE1Rm(history, currentBestE1rm);
    var confidence = _confidence(history, currentBestE1rm);
    final trendSessionCount = math.min(history.length, 6) + 1;
    final trendReasons = <AutoReason>[];
    void rebuildTrendReasons() {
      trendReasons
        ..clear()
        ..addAll([
          if (trendE1rm != null && history.isNotEmpty)
            AutoReason(
              title: 'Trend',
              detail:
                  'Best-set e1RM is about ${_formatWeight(trendE1rm)} kg '
                  'across the last $trendSessionCount sessions. Confidence '
                  '${(confidence * 100).round()}%.',
            ),
          AutoReason(
            title: 'Exercise model',
            detail: '${profile.label}. ${profile.fatigueNote}',
          ),
        ]);
    }

    rebuildTrendReasons();

    AutoPrescription hold({
      required AutoAction action,
      AutoGrade? grade,
      required double? weight,
      required List<int> reps,
      required List<int> rirs,
      required int nextFailureCount,
      required int nextPhase,
      required AutoExplanation explanation,
      int? rirOverride,
    }) {
      final gradedExplanation = grade == null
          ? explanation
          : AutoExplanation(
              headline: explanation.headline,
              summary: explanation.summary,
              reasons: [
                ...explanation.reasons,
                if (!explanation.reasons.any(
                  (reason) => reason.title == 'Grade',
                ))
                  _gradeReason(grade, action),
              ],
              warnings: explanation.warnings,
              benchmark: explanation.benchmark,
              equipmentNote: explanation.equipmentNote,
            );
      return AutoPrescription(
        action: action,
        grade: grade,
        nextWeight: weight,
        sets: [
          for (var index = 0; index < count; index++)
            AutoSetTarget(
              setNumber: index + 1,
              weight: weight,
              reps: reps[index],
              rir: rirs[index],
            ),
        ],
        failureCount: nextFailureCount,
        atMaxLoad: _isAtMaxLoad(equipment, weight),
        effortPhase: nextPhase,
        explanation: gradedExplanation,
        confidence: confidence,
        trendE1rm: trendE1rm,
        rirOverride: rirOverride,
      );
    }

    if (completed.length < count) {
      final done = completed.length;
      return hold(
        action: AutoAction.repeatIncomplete,
        weight: fallbackWeight,
        reps: sessionReps,
        rirs: sessionRirs,
        nextFailureCount: block?.isDeload == true ? 0 : failureCount,
        nextPhase: block != null ? 0 : phase,
        explanation: AutoExplanation(
          headline: 'Repeat the target',
          summary: block?.isDeload == true
              ? 'This is a planned deload week. Finish the easy sets when you '
                    'can; fatigue and effort state are reset for the next block.'
              : done == 0
              ? 'No working sets were logged. Overload keeps this target.'
              : '$done of $count working sets were logged. Overload keeps the '
                    'target until the exercise is complete.',
          reasons: [
            AutoReason(
              title: 'Incomplete exercise',
              detail:
                  'Progression is calculated from a full set of working '
                  'sets. Finish the remaining sets before the target moves.',
              tone: AutoTone.caution,
            ),
          ],
          equipmentNote: note,
        ),
      );
    }

    final invalidPerformance = completed.any((set) {
      final weight = set.actualWeight;
      final reps = set.actualReps;
      final rir = set.actualRir;
      if (weight == null ||
          !weight.isFinite ||
          weight < 0 ||
          reps == null ||
          reps <= 0 ||
          rir == null ||
          rir < minRir ||
          rir > maxRir) {
        return true;
      }
      final left = set.leftWeight;
      final right = set.rightWeight;
      if (left != null || right != null) {
        // Unilateral sets store the mean of the two sides in actualWeight,
        // which may not itself sit on the equipment ladder. Validate each
        // recorded side against the ladder and that actualWeight is their
        // mean, since actualWeight drives the load math.
        if (left == null || right == null) return true;
        if (!left.isFinite || left < 0 || !right.isFinite || right < 0) {
          return true;
        }
        if ((weight - (left + right) / 2).abs() > _epsilon) return true;
        final normalizedLeft = normalizeLoad(equipment, left);
        final normalizedRight = normalizeLoad(equipment, right);
        return normalizedLeft == null ||
            (normalizedLeft - left).abs() > _epsilon ||
            normalizedRight == null ||
            (normalizedRight - right).abs() > _epsilon;
      }
      final normalized = normalizeLoad(equipment, weight);
      return normalized == null || (normalized - weight).abs() > _epsilon;
    });
    // Working rows must be numbered consecutively after the warm-up block,
    // and the completed working sets must be exactly those rows.
    final warmupNumbers =
        ordered
            .where((set) => set.isWarmup)
            .map((set) => set.setNumber)
            .toList()
          ..sort();
    final workingNumbers = workingOrdered.map((set) => set.setNumber).toList()
      ..sort();
    final completedNumbers = completed.map((set) => set.setNumber).toList()
      ..sort();
    final validWarmupNumbers = [
      for (var index = 0; index < warmupNumbers.length; index++)
        warmupNumbers[index] == index + 1,
    ].every((value) => value);
    final workingStart = warmupNumbers.length + 1;
    final validWorkingNumbers =
        workingNumbers.length == count &&
        [
          for (var index = 0; index < workingNumbers.length; index++)
            workingNumbers[index] == workingStart + index,
        ].every((value) => value);
    final completedMatchesWorking =
        completedNumbers.length == workingNumbers.length &&
        [
          for (var index = 0; index < completedNumbers.length; index++)
            completedNumbers[index] == workingNumbers[index],
        ].every((value) => value);
    final unexpectedSetCount =
        completed.length != count ||
        !validWarmupNumbers ||
        !validWorkingNumbers ||
        !completedMatchesWorking;

    if (invalidPerformance || unexpectedSetCount) {
      return hold(
        action: AutoAction.repeatMissingData,
        weight: fallbackWeight,
        reps: sessionReps,
        rirs: sessionRirs,
        nextFailureCount: block?.isDeload == true ? 0 : failureCount,
        nextPhase: block != null ? 0 : phase,
        explanation: AutoExplanation(
          headline: 'Hold until the data is complete',
          summary:
              'At least one completed set is missing valid load, reps, or RIR, '
              'or the working-set count is inconsistent. Overload will not '
              'guess at performance.',
          reasons: [
            AutoReason(
              title: 'Missing or invalid data',
              detail:
                  'Re-open the set and record the actual load, reps, and RIR. '
                  'Loads must match your equipment inventory.',
              tone: AutoTone.caution,
            ),
          ],
          equipmentNote: note,
        ),
      );
    }

    final rawWeight = completed.first.actualWeight!;
    final weight = normalizeLoad(equipment, rawWeight) ?? rawWeight;
    final firstHasSides =
        completed.first.leftWeight != null &&
        completed.first.rightWeight != null;
    final mixedLoads = completed.any((set) {
      if ((set.actualWeight! - rawWeight).abs() > _epsilon) return true;
      final hasSides = set.leftWeight != null && set.rightWeight != null;
      if (hasSides != firstHasSides) return true;
      if (!firstHasSides) return false;
      return (set.leftWeight! - completed.first.leftWeight!).abs() > _epsilon ||
          (set.rightWeight! - completed.first.rightWeight!).abs() > _epsilon;
    });
    if (mixedLoads) {
      return hold(
        action: AutoAction.repeatMixedWeights,
        weight: fallbackWeight,
        reps: sessionReps,
        rirs: sessionRirs,
        nextFailureCount: block?.isDeload == true ? 0 : failureCount,
        nextPhase: block != null ? 0 : phase,
        explanation: AutoExplanation(
          headline: 'Hold this target',
          summary:
              'Working sets used different loads. Overload keeps one honest '
              'prescription instead of letting the heaviest set hide misses.',
          reasons: [
            AutoReason(
              title: 'Mixed loads',
              detail:
                  'Use the same prescribed load for every working set, or '
                  'record this as a manual session and review the next target.',
              tone: AutoTone.caution,
            ),
          ],
          equipmentNote: note,
        ),
      );
    }

    final analysisSets = completed;
    final analysisCount = analysisSets.length;
    final targetReps = <int>[
      for (final set in analysisSets) set.originalTargetReps ?? set.targetReps,
    ];
    final targetRirs = <int>[
      for (final set in analysisSets) set.originalTargetRir ?? set.targetRir,
    ];
    final actualReps = <int>[for (final set in analysisSets) set.actualReps!];
    final actualRirs = <int>[for (final set in analysisSets) set.actualRir!];
    final averageActualRir = actualRirs.reduce((a, b) => a + b) / analysisCount;
    final noiseDeadband = averageActualRir >= 4 || high > 12 ? 2.0 : 1.0;
    final largeMissThreshold = noiseDeadband + 0.5;

    var targetDeltaTotal = 0;
    var benchmarkDeltaTotal = 0;
    var positiveTargetSets = 0;
    final benchmarkDeltas = <int>[];
    for (var index = 0; index < analysisCount; index++) {
      final targetScore = targetReps[index] + targetRirs[index];
      final actualScore = actualReps[index] + actualRirs[index];
      final targetDelta = actualScore - targetScore;
      // Benchmark anchor: the midpoint, capped at the prescribed reps. When
      // the prescription is below the midpoint (the bottom-of-range reset
      // after a load jump, or a trimmed target), the benchmark is the
      // prescription itself, so performing exactly as prescribed counts as
      // meeting the benchmark instead of stalling at the same target forever.
      // When the prescription is above the midpoint, the midpoint remains
      // the (easier) consistency anchor.
      final benchmarkScore =
          math.min(mid, targetReps[index]) + targetRirs[index];
      final benchmarkDelta = actualScore - benchmarkScore;
      targetDeltaTotal += targetDelta;
      benchmarkDeltaTotal += benchmarkDelta;
      benchmarkDeltas.add(benchmarkDelta);
      if (targetDelta >= 0) positiveTargetSets++;
    }
    final averageTargetDelta = targetDeltaTotal / analysisCount;
    final averageBenchmarkDelta = benchmarkDeltaTotal / analysisCount;
    final bestBenchmarkDelta = benchmarkDeltas.reduce((a, b) => a > b ? a : b);
    final positiveBenchmarkSets = benchmarkDeltas
        .where((delta) => delta >= 0)
        .length;
    final requiredBenchmarkSets = math.max(1, (analysisCount * 0.6).ceil());
    final consistentProgress =
        bestBenchmarkDelta >= 0 &&
        positiveBenchmarkSets >= requiredBenchmarkSets;

    final benchmark = _benchmarkText(analysisSets, mid);
    final firstSummary = _firstSetSummary(analysisSets.first, mid);
    currentBestE1rm = equipment == EquipmentType.bodyweight
        ? null
        : _bestE1Rm(analysisSets);
    trendE1rm = _trendE1Rm(history, currentBestE1rm);
    confidence = _confidence(history, currentBestE1rm);
    rebuildTrendReasons();
    final dataWarnings = <AutoWarning>[
      if (actualRirs.any((rir) => rir >= maxRir))
        const AutoWarning(
          title: 'Open-ended RIR',
          detail:
              'At least one set was logged at RIR 6, which means “6 or '
              'more.” Overload scores it conservatively, so the progress '
              'signal may understate your effort.',
          kind: AutoWarningKind.dataQuality,
          tone: AutoTone.caution,
          fixes: [
            AutoFix(label: 'Log RIR 5 or lower when you can estimate it'),
            AutoFix(label: 'Repeat the target if the set felt much easier'),
          ],
        ),
      if (history.length >= 2 && confidence < 0.3)
        const AutoWarning(
          title: 'Noisy strength trend',
          detail:
              'Recent best-set e1RMs vary widely, so the next change is '
              'kept conservative.',
          kind: AutoWarningKind.dataQuality,
          tone: AutoTone.caution,
          fixes: [
            AutoFix(label: 'Repeat the target until the trend stabilizes'),
            AutoFix(label: 'Log RIR consistently'),
          ],
        ),
      if (block != null && nextRir <= 0)
        const AutoWarning(
          title: 'RIR 0 target',
          detail:
              'This block week targets RIR 0. Keep the load stable and '
              'use the planned deload that follows.',
          kind: AutoWarningKind.stalled,
          tone: AutoTone.caution,
        ),
    ];

    List<AutoWarning> warningList([AutoWarning? extra]) => [
      ...dataWarnings,
      ?extra,
    ];

    // One achievable step down from the current load, or null at the
    // lightest load. Used to correct a clear miss immediately (one step,
    // reps unchanged) instead of repeating a target the lifter
    // demonstrably could not hit — MacroFactor-style adherence-neutral
    // correction rather than a strike system.
    double? oneStepDown() {
      final stepped = inventory.ladderFor(equipment).previousLoad(weight);
      if (stepped == null || stepped >= weight - _epsilon) return null;
      return stepped;
    }

    AutoPrescription deloadPrescription({AutoGrade? grade}) {
      double? deload;
      deload = inventory
          .ladderFor(equipment)
          .deloadLoad(weight, factor: profile.deloadFactor);
      final nextWeight = deload ?? weight;
      final resetReps = List<int>.filled(count, low);
      final resetRirs = List<int>.filled(count, reentryMode ? 4 : startingRir);
      final canDeload = deload != null && deload < weight - _epsilon;
      return hold(
        action: AutoAction.deload,
        grade: grade,
        weight: nextWeight,
        reps: resetReps,
        rirs: resetRirs,
        nextFailureCount: 0,
        nextPhase: 0,
        explanation: AutoExplanation(
          headline: canDeload
              ? 'Deload to ${_weightLabel(nextWeight)}'
              : 'Reset the effort',
          summary: canDeload
              ? 'Two sessions in a row fell below target. Overload drops to '
                    '${_weightLabel(nextWeight)} and resets to $low reps at '
                    'RIR ${resetRirs.first}.'
              : 'Two sessions in a row fell below target, but no safely '
                    'lighter load is available. Overload resets to $low reps at RIR '
                    '${resetRirs.first} to rebuild.',
          reasons: [
            AutoReason(
              title: 'Two misses',
              detail:
                  'The last two sessions were below the prescribed '
                  'performance. A short reset is smaller than continuing to '
                  'grind the same target.',
              tone: AutoTone.caution,
            ),
            AutoReason(
              title: 'Deload size',
              detail: canDeload
                  ? 'The next lighter achievable load is '
                        '${_weightLabel(nextWeight)}.'
                  : 'No safely lighter load is available, so the reset is in reps '
                        'and effort.',
            ),
            ...trendReasons,
          ],
          warnings: warningList(),
          benchmark: benchmark,
          equipmentNote: note,
        ),
      );
    }

    if (block != null) {
      if (block.isDeload) {
        final prescribedWeight =
            normalizeLoad(equipment, previousWeight) ?? weight;
        return hold(
          action: AutoAction.plannedDeload,
          weight: prescribedWeight,
          reps: List<int>.filled(count, low),
          rirs: List<int>.filled(count, 4),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline:
                'Planned deload — week ${block.week} of ${block.lengthWeeks}',
            summary:
                'Same load, $low reps, RIR 4. This week does not feed '
                'progression.',
            reasons: [
              AutoReason(
                title: 'Block deload',
                detail:
                    'Week ${block.week} of ${block.lengthWeeks} is the '
                    'planned deload in this block.',
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'Same load',
                detail:
                    'Keep ${_weightLabel(prescribedWeight)} and drop to $low reps. '
                    'The break is in effort and volume, not load.',
              ),
              AutoReason(
                title: 'No progression',
                detail:
                    'This session resets the failure count and effort phase; '
                    'the load stays the same and the reactive deload cooldown '
                    'is cleared.',
              ),
            ],
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      final last = analysisSets.last;
      final lastSetDelta =
          last.actualReps! +
          last.actualRir! -
          ((last.originalTargetReps ?? last.targetReps) +
              (last.originalTargetRir ?? last.targetRir));
      final topHit = analysisSets.every((set) => set.actualReps! >= high);
      final progressCondition =
          averageTargetDelta >= 0 &&
          averageBenchmarkDelta >= 0 &&
          consistentProgress &&
          lastSetDelta >= -1;
      final dominant =
          averageBenchmarkDelta >= 1.0 &&
          bestBenchmarkDelta >= 2 &&
          positiveBenchmarkSets == analysisCount &&
          lastSetDelta >= 0 &&
          confidence >= 0.5;

      final AutoGrade grade;
      // A large miss is judged on the session average only. A single set
      // below repMin with an otherwise near-target session is a small miss
      // (trim a rep), not an instant large miss.
      if (averageTargetDelta <= -largeMissThreshold) {
        grade = AutoGrade.largeMiss;
      } else if (averageTargetDelta <= -noiseDeadband) {
        grade = AutoGrade.smallMiss;
      } else if (progressCondition && dominant) {
        grade = AutoGrade.largeProgress;
      } else if (progressCondition) {
        grade = AutoGrade.smallProgress;
      } else {
        grade = AutoGrade.hold;
      }

      final blockRir = _targetRir(
        block: block,
        effortPhase: 0,
        deloadCooldown: deloadCooldown,
        startingRir: startingRir,
        reentryMode: reentryMode,
      );
      final consistencyReasons = <AutoReason>[
        if (count > 1)
          AutoReason(
            title: 'Set consistency',
            detail:
                '$positiveBenchmarkSets of $count sets met the '
                'benchmark'
                '${positiveTargetSets < count ? '; $positiveTargetSets met their exact target' : ''}.',
          ),
      ];

      if (grade == AutoGrade.largeMiss) {
        final failures = failureCount + 1;
        if (failures >= 2) {
          return deloadPrescription(grade: grade);
        }
        final steppedDown = oneStepDown();
        if (steppedDown != null) {
          return hold(
            action: AutoAction.adjustDown,
            grade: grade,
            weight: steppedDown,
            reps: sessionReps,
            rirs: List<int>.filled(count, math.max(blockRir, 2)),
            nextFailureCount: failures,
            nextPhase: 0,
            rirOverride: blockRir < 2 ? 2 : null,
            explanation: AutoExplanation(
              headline:
                  'Drop to ${_weightLabel(steppedDown)} × ${sessionReps.first}',
              summary:
                  'This session fell well below target. Instead of repeating '
                  'a target you demonstrably missed, Overload trims one '
                  'achievable load step now and keeps the reps the same. A '
                  'second consecutive large miss triggers a reactive deload.',
              reasons: [
                AutoReason(
                  title: 'Large miss',
                  detail: 'Actual $firstSummary.',
                  tone: AutoTone.caution,
                ),
                AutoReason(
                  title: 'Immediate correction',
                  detail:
                      'The next lighter achievable load is '
                      '${_weightLabel(steppedDown)} (one step down). '
                      'Trimming now beats repeating a load that was '
                      'already too heavy for the prescribed reps.',
                ),
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }
        return hold(
          action: AutoAction.hold,
          grade: grade,
          weight: weight,
          reps: sessionReps,
          rirs: List<int>.filled(count, math.max(blockRir, 2)),
          nextFailureCount: failures,
          nextPhase: 0,
          // Carry the RIR easing explicitly: the repository preview would
          // otherwise overwrite it with the weekly block ramp (RIR 0-1 in
          // late weeks), silently discarding the easier repeat target.
          rirOverride: blockRir < 2 ? 2 : null,
          explanation: AutoExplanation(
            headline: 'Repeat ${_weightLabel(weight)} × ${sessionReps.first}',
            summary:
                'This session fell well below target. Repeat the same '
                'target once before a deload.',
            reasons: [
              AutoReason(
                title: 'Large miss',
                detail:
                    'Actual $firstSummary. One more large miss triggers a '
                    'reactive deload.',
                tone: AutoTone.caution,
              ),
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      if (grade == AutoGrade.smallMiss) {
        final failures = failureCount + 1;
        if (failures >= 2) {
          return deloadPrescription(grade: grade);
        }
        final eased = <int>[
          for (var index = 0; index < count; index++)
            math.max(low, sessionReps[index] - 1),
        ];
        // At the rep-range floor a rep trim changes nothing; trim one load
        // step instead so a small miss still gets a real correction.
        final steppedDown = oneStepDown();
        final trimIsNoop = eased.asMap().entries.every(
          (entry) => entry.value == sessionReps[entry.key],
        );
        if (steppedDown != null && trimIsNoop) {
          return hold(
            action: AutoAction.adjustDown,
            grade: grade,
            weight: steppedDown,
            reps: sessionReps,
            rirs: List<int>.filled(count, blockRir),
            nextFailureCount: failures,
            nextPhase: 0,
            explanation: AutoExplanation(
              headline:
                  'Ease to ${_weightLabel(steppedDown)} × ${sessionReps.first}',
              summary:
                  'The session was just under target and the reps are '
                  'already at the bottom of the range, so Overload trims '
                  'one load step instead of trimming reps.',
              reasons: [
                AutoReason(
                  title: 'Small miss',
                  detail: 'Actual $firstSummary.',
                  tone: AutoTone.caution,
                ),
                AutoReason(
                  title: 'Load step instead',
                  detail:
                      'Reps cannot go below $low in this range. The next '
                      'lighter achievable load is '
                      '${_weightLabel(steppedDown)}.',
                ),
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }
        if (trimIsNoop) {
          return hold(
            action: AutoAction.hold,
            grade: grade,
            weight: weight,
            reps: sessionReps,
            rirs: List<int>.filled(count, blockRir),
            nextFailureCount: failures,
            nextPhase: 0,
            explanation: AutoExplanation(
              headline: 'Repeat ${_weightLabel(weight)} × ${sessionReps.first}',
              summary:
                  'The session was just under target, but reps are already at '
                  'the bottom of your $low–$high range and no lighter load is '
                  'available. Hold this target once before a deload.',
              reasons: [
                AutoReason(
                  title: 'Small miss',
                  detail: 'Actual $firstSummary.',
                  tone: AutoTone.caution,
                ),
                AutoReason(
                  title: 'At the floor',
                  detail:
                      'Reps cannot go below $low in this range and your '
                      'equipment has no lighter load.',
                ),
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }
        return hold(
          action: AutoAction.adjustDown,
          grade: grade,
          weight: weight,
          reps: eased,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: failures,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline: 'Ease to ${_weightLabel(weight)} × ${eased.first}',
            summary:
                'The session was just under target. Trim one rep before '
                'changing the load.',
            reasons: [
              AutoReason(
                title: 'Small miss',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'Smallest change',
                detail:
                    'One fewer rep keeps the same load and preserves the '
                    'stimulus better than a plate jump.',
              ),
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      if (grade == AutoGrade.hold) {
        final withinOnePoint = List.generate(
          analysisCount,
          (index) =>
              (actualReps[index] + actualRirs[index]) -
              (targetReps[index] + targetRirs[index]),
        ).every((delta) => delta.abs() <= 1);
        return hold(
          action: AutoAction.hold,
          grade: grade,
          weight: weight,
          reps: sessionReps,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline:
                'Hold ${_weightLabel(weight)} × ${sessionReps.first} @ '
                '$blockRir RIR',
            summary: withinOnePoint
                ? 'The session landed within a rep of target. Hold this '
                      'block target and let the next session decide the move.'
                : 'The session had mixed results relative to target. Hold '
                      'this block target and let the next session decide the '
                      'move.',
            reasons: [
              AutoReason(title: 'On target', detail: 'Actual $firstSummary.'),
              AutoReason(
                title: 'Block week',
                detail:
                    'Week ${block.week} of ${block.lengthWeeks} targets '
                    'RIR $blockRir.',
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      final increment = grade == AutoGrade.largeProgress ? 2 : 1;

      if (!topHit) {
        final nextReps = <int>[
          for (var index = 0; index < count; index++)
            math.min(
              high + profile.coarseJumpRepExtension,
              math.max(sessionReps[index], actualReps[index]) + increment,
            ),
        ];
        return hold(
          action: AutoAction.addReps,
          grade: grade,
          weight: weight,
          reps: nextReps,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline:
                '${_weightLabel(weight)} × ${nextReps.first} @ '
                '$blockRir RIR',
            summary: grade == AutoGrade.largeProgress
                ? 'You beat the block target across the sets. Add two reps '
                      'before touching the weight.'
                : 'You matched or beat the block target. Add one rep before '
                      'touching the weight.',
            reasons: [
              AutoReason(
                title: grade == AutoGrade.largeProgress
                    ? 'Large progress'
                    : 'Small progress',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.positive,
              ),
              AutoReason(
                title: 'Reps before load',
                detail:
                    'The rep range has room. Adding '
                    '${increment == 1 ? 'a rep' : 'two reps'} is the smallest '
                    'honest progression.',
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      final nextLoad = inventory.ladderFor(equipment).nextLoad(weight);

      if (nextLoad == null) {
        final extended = <int>[
          for (var index = 0; index < count; index++)
            math.min(
              high + profile.maxRepExtension,
              math.max(sessionReps[index], actualReps[index]) + increment,
            ),
        ];
        final atCeiling = extended.every(
          (reps) => reps >= high + profile.maxRepExtension,
        );
        final ceilingWarning = atCeiling
            ? AutoWarning(
                title: 'No progression left at this load',
                detail:
                    '${_weightLabel(weight)} is your heaviest load and you '
                    'reached the ${high + profile.maxRepExtension}-rep ceiling.',
                kind: AutoWarningKind.equipment,
                tone: AutoTone.equipment,
                fixes: [
                  const AutoFix(label: 'Choose a harder variation'),
                  const AutoFix(label: 'Widen the working rep range'),
                  if (equipment == EquipmentType.bodyweight)
                    const AutoFix(label: 'Add external weight')
                  else
                    const AutoFix(label: 'Add a smaller load increment'),
                ],
              )
            : null;
        return hold(
          action: atCeiling ? AutoAction.maxLoadHeld : AutoAction.maxLoadReps,
          grade: grade,
          weight: weight,
          reps: extended,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline: atCeiling
                ? 'Max load — hold ${extended.first} reps'
                : 'Max load — extend to ${extended.first} reps',
            summary: atCeiling
                ? 'You reached the rep ceiling at your heaviest load. Hold '
                      'this target or add a harder variation.'
                : 'You are at the equipment maximum, so the block progresses '
                      'reps instead of load. The RIR target stays at $blockRir.',
            reasons: [
              AutoReason(
                title: 'Equipment maximum',
                detail:
                    '${_weightLabel(weight)} is the heaviest load you own. '
                    'The block progresses reps instead of load.',
                tone: AutoTone.equipment,
              ),
              AutoReason(
                title: 'No effort wave',
                detail:
                    'Block mode keeps the week\'s RIR target instead of '
                    'running the legacy 3→2→1→0 wave.',
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(ceilingWarning),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      final alreadyExtended = targetReps.every(
        (reps) => reps >= high + profile.coarseJumpRepExtension,
      );
      final atMaxExtension = targetReps.every(
        (reps) => reps >= high + profile.maxRepExtension,
      );
      final jump = _assessJump(
        equipment: equipment,
        weight: weight,
        nextLoad: nextLoad,
        predictionRir: blockRir,
        profile: profile,
        trendE1rm: trendE1rm,
        confidence: confidence,
        averageActualRir: averageActualRir,
        alreadyExtended: alreadyExtended,
        low: low,
      );
      final ratio = jump.ratio;
      final needsRepExtension = jump.needsRepExtension;
      final predictionText = jump.predictionText;

      if (needsRepExtension && (atMaxExtension || low == high)) {
        final warning = AutoWarning(
          title: 'No safe heavier load available',
          detail:
              'The next load ${_weightLabel(nextLoad)} is too heavy for the '
              'current rep target, and the range cannot be expanded safely. '
              'Keep ${_weightLabel(weight)} and repeat this target.',
          kind: AutoWarningKind.noOptimalTarget,
          tone: AutoTone.caution,
          fixes: const [
            AutoFix(label: 'Keep the current load and repeat'),
            AutoFix(label: 'Widen the working rep range'),
            AutoFix(label: 'Add a smaller load increment'),
          ],
        );
        return hold(
          action: AutoAction.hold,
          grade: grade,
          weight: weight,
          reps: sessionReps,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline: 'Keep ${_weightLabel(weight)} × ${sessionReps.first}',
            summary:
                'You made progress, but the next available load is too heavy. '
                'Overload holds the current target instead of forcing a jump.',
            reasons: [
              AutoReason(title: 'Predicted reps', detail: predictionText),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(warning),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      if (needsRepExtension) {
        // Once the coarse-jump extension is used up, keep progressing reps
        // through the profile's full extension range instead of stalling on
        // the same target. The hold above remains the true ceiling.
        final extensionCap =
            high +
            (alreadyExtended
                ? profile.maxRepExtension
                : profile.coarseJumpRepExtension);
        final expanded = <int>[
          for (var index = 0; index < count; index++)
            math.min(
              extensionCap,
              math.max(sessionReps[index], actualReps[index]) + 1,
            ),
        ];
        return hold(
          action: AutoAction.expandRepRange,
          grade: grade,
          weight: weight,
          reps: expanded,
          rirs: List<int>.filled(count, blockRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline:
                'Keep ${_weightLabel(weight)}, expand to ${expanded.first}',
            summary:
                'You hit the top of the range. $predictionText ${equipment == EquipmentType.bodyweight ? 'The block expands the range by one rep before adding load.' : 'That is too heavy for the bottom of your $low–$high range, so the block expands the range by one rep first.'}',
            reasons: [
              AutoReason(
                title: 'Predicted reps',
                detail: predictionText,
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'Weight match',
                detail:
                    'The current load still produces a productive target. '
                    'Expand the range before adding load.',
                tone: AutoTone.positive,
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      return hold(
        action: AutoAction.loadJump,
        grade: grade,
        weight: nextLoad,
        reps: List<int>.filled(count, low),
        rirs: List<int>.filled(count, blockRir),
        nextFailureCount: 0,
        nextPhase: 0,
        explanation: AutoExplanation(
          headline:
              'New load: ${_weightLabel(weight)} → ${_weightLabel(nextLoad)}',
          summary:
              'You beat the block target at ${_weightLabel(weight)}. The '
              'next achievable load is ${_weightLabel(nextLoad)}'
              '${weight > 0 ? ' (+${_percent(ratio)})' : ''}. '
              '$predictionText Reps reset to $low at RIR $blockRir.',
          reasons: [
            AutoReason(
              title: 'Target beaten',
              detail: 'Actual $firstSummary.',
              tone: AutoTone.positive,
            ),
            AutoReason(title: 'Predicted reps', detail: predictionText),
            AutoReason(
              title: 'New block wave',
              detail:
                  'Reps reset to the bottom of the range and the RIR stays '
                  'on the block target.',
            ),
            ...consistencyReasons,
            ...trendReasons,
          ],
          warnings: warningList(),
          benchmark: benchmark,
          equipmentNote: note,
        ),
      );
    }

    // A genuine miss. Two consecutive misses trigger a deload. Judged on the
    // session average only (see the block branch): one set below repMin in an
    // otherwise near-target session is a small miss, not a large miss.
    if (averageTargetDelta <= -largeMissThreshold) {
      final failures = failureCount + 1;
      if (failures >= 2) {
        return deloadPrescription();
      }

      final steppedDown = oneStepDown();
      if (steppedDown != null) {
        return hold(
          action: AutoAction.adjustDown,
          weight: steppedDown,
          reps: sessionReps,
          rirs: sessionRirs,
          nextFailureCount: failures,
          nextPhase: phase,
          explanation: AutoExplanation(
            headline:
                'Drop to ${_weightLabel(steppedDown)} × ${sessionReps.first}',
            summary:
                'This session fell below target. Instead of repeating a '
                'target you demonstrably missed, Overload trims one '
                'achievable load step now and keeps the reps the same. A '
                'second consecutive large miss triggers a deload.',
            reasons: [
              AutoReason(
                title: 'Below target',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'Immediate correction',
                detail:
                    'The next lighter achievable load is '
                    '${_weightLabel(steppedDown)} (one step down). '
                    'Trimming now beats repeating a load that was '
                    'already too heavy for the prescribed reps.',
              ),
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      return hold(
        action: AutoAction.hold,
        weight: weight,
        reps: sessionReps,
        rirs: sessionRirs,
        nextFailureCount: failures,
        nextPhase: phase,
        explanation: AutoExplanation(
          headline: 'Repeat ${_weightLabel(weight)} × ${sessionReps.first}',
          summary:
              'This session fell below target. Repeat the same target — '
              'one more miss triggers a deload.',
          reasons: [
            AutoReason(
              title: 'Below target',
              detail:
                  'Actual $firstSummary. The target is intentionally '
                  'held once before a deload.',
              tone: AutoTone.caution,
            ),
            AutoReason(
              title: 'Next miss',
              detail:
                  'A second consecutive miss will trigger an equipment-aware deload to the next lighter achievable load.',
            ),
          ],
          warnings: warningList(),
          benchmark: benchmark,
          equipmentNote: note,
        ),
      );
    }

    // At or above target: progress. A single great set is not enough: the
    // engine also requires most sets to clear the midpoint benchmark.
    if (averageTargetDelta >= 0 &&
        averageBenchmarkDelta >= 0 &&
        consistentProgress) {
      final consistencyReasons = <AutoReason>[
        if (count > 1)
          AutoReason(
            title: 'Set consistency',
            detail:
                '$positiveBenchmarkSets of $count sets met the '
                'benchmark'
                '${positiveTargetSets < count ? '; $positiveTargetSets met their exact target' : ''}.',
          ),
      ];
      final topHit =
          actualReps.any((reps) => reps >= high) ||
          targetReps.any((reps) => reps >= high);
      final nextLoad = inventory.ladderFor(equipment).nextLoad(weight);

      // Equipment maximum: periodize RIR down, then extend reps.
      if (nextLoad == null) {
        if (phase < 3) {
          final nextPhase = phase + 1;
          final nextRir = rirForPhase(nextPhase);
          return hold(
            action: AutoAction.maxLoadEffort,
            weight: weight,
            reps: sessionReps,
            rirs: List<int>.filled(count, nextRir),
            nextFailureCount: 0,
            nextPhase: nextPhase,
            explanation: AutoExplanation(
              headline: 'Max load — build to RIR $nextRir',
              summary:
                  '${_weightLabel(weight)} is your heaviest load. Before '
                  'adding reps, Overload lowers the RIR target by one.',
              reasons: [
                AutoReason(
                  title: 'Equipment maximum',
                  detail:
                      'No heavier load is available. Effort is the next '
                      'variable to progress.',
                  tone: AutoTone.equipment,
                ),
                AutoReason(
                  title: 'Effort wave',
                  detail:
                      'RIR ${rirForPhase(phase)} → RIR $nextRir at the same '
                      'load. Once RIR 0 is reached, reps extend.',
                ),
                ...consistencyReasons,
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }

        final extended = <int>[
          for (var index = 0; index < count; index++)
            math.min(
              high + profile.maxRepExtension,
              math.max(sessionReps[index], actualReps[index]) + 1,
            ),
        ];
        final atCeiling = extended.every(
          (reps) => reps >= high + profile.maxRepExtension,
        );
        final ceilingWarning = atCeiling
            ? AutoWarning(
                title: 'No progression left at this load',
                detail:
                    '${_weightLabel(weight)} is your heaviest load and you '
                    'reached the ${high + profile.maxRepExtension}-rep ceiling.',
                kind: AutoWarningKind.equipment,
                tone: AutoTone.equipment,
                fixes: [
                  const AutoFix(label: 'Choose a harder variation'),
                  const AutoFix(label: 'Widen the working rep range'),
                  if (equipment == EquipmentType.bodyweight)
                    const AutoFix(label: 'Add external weight')
                  else
                    const AutoFix(label: 'Add a smaller load increment'),
                ],
              )
            : null;
        return hold(
          action: atCeiling ? AutoAction.maxLoadHeld : AutoAction.maxLoadReps,
          weight: weight,
          reps: extended,
          rirs: List<int>.filled(count, minRir),
          nextFailureCount: 0,
          nextPhase: 3,
          explanation: AutoExplanation(
            headline: atCeiling
                ? 'Max load — hold ${extended.first} reps'
                : 'Max load — extend to ${extended.first} reps',
            summary: atCeiling
                ? 'You reached the rep ceiling at your heaviest load. Hold '
                      'this target or add a harder variation.'
                : 'You are at the equipment maximum, so Overload progresses '
                      'reps instead of load.',
            reasons: [
              AutoReason(
                title: 'Equipment maximum',
                detail:
                    '${_weightLabel(weight)} is the heaviest load you own. '
                    'The only productive progression left is reps or a harder '
                    'variation.',
                tone: AutoTone.equipment,
              ),
              AutoReason(
                title: 'Rep ceiling',
                detail:
                    'Rep extension stops at ${high + profile.maxRepExtension} reps '
                    'so the set stays in a useful hypertrophy range.',
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(ceilingWarning),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      if (topHit) {
        final alreadyExtended = targetReps.every(
          (reps) => reps >= high + profile.coarseJumpRepExtension,
        );
        final jump = _assessJump(
          equipment: equipment,
          weight: weight,
          nextLoad: nextLoad,
          predictionRir: startingRir,
          profile: profile,
          trendE1rm: trendE1rm,
          confidence: confidence,
          averageActualRir: averageActualRir,
          alreadyExtended: alreadyExtended,
          low: low,
        );
        final ratio = jump.ratio;
        final predictedAtNext = jump.predictedAtNext;
        final needsRepExtension = jump.needsRepExtension;
        final predictionText = jump.predictionText;
        // Preserve the effort wave: the first success steps RIR 3 -> 2, but
        // later phases must never be rewound to phase 1 (which would raise
        // the RIR target back up, e.g. RIR 0 -> RIR 2 at phase 3).
        final preservedPhase = phase == 0 ? 1 : phase;
        if (predictedAtNext == null &&
            alreadyExtended &&
            averageActualRir > 1 &&
            sessionRirs.first > 0 &&
            ratio > profile.jumpTolerance) {
          final loweredRir = sessionRirs.first - 1;
          final nextPhase = math.max(0, math.min(3, startingRir - loweredRir));
          return hold(
            action: AutoAction.effortStep,
            weight: weight,
            reps: sessionReps,
            rirs: List<int>.filled(count, loweredRir),
            nextFailureCount: 0,
            nextPhase: nextPhase,
            explanation: AutoExplanation(
              headline:
                  'Keep ${_weightLabel(weight)} × ${sessionReps.first}, build to RIR $loweredRir',
              summary:
                  'The rep range is expanded and the next load jump is coarse. '
                  'Overload lowers the effort target by one before adding load.',
              reasons: [
                AutoReason(title: 'Effort before load', detail: predictionText),
                ...consistencyReasons,
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }
        final noOptimalWarning =
            needsRepExtension && (alreadyExtended || low == high)
            ? AutoWarning(
                title: 'No safe heavier load available',
                detail:
                    'The next load ${_weightLabel(nextLoad)} is too heavy for '
                    'the current rep target, and the range cannot be expanded '
                    'safely. Keep ${_weightLabel(weight)} and repeat this target.',
                kind: AutoWarningKind.noOptimalTarget,
                tone: AutoTone.caution,
                fixes: const [
                  AutoFix(label: 'Keep the current load and repeat'),
                  AutoFix(label: 'Widen the working rep range'),
                  AutoFix(label: 'Add a smaller plate pair or micro-plates'),
                ],
              )
            : null;

        if (needsRepExtension && (alreadyExtended || low == high)) {
          return hold(
            action: AutoAction.hold,
            weight: weight,
            reps: sessionReps,
            rirs: List<int>.filled(count, rirForPhase(preservedPhase)),
            nextFailureCount: 0,
            nextPhase: preservedPhase,
            explanation: AutoExplanation(
              headline: 'Keep ${_weightLabel(weight)} × ${sessionReps.first}',
              summary:
                  'You made progress, but the next available load is too heavy. '
                  'Overload holds the current target instead of forcing a jump.',
              reasons: [
                AutoReason(title: 'Predicted reps', detail: predictionText),
                ...consistencyReasons,
                ...trendReasons,
              ],
              warnings: warningList(noOptimalWarning),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }

        if (needsRepExtension) {
          final expanded = <int>[
            for (var index = 0; index < count; index++)
              math.min(
                high + profile.coarseJumpRepExtension,
                math.max(sessionReps[index], actualReps[index]) + 1,
              ),
          ];
          return hold(
            action: AutoAction.expandRepRange,
            weight: weight,
            reps: expanded,
            rirs: List<int>.filled(count, rirForPhase(preservedPhase)),
            nextFailureCount: 0,
            nextPhase: preservedPhase,
            explanation: AutoExplanation(
              headline:
                  'Keep ${_weightLabel(weight)}, expand to ${expanded.first}',
              summary: equipment == EquipmentType.bodyweight
                  ? 'You hit the top of the range. $predictionText '
                        'Overload expands the rep range before adding load.'
                  : 'You hit the top of the range. $predictionText That is '
                        'too heavy for the bottom of your $low–$high range, so '
                        'Overload uses a weight match first. The next load is a '
                        '${_percent(ratio)} jump.',
              reasons: [
                AutoReason(
                  title: 'Predicted reps',
                  detail: predictionText,
                  tone: AutoTone.caution,
                ),
                AutoReason(
                  title: 'Weight match',
                  detail:
                      'The current load still produces a productive '
                      'target. Overload expands the rep range to '
                      '${high + profile.coarseJumpRepExtension} before adding load.',
                  tone: AutoTone.positive,
                ),
                AutoReason(
                  title: 'Smaller change',
                  detail: equipment == EquipmentType.bodyweight
                      ? 'One more rep is a smaller change than adding load.'
                      : 'One more rep is a smaller change than a '
                            '${_percent(ratio)} load jump.',
                ),
                ...consistencyReasons,
                ...trendReasons,
              ],
              warnings: warningList(),
              benchmark: benchmark,
              equipmentNote: note,
            ),
          );
        }

        final resetReps = List<int>.filled(count, low);
        return hold(
          action: AutoAction.loadJump,
          weight: nextLoad,
          reps: resetReps,
          rirs: List<int>.filled(count, startingRir),
          nextFailureCount: 0,
          nextPhase: 0,
          explanation: AutoExplanation(
            headline:
                'New load: ${_weightLabel(weight)} → ${_weightLabel(nextLoad)}',
            summary:
                'You beat the target at ${_weightLabel(weight)}. The next '
                'achievable load is ${_weightLabel(nextLoad)}'
                '${weight > 0 ? ' (+${_percent(ratio)})' : ''}. '
                '$predictionText Reps reset to $low at '
                'RIR $startingRir.',
            reasons: [
              AutoReason(
                title: 'Target beaten',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.positive,
              ),
              AutoReason(title: 'Predicted reps', detail: predictionText),
              AutoReason(
                title: 'New wave',
                detail:
                    'Reps reset to the bottom of the range and RIR returns '
                    'to $startingRir. The next sessions build back up.',
              ),
              ...consistencyReasons,
              ...trendReasons,
            ],
            warnings: warningList(noOptimalWarning),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }

      final nextReps = <int>[
        for (var index = 0; index < count; index++)
          math.min(
            high,
            math.max(low, math.max(sessionReps[index], actualReps[index]) + 1),
          ),
      ];
      final nextPhase = phase == 0 ? 1 : phase;
      final nextRir = rirForPhase(nextPhase);
      final predictedAtNextRir =
          trendE1rm == null || confidence < _minimumPredictionConfidence
          ? null
          : _predictedReps(trendE1rm, weight, nextRir);
      final predictedNextRirReps = predictedAtNextRir?.round();
      return hold(
        action: AutoAction.addReps,
        weight: weight,
        reps: nextReps,
        rirs: List<int>.filled(count, nextRir),
        nextFailureCount: 0,
        nextPhase: nextPhase,
        explanation: AutoExplanation(
          headline:
              '${_weightLabel(weight)} × ${nextReps.first} @ $nextRir RIR',
          summary:
              'You matched or beat the target. Add one rep at the same '
              'load before touching the weight.',
          reasons: [
            AutoReason(
              title: 'Target reached',
              detail: 'Actual $firstSummary.',
              tone: AutoTone.positive,
            ),
            if (predictedNextRirReps != null)
              AutoReason(
                title: 'Prediction',
                detail:
                    'At ${_weightLabel(weight)} for RIR $nextRir the model '
                    'predicts about $predictedNextRirReps reps. Overload still '
                    'adds one rep because this session cleared the benchmark.',
              ),
            AutoReason(
              title: 'Reps before load',
              detail:
                  'The rep range has room. Adding a rep is the smallest '
                  'honest progression.',
            ),
            ...consistencyReasons,
            ...trendReasons,
          ],
          warnings: warningList(),
          benchmark: benchmark,
          equipmentNote: note,
        ),
      );
    }

    // Slightly under target: reduce a rep rather than jumping to a deload.
    if (averageTargetDelta <= -noiseDeadband) {
      final failures = failureCount + 1;
      if (failures >= 2) {
        return deloadPrescription();
      }
      final eased = <int>[
        for (var index = 0; index < count; index++)
          math.max(low, sessionReps[index] - 1),
      ];
      // At the rep-range floor a rep trim changes nothing; trim one load
      // step instead so a small miss still gets a real correction.
      final steppedDown = oneStepDown();
      final trimIsNoop = eased.asMap().entries.every(
        (entry) => entry.value == sessionReps[entry.key],
      );
      if (steppedDown != null && trimIsNoop) {
        return hold(
          action: AutoAction.adjustDown,
          weight: steppedDown,
          reps: sessionReps,
          rirs: sessionRirs,
          nextFailureCount: failures,
          nextPhase: phase,
          explanation: AutoExplanation(
            headline:
                'Ease to ${_weightLabel(steppedDown)} × ${sessionReps.first}',
            summary:
                'The session was just under target and the reps are '
                'already at the bottom of the range, so Overload trims '
                'one load step instead of trimming reps.',
            reasons: [
              AutoReason(
                title: 'Small miss',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'Load step instead',
                detail:
                    'Reps cannot go below $low in this range. The next '
                    'lighter achievable load is '
                    '${_weightLabel(steppedDown)}.',
              ),
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }
      if (trimIsNoop) {
        return hold(
          action: AutoAction.hold,
          weight: weight,
          reps: sessionReps,
          rirs: sessionRirs,
          nextFailureCount: failures,
          nextPhase: phase,
          explanation: AutoExplanation(
            headline: 'Repeat ${_weightLabel(weight)} × ${sessionReps.first}',
            summary:
                'The session was just under target, but reps are already at '
                'the bottom of your $low–$high range and no lighter load is '
                'available. Hold this target once before a deload.',
            reasons: [
              AutoReason(
                title: 'Small miss',
                detail: 'Actual $firstSummary.',
                tone: AutoTone.caution,
              ),
              AutoReason(
                title: 'At the floor',
                detail:
                    'Reps cannot go below $low in this range and your '
                    'equipment has no lighter load.',
              ),
              ...trendReasons,
            ],
            warnings: warningList(),
            benchmark: benchmark,
            equipmentNote: note,
          ),
        );
      }
      return hold(
        action: AutoAction.adjustDown,
        weight: weight,
        reps: eased,
        rirs: sessionRirs,
        nextFailureCount: failures,
        nextPhase: phase,
        explanation: AutoExplanation(
          headline: 'Ease to ${_weightLabel(weight)} × ${eased.first}',
          summary:
              'The session was just under target. Overload trims one rep '
              'instead of dropping the load. A second consecutive miss will '
              'deload.',
          reasons: [
            AutoReason(
              title: 'Small miss',
              detail: 'Actual $firstSummary.',
              tone: AutoTone.caution,
            ),
            AutoReason(
              title: 'Smallest change',
              detail:
                  'One fewer rep keeps the same load and preserves the '
                  'stimulus better than a plate jump.',
            ),
            ...trendReasons,
          ],
          warnings: warningList(),
          benchmark: benchmark,
          equipmentNote: note,
        ),
      );
    }

    final withinOnePoint = List.generate(
      analysisCount,
      (index) =>
          (actualReps[index] + actualRirs[index]) -
          (targetReps[index] + targetRirs[index]),
    ).every((delta) => delta.abs() <= 1);
    return hold(
      action: AutoAction.hold,
      weight: weight,
      reps: sessionReps,
      rirs: sessionRirs,
      nextFailureCount: 0,
      nextPhase: phase,
      explanation: AutoExplanation(
        headline:
            'Hold ${_weightLabel(weight)} × ${sessionReps.first} @ '
            '${sessionRirs.first} RIR',
        summary: withinOnePoint
            ? 'The set landed within a rep of target. Hold the target and '
                  'let the next session decide the move.'
            : 'The session had mixed results relative to target. Hold the '
                  'target and let the next session decide the move.',
        reasons: [
          AutoReason(title: 'On target', detail: 'Actual $firstSummary.'),
          AutoReason(
            title: 'No forced change',
            detail:
                'A single rep of noise is not a reason to add load or '
                'deload.',
          ),
        ],
        warnings: warningList(),
        benchmark: benchmark,
        equipmentNote: note,
      ),
    );
  }

  /// Adjust the next set quietly after the lifter logs the current one.
  ///
  /// The adjustment scales mildly with the miss: beyond the deadband it
  /// moves roughly one rep per two surplus/deficit points, so a set that
  /// lands far from target (a guessed first-session starting weight, say)
  /// trims or raises several reps instead of a token one, while a
  /// near-target set still only nudges by one. The load does not change
  /// mid-exercise; correcting the load is the between-session engine's job.
  AutoAdjustment adjustNextSet({
    required EquipmentType equipment,
    required int repMin,
    required int repMax,
    required AutoSetTarget performed,
    required int actualReps,
    required int actualRir,
    required AutoSetTarget next,
    required bool atMaxLoad,
    ExerciseProfile profile = ExerciseProfile.generic,
  }) {
    final low = math.max(1, repMin);
    final high = math.max(low, repMax);
    final expected = performed.reps + performed.rir;
    final actual = actualReps + actualRir;
    final delta = actual - expected;
    final deadband = performed.rir >= 4 || performed.reps > 12 ? 2 : 1;
    final scoreText = '$actualReps reps + $actualRir RIR = $actual';
    final targetText =
        '${performed.reps} reps + ${performed.rir} RIR = '
        '$expected';

    String loadReason(int trimmedReps) {
      final weight = next.weight;
      if (weight == null || weight <= 0) {
        return 'No lighter load is available, so trimming reps is the '
            'smallest change.';
      }
      final previous = inventory.ladderFor(equipment).previousLoad(weight);
      if (previous == null) {
        return 'No lighter load is available, so trimming reps is the '
            'smallest change.';
      }
      final ratio = (weight - previous) / weight;
      return 'A drop to ${_weightLabel(previous)} would be a '
          '${_percent(ratio)} cut. Trimming $trimmedReps '
          '${trimmedReps == 1 ? 'rep matches' : 'reps match'} your actual '
          'fatigue more closely.';
    }

    final setGap = (next.setNumber - performed.setNumber).clamp(1, 3);
    final expectedFatigue = profile.fatiguePerSet * setGap;
    final raiseThreshold = deadband + (expectedFatigue >= 0.6 ? 1 : 0);

    if (delta <= -deadband) {
      // One rep per two points of deficit beyond the deadband (minimum one),
      // so a near-target set trims a single rep while a large miss — for
      // example the first session at a guessed starting weight, off by
      // eight points — trims several, bounded by the bottom of the range.
      final stepDown = (-delta - deadband + 2) ~/ 2;
      final newReps = next.reps <= low
          ? next.reps
          : math.max(low, next.reps - stepDown);
      if (next.reps <= low || newReps == next.reps) {
        return AutoAdjustment(
          changed: false,
          original: next,
          adjusted: next,
          headline: 'Set ${next.setNumber} stays at ${next.reps} reps',
          detail:
              'Set ${performed.setNumber} scored $scoreText vs the target '
              '$targetText. Set ${next.setNumber} is already at the bottom of '
              'the range.',
          reason: loadReason(stepDown),
        );
      }
      final trimmed = next.reps - newReps;
      return AutoAdjustment(
        changed: true,
        original: next,
        adjusted: next.copyWith(reps: newReps),
        headline: 'Set ${next.setNumber} trimmed to $newReps reps',
        detail:
            'Set ${performed.setNumber} scored $scoreText vs the target '
            '$targetText. '
            '${trimmed == 1 ? 'One rep was' : '$trimmed reps were'} trimmed '
            'from set ${next.setNumber} so it lands where it should without '
            'dropping the load.',
        reason: loadReason(trimmed),
      );
    }

    if (delta >= deadband && delta < raiseThreshold) {
      return AutoAdjustment(
        changed: false,
        original: next,
        adjusted: next,
        headline: 'Set ${next.setNumber} stays at ${next.reps} reps',
        detail:
            'Set ${performed.setNumber} scored $scoreText, '
            '${delta == 1 ? 'one point' : '$delta points'} above target. '
            '${profile.label} expects about '
            '${(expectedFatigue * 10).round() / 10} reps of fatigue by set '
            '${next.setNumber}, so the surplus is already accounted for.',
        reason:
            'Hold the target: the exercise profile says that surplus is '
            'normal fatigue, not a reason to ask for more.',
      );
    }

    if (delta >= raiseThreshold) {
      // Mirror of the downward step: one rep per two surplus points beyond
      // the raise threshold, bounded by the ceiling for this load.
      final stepUp = (delta - raiseThreshold + 2) ~/ 2;
      final cap = atMaxLoad
          ? high + profile.maxRepExtension
          : high + profile.coarseJumpRepExtension;
      final newReps = next.reps >= cap
          ? next.reps
          : math.min(cap, next.reps + stepUp);
      if (next.reps >= cap || newReps == next.reps) {
        return AutoAdjustment(
          changed: false,
          original: next,
          adjusted: next,
          headline: 'Set ${next.setNumber} stays at ${next.reps} reps',
          detail:
              'Set ${performed.setNumber} scored $scoreText, above the '
              'target $targetText, but set ${next.setNumber} is already at the '
              'ceiling for this load.',
          reason: 'The load needs to change before another rep makes sense.',
        );
      }
      final added = newReps - next.reps;
      return AutoAdjustment(
        changed: true,
        original: next,
        adjusted: next.copyWith(reps: newReps),
        headline: 'Set ${next.setNumber} raised to $newReps reps',
        detail:
            'Set ${performed.setNumber} scored $scoreText vs the target '
            '$targetText. '
            '${added == 1 ? 'One rep was' : '$added reps were'} added to '
            'set ${next.setNumber} without changing the load.',
        reason:
            'You had more in reserve than prescribed, so the next set can '
            'ask for $added more ${added == 1 ? 'rep' : 'reps'} at the same load.',
      );
    }

    return AutoAdjustment(
      changed: false,
      original: next,
      adjusted: next,
      headline: 'Set ${next.setNumber} stays at ${next.reps} reps',
      detail: 'Set ${performed.setNumber} matched the target. Keep the plan.',
      reason:
          'No change is the honest adjustment when the set lands exactly '
          'where it should.',
    );
  }

  double? _bestE1Rm(List<SetLog> sets) {
    var best = 0.0;
    for (final set in sets) {
      final weight = set.actualWeight;
      final reps = set.actualReps;
      final rir = set.actualRir;
      if (weight == null || reps == null || rir == null) continue;
      final e1rm = rirAdjustedE1Rm(weight: weight, reps: reps, rir: rir);
      if (e1rm > best) best = e1rm;
    }
    return best > 0 ? best : null;
  }

  List<PerformancePoint> _recentHistory(List<PerformancePoint> history) {
    final sorted = [...history]..sort((a, b) => a.date.compareTo(b.date));
    if (sorted.length > 6) {
      return sorted.sublist(sorted.length - 6);
    }
    return sorted;
  }

  double? _trendE1Rm(List<PerformancePoint> history, double? currentBest) {
    final recent = _recentHistory(history);
    final values = <double>[
      for (final point in recent)
        if (point.bestE1rm > 0) point.bestE1rm,
      if (currentBest != null && currentBest > 0) currentBest,
    ];
    if (values.isEmpty) return null;
    var ema = values.first;
    for (var index = 1; index < values.length; index++) {
      ema = 0.35 * values[index] + 0.65 * ema;
    }
    return ema;
  }

  double _confidence(List<PerformancePoint> history, double? currentBest) {
    final recent = _recentHistory(history);
    final values = <double>[
      for (final point in recent)
        if (point.bestE1rm > 0) point.bestE1rm,
      if (currentBest != null && currentBest > 0) currentBest,
    ];
    if (values.isEmpty) return 0;
    final data = (values.length / 4).clamp(0.0, 1.0).toDouble();
    if (values.length < 2) return data * 0.5;
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean <= 0) return 0;
    var variance = 0.0;
    for (final value in values) {
      final diff = value - mean;
      variance += diff * diff;
    }
    variance /= values.length;
    final cv = math.sqrt(variance) / mean;
    final trendConsistency = (1 - (cv / 0.15).clamp(0.0, 1.0)).toDouble();
    final medianRatios = <double>[
      for (final point in recent)
        if (point.bestE1rm > 0 && point.medianE1rm > 0)
          (point.medianE1rm / point.bestE1rm).clamp(0.0, 1.0).toDouble(),
    ];
    final medianRatio = medianRatios.isEmpty
        ? 1.0
        : medianRatios.reduce((a, b) => a + b) / medianRatios.length;
    final setConsistency = ((medianRatio - 0.75) / 0.25)
        .clamp(0.0, 1.0)
        .toDouble();
    return (data * math.min(trendConsistency, setConsistency)).toDouble();
  }

  /// Epley prediction at a given load and target RIR.
  ///
  /// Clamped to a sane band: raw extrapolation can return absurd values
  /// (hundreds of reps, or large negatives) that would otherwise leak into
  /// explanation text and jump decisions.
  double? _predictedReps(double e1rm, double load, int rir) {
    if (e1rm <= 0 || load <= 0) return null;
    final reps = 30 * (e1rm / load - 1) - rir;
    if (!reps.isFinite) return null;
    return reps.clamp(-10.0, 30.0).toDouble();
  }

  /// Decide whether [nextLoad] is jumpable from [weight] yet.
  ///
  /// Bodyweight (including pure bodyweight at 0 added kg, whose first step
  /// is +2.5 kg) is gated on observed effort only, since no e1RM exists for
  /// external load alone. Other equipment uses the trend prediction when
  /// confidence allows, falling back to the profile's percentage jump
  /// tolerance, with an observed-performance override for expanded ranges
  /// hit at low RIR.
  _JumpAssessment _assessJump({
    required EquipmentType equipment,
    required double weight,
    required double nextLoad,
    required int predictionRir,
    required ExerciseProfile profile,
    required double? trendE1rm,
    required double confidence,
    required double averageActualRir,
    required bool alreadyExtended,
    required int low,
  }) {
    final ratio = weight > 0 ? (nextLoad - weight) / weight : 1.0;
    final canUsePrediction =
        trendE1rm != null && confidence >= _minimumPredictionConfidence;
    final predictedAtNext = canUsePrediction
        ? _predictedReps(trendE1rm, nextLoad, predictionRir)
        : null;
    final predictedNextReps = predictedAtNext?.round();
    final requiredPredictedReps = low + profile.repBuffer;
    final isBodyweight = equipment == EquipmentType.bodyweight;
    final observedJumpAllowed =
        predictedAtNext == null &&
        alreadyExtended &&
        averageActualRir <= 1 &&
        ratio <= 0.15;
    final needsRepExtension = isBodyweight
        ? averageActualRir > 1
        : predictedAtNext == null
        ? ratio > profile.jumpTolerance && !observedJumpAllowed
        : predictedAtNext < requiredPredictedReps;
    final predictionText = isBodyweight
        ? 'Bodyweight uses 2.5 kg added-load steps. This session '
              'averaged ${averageActualRir.toStringAsFixed(1)} RIR.'
        : predictedAtNext == null
        ? 'Confidence is too low for a precise rep prediction. The next '
              'load is ${_weightLabel(nextLoad)} (+${_percent(ratio)}).'
        : 'At ${_weightLabel(nextLoad)} for RIR $predictionRir the model '
              'predicts about $predictedNextReps reps.';
    return _JumpAssessment(
      ratio: ratio,
      predictedAtNext: predictedAtNext,
      predictedNextReps: predictedNextReps,
      needsRepExtension: needsRepExtension,
      predictionText: predictionText,
    );
  }

  bool _isAtMaxLoad(EquipmentType equipment, double? weight) {
    if (weight == null) return false;
    return inventory.ladderFor(equipment).nextLoad(weight) == null;
  }

  int _clampRir(int rir) => math.max(minRir, math.min(maxRir, rir));

  List<int> _fitInts(
    List<int> values,
    int count,
    int fallback,
    int min,
    int max,
  ) {
    final result = <int>[];
    for (var index = 0; index < count; index++) {
      final raw = values.isEmpty
          ? fallback
          : (index < values.length ? values[index] : values.last);
      result.add(math.max(min, math.min(max, raw)));
    }
    return result;
  }

  String _benchmarkText(List<SetLog> working, int midpoint) {
    return working
        .map((set) {
          final reps = set.actualReps ?? set.targetReps;
          final rir = set.actualRir ?? set.targetRir;
          final actual = reps + rir;
          final expected = _benchmarkScore(set, midpoint);
          return 'Set ${set.setNumber}: $reps + $rir = $actual vs $expected';
        })
        .join(' · ');
  }

  String _firstSetSummary(SetLog set, int midpoint) {
    final reps = set.actualReps ?? set.targetReps;
    final rir = set.actualRir ?? set.targetRir;
    final actual = reps + rir;
    final expected = _benchmarkScore(set, midpoint);
    return '$reps reps + $rir RIR = $actual against an expected $expected';
  }

  /// The per-set benchmark the grading loop uses: the midpoint capped at the
  /// prescribed reps, plus the target RIR (see the grading loop for why).
  int _benchmarkScore(SetLog set, int midpoint) {
    final targetReps = set.originalTargetReps ?? set.targetReps;
    final targetRir = set.originalTargetRir ?? set.targetRir;
    return math.min(midpoint, targetReps) + targetRir;
  }

  String _equipmentNote(EquipmentType equipment) {
    switch (equipment) {
      case EquipmentType.barbell:
        return 'Barbell weight counts plates only. The bar is ignored.';
      case EquipmentType.dumbbell:
        return 'Dumbbell weight is per hand.';
      case EquipmentType.machine:
        return 'Machine weight is the load shown on the stack.';
      case EquipmentType.cable:
        return 'Cable weight is the load shown on the stack.';
      case EquipmentType.bodyweight:
        return 'Bodyweight — added load uses 2.5 kg steps. Pure bodyweight progresses through reps and effort.';
    }
  }

  static String _percent(double ratio) {
    final value = ratio * 100;
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return '${value.round()}%';
    }
    return '${value.toStringAsFixed(1)}%';
  }

  static String _weightLabel(double? weight) {
    if (weight == null) return 'starting weight';
    if (weight.abs() < _epsilon) return 'bodyweight';
    return '${_formatWeight(weight)} kg';
  }

  static String _formatWeight(double value) {
    final fixed = value.toStringAsFixed(2);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
