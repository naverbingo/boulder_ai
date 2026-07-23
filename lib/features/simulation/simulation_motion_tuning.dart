import 'dart:math' as math;

class SimulationMotionTuning {
  const SimulationMotionTuning({
    this.handShoulderFollow = 0.46,
    this.handPelvisFollow = 0.05,
    this.footPelvisFollow = 0.55,
    this.footShoulderFollow = 0.0,
    this.torsoRotationStrength = 0.15,
    this.pelvisRotationStrength = 0.15,
    this.gravitySag = 0.12,
    this.maxShoulderPelvisAngleDelta = 20 * math.pi / 180,
    this.maxBodyTranslationRatio = 0.16,
    this.maxChestTranslationHeightRatio = 0.04,
    this.maxPelvisTranslationHeightRatio = 0.03,
    this.weightShiftChestTranslationHeightRatio = 0.02,
    this.weightShiftPelvisTranslationHeightRatio = 0.03,
    this.weightShiftChestRotationDegree = 8,
    this.weightShiftPelvisRotationDegree = 6,
    this.handBodyRotationChestDegree = 18,
    this.handBodyRotationPelvisDegree = 8,
    this.footBodyRotationPelvisDegree = 16,
    this.footBodyRotationChestDegree = 7,
    this.maxBodyTwistDegree = 22,
    this.maxTorsoRotationDegree = 35,
    this.limbMoveDurationMs = 280,
    this.stabilizationDurationMs = 320,
    this.balanceTolerancePx = 34,
  });

  final double handShoulderFollow;
  final double handPelvisFollow;
  final double footPelvisFollow;
  final double footShoulderFollow;
  final double torsoRotationStrength;
  final double pelvisRotationStrength;
  final double gravitySag;
  final double maxShoulderPelvisAngleDelta;
  final double maxBodyTranslationRatio;
  final double maxChestTranslationHeightRatio;
  final double maxPelvisTranslationHeightRatio;
  final double weightShiftChestTranslationHeightRatio;
  final double weightShiftPelvisTranslationHeightRatio;
  final double weightShiftChestRotationDegree;
  final double weightShiftPelvisRotationDegree;
  final double handBodyRotationChestDegree;
  final double handBodyRotationPelvisDegree;
  final double footBodyRotationPelvisDegree;
  final double footBodyRotationChestDegree;
  final double maxBodyTwistDegree;
  final double maxTorsoRotationDegree;
  final int limbMoveDurationMs;
  final int stabilizationDurationMs;
  final double balanceTolerancePx;

  double get maxTorsoRotation => maxTorsoRotationDegree * math.pi / 180;
  double get weightShiftChestRotation =>
      weightShiftChestRotationDegree * math.pi / 180;
  double get weightShiftPelvisRotation =>
      weightShiftPelvisRotationDegree * math.pi / 180;
  double get handBodyRotationChest =>
      handBodyRotationChestDegree * math.pi / 180;
  double get handBodyRotationPelvis =>
      handBodyRotationPelvisDegree * math.pi / 180;
  double get footBodyRotationPelvis =>
      footBodyRotationPelvisDegree * math.pi / 180;
  double get footBodyRotationChest =>
      footBodyRotationChestDegree * math.pi / 180;
  double get maxBodyTwist => maxBodyTwistDegree * math.pi / 180;

  SimulationMotionTuning copyWith({
    double? handShoulderFollow,
    double? handPelvisFollow,
    double? footPelvisFollow,
    double? footShoulderFollow,
    double? torsoRotationStrength,
    double? pelvisRotationStrength,
    double? gravitySag,
    double? maxShoulderPelvisAngleDelta,
    double? maxBodyTranslationRatio,
    double? maxChestTranslationHeightRatio,
    double? maxPelvisTranslationHeightRatio,
    double? weightShiftChestTranslationHeightRatio,
    double? weightShiftPelvisTranslationHeightRatio,
    double? weightShiftChestRotationDegree,
    double? weightShiftPelvisRotationDegree,
    double? handBodyRotationChestDegree,
    double? handBodyRotationPelvisDegree,
    double? footBodyRotationPelvisDegree,
    double? footBodyRotationChestDegree,
    double? maxBodyTwistDegree,
    double? maxTorsoRotationDegree,
    int? limbMoveDurationMs,
    int? stabilizationDurationMs,
    double? balanceTolerancePx,
  }) {
    return SimulationMotionTuning(
      handShoulderFollow: handShoulderFollow ?? this.handShoulderFollow,
      handPelvisFollow: handPelvisFollow ?? this.handPelvisFollow,
      footPelvisFollow: footPelvisFollow ?? this.footPelvisFollow,
      footShoulderFollow: footShoulderFollow ?? this.footShoulderFollow,
      torsoRotationStrength:
          torsoRotationStrength ?? this.torsoRotationStrength,
      pelvisRotationStrength:
          pelvisRotationStrength ?? this.pelvisRotationStrength,
      gravitySag: gravitySag ?? this.gravitySag,
      maxShoulderPelvisAngleDelta:
          maxShoulderPelvisAngleDelta ?? this.maxShoulderPelvisAngleDelta,
      maxBodyTranslationRatio:
          maxBodyTranslationRatio ?? this.maxBodyTranslationRatio,
      maxChestTranslationHeightRatio:
          maxChestTranslationHeightRatio ?? this.maxChestTranslationHeightRatio,
      maxPelvisTranslationHeightRatio:
          maxPelvisTranslationHeightRatio ??
          this.maxPelvisTranslationHeightRatio,
      weightShiftChestTranslationHeightRatio:
          weightShiftChestTranslationHeightRatio ??
          this.weightShiftChestTranslationHeightRatio,
      weightShiftPelvisTranslationHeightRatio:
          weightShiftPelvisTranslationHeightRatio ??
          this.weightShiftPelvisTranslationHeightRatio,
      weightShiftChestRotationDegree:
          weightShiftChestRotationDegree ?? this.weightShiftChestRotationDegree,
      weightShiftPelvisRotationDegree:
          weightShiftPelvisRotationDegree ??
          this.weightShiftPelvisRotationDegree,
      handBodyRotationChestDegree:
          handBodyRotationChestDegree ?? this.handBodyRotationChestDegree,
      handBodyRotationPelvisDegree:
          handBodyRotationPelvisDegree ?? this.handBodyRotationPelvisDegree,
      footBodyRotationPelvisDegree:
          footBodyRotationPelvisDegree ?? this.footBodyRotationPelvisDegree,
      footBodyRotationChestDegree:
          footBodyRotationChestDegree ?? this.footBodyRotationChestDegree,
      maxBodyTwistDegree: maxBodyTwistDegree ?? this.maxBodyTwistDegree,
      maxTorsoRotationDegree:
          maxTorsoRotationDegree ?? this.maxTorsoRotationDegree,
      limbMoveDurationMs: limbMoveDurationMs ?? this.limbMoveDurationMs,
      stabilizationDurationMs:
          stabilizationDurationMs ?? this.stabilizationDurationMs,
      balanceTolerancePx: balanceTolerancePx ?? this.balanceTolerancePx,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'handShoulderFollow': handShoulderFollow,
      'handPelvisFollow': handPelvisFollow,
      'footPelvisFollow': footPelvisFollow,
      'footShoulderFollow': footShoulderFollow,
      'torsoRotationStrength': torsoRotationStrength,
      'pelvisRotationStrength': pelvisRotationStrength,
      'gravitySag': gravitySag,
      'maxBodyTranslationRatio': maxBodyTranslationRatio,
      'maxChestTranslationHeightRatio': maxChestTranslationHeightRatio,
      'maxPelvisTranslationHeightRatio': maxPelvisTranslationHeightRatio,
      'weightShiftChestTranslationHeightRatio':
          weightShiftChestTranslationHeightRatio,
      'weightShiftPelvisTranslationHeightRatio':
          weightShiftPelvisTranslationHeightRatio,
      'weightShiftChestRotationDegree': weightShiftChestRotationDegree,
      'weightShiftPelvisRotationDegree': weightShiftPelvisRotationDegree,
      'handBodyRotationChestDegree': handBodyRotationChestDegree,
      'handBodyRotationPelvisDegree': handBodyRotationPelvisDegree,
      'footBodyRotationPelvisDegree': footBodyRotationPelvisDegree,
      'footBodyRotationChestDegree': footBodyRotationChestDegree,
      'maxBodyTwistDegree': maxBodyTwistDegree,
      'maxTorsoRotationDegree': maxTorsoRotationDegree,
      'limbMoveDurationMs': limbMoveDurationMs,
      'stabilizationDurationMs': stabilizationDurationMs,
      'balanceTolerancePx': balanceTolerancePx,
    };
  }

  factory SimulationMotionTuning.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final value = json[key];
      return value is num ? value.toDouble() : fallback;
    }

    int readInt(String key, int fallback) {
      final value = json[key];
      return value is num ? value.round() : fallback;
    }

    return SimulationMotionTuning(
      handShoulderFollow: readDouble('handShoulderFollow', 0.46),
      handPelvisFollow: readDouble('handPelvisFollow', 0.05),
      footPelvisFollow: readDouble('footPelvisFollow', 0.55),
      footShoulderFollow: readDouble('footShoulderFollow', 0.0),
      torsoRotationStrength: readDouble('torsoRotationStrength', 0.15),
      pelvisRotationStrength: readDouble('pelvisRotationStrength', 0.15),
      gravitySag: readDouble('gravitySag', 0.12),
      maxBodyTranslationRatio: readDouble('maxBodyTranslationRatio', 0.16),
      maxChestTranslationHeightRatio: readDouble(
        'maxChestTranslationHeightRatio',
        0.04,
      ),
      maxPelvisTranslationHeightRatio: readDouble(
        'maxPelvisTranslationHeightRatio',
        0.03,
      ),
      weightShiftChestTranslationHeightRatio: readDouble(
        'weightShiftChestTranslationHeightRatio',
        0.02,
      ),
      weightShiftPelvisTranslationHeightRatio: readDouble(
        'weightShiftPelvisTranslationHeightRatio',
        0.03,
      ),
      weightShiftChestRotationDegree: readDouble(
        'weightShiftChestRotationDegree',
        8,
      ),
      weightShiftPelvisRotationDegree: readDouble(
        'weightShiftPelvisRotationDegree',
        6,
      ),
      handBodyRotationChestDegree: readDouble(
        'handBodyRotationChestDegree',
        18,
      ),
      handBodyRotationPelvisDegree: readDouble(
        'handBodyRotationPelvisDegree',
        8,
      ),
      footBodyRotationPelvisDegree: readDouble(
        'footBodyRotationPelvisDegree',
        16,
      ),
      footBodyRotationChestDegree: readDouble('footBodyRotationChestDegree', 7),
      maxBodyTwistDegree: readDouble('maxBodyTwistDegree', 22),
      maxTorsoRotationDegree: readDouble('maxTorsoRotationDegree', 35),
      limbMoveDurationMs: readInt('limbMoveDurationMs', 280),
      stabilizationDurationMs: readInt('stabilizationDurationMs', 320),
      balanceTolerancePx: readDouble('balanceTolerancePx', 34),
    );
  }
}

const defaultSimulationMotionTuning = SimulationMotionTuning();
