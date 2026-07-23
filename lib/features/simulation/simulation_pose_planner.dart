import 'dart:math' as math;
import 'dart:ui';

import 'models/body_dimensions.dart';
import 'models/body_rig.dart';
import 'models/simulation_feasibility.dart';
import 'grip_stability_evaluator.dart';
import 'simulation_com_planner.dart';

class PosePlannerInput {
  const PosePlannerInput({
    required this.currentPose,
    required this.movingLimb,
    required this.targetHold,
    required this.bodyProfile,
    required this.supportLimbs,
    required this.wallAngle,
    required this.holdConstraints,
  });

  final BodyRig currentPose;
  final BodyRigLimb? movingLimb;
  final Offset targetHold;
  final BodyDimensions bodyProfile;
  final List<Offset> supportLimbs;
  final double wallAngle;
  final PosePlannerHoldConstraints holdConstraints;
}

class PosePlannerHoldConstraints {
  const PosePlannerHoldConstraints({
    this.allowsHands = true,
    this.allowsFeet = true,
    this.allowsMatch = true,
  });

  final bool allowsHands;
  final bool allowsFeet;
  final bool allowsMatch;
}

class PosePlannerResult {
  const PosePlannerResult({
    required this.bestPreviewPose,
    required this.score,
    required this.candidateCount,
  });

  final BodyRig bestPreviewPose;
  final double score;
  final int candidateCount;
}

class PosePlanner {
  const PosePlanner();

  PosePlannerResult plan(PosePlannerInput input) {
    if (input.movingLimb == null || input.supportLimbs.isEmpty) {
      return PosePlannerResult(
        bestPreviewPose: input.currentPose,
        score: 0,
        candidateCount: 1,
      );
    }

    final desired = const ComPlanner().plan(
      ComPlannerInput(
        currentPose: input.currentPose,
        supportLimbs: input.supportLimbs,
        movingLimb: input.movingLimb,
        targetHold: input.targetHold,
        bodyProfile: input.bodyProfile,
        wallAngle: input.wallAngle,
      ),
    );
    final candidates = _generateCandidates(input, desired);
    var bestPose = input.currentPose;
    var bestScore = double.negativeInfinity;
    for (final candidate in candidates) {
      final score = _scoreCandidate(input, desired, candidate);
      if (score > bestScore) {
        bestScore = score;
        bestPose = candidate;
      }
    }

    return PosePlannerResult(
      bestPreviewPose: bestPose,
      score: bestScore,
      candidateCount: candidates.length,
    );
  }

  List<BodyRig> _generateCandidates(
    PosePlannerInput input,
    DesiredComPlan desired,
  ) {
    final pose = input.currentPose;
    final targetDirection = _safeNormalize(
      input.targetHold - _movingRoot(input),
      const Offset(1, 0),
    );
    final balanceDirection = _safeNormalize(
      desired.desiredCOM - pose.centerOfMass,
      Offset.zero,
    );
    final sideDirection = Offset(-targetDirection.dy, targetDirection.dx);
    final isHand = _isHand(input.movingLimb);
    final height = _bodyHeightPx(input.bodyProfile);
    final chestMove = height * (isHand ? 0.018 : 0.010);
    final pelvisMove = height * (isHand ? 0.010 : 0.018);
    final chestAngles = isHand
        ? const [-8.0, 0.0, 8.0]
        : const [-3.0, 0.0, 3.0];
    final pelvisAngles = isHand
        ? const [-3.0, 0.0, 3.0]
        : const [-7.0, 0.0, 7.0];
    final trajectories = const [-0.10, 0.0, 0.10];
    final candidates = <BodyRig>[];

    for (final chestAngleDegree in chestAngles) {
      for (final pelvisAngleDegree in pelvisAngles) {
        for (final trajectoryBias in trajectories) {
          final rawChestShift =
              (desired.desiredChest - pose.shoulderCenter) * 0.72 +
              balanceDirection * (chestMove * 0.20) +
              targetDirection * (isHand ? chestMove * 0.26 : chestMove * 0.08);
          final rawPelvisShift =
              (desired.desiredPelvis - pose.pelvisCenter) * 0.78 +
              balanceDirection * (pelvisMove * 0.24) +
              targetDirection *
                  (isHand ? pelvisMove * 0.06 : pelvisMove * 0.22) +
              sideDirection * (pelvisMove * trajectoryBias);
          final chestShift = _clampVector(rawChestShift, height * 0.006);
          final pelvisShift = _clampVector(rawPelvisShift, height * 0.007);
          final chestAngle =
              pose.shoulderAngle + chestAngleDegree * math.pi / 180;
          final pelvisAngle =
              pose.pelvisAngle + pelvisAngleDegree * math.pi / 180;
          final trajectory = _movingPoint(input);
          final adjustedTrajectory = Offset.lerp(
            trajectory,
            input.targetHold,
            (0.10 + trajectoryBias).clamp(0.0, 0.22).toDouble(),
          )!;
          candidates.add(
            _poseWithCandidate(
              input: input,
              chestCenter: pose.shoulderCenter + chestShift,
              pelvisCenter: pose.pelvisCenter + pelvisShift,
              chestAngle: chestAngle,
              pelvisAngle: pelvisAngle,
              movingPoint: adjustedTrajectory,
            ),
          );
        }
      }
    }

    candidates.add(pose);
    return candidates;
  }

  BodyRig _poseWithCandidate({
    required PosePlannerInput input,
    required Offset chestCenter,
    required Offset pelvisCenter,
    required double chestAngle,
    required double pelvisAngle,
    required Offset movingPoint,
  }) {
    final dimensions = input.bodyProfile;
    final pose = input.currentPose;
    final torso = _fitTorso(chestCenter, pelvisCenter, dimensions.torsoLength);
    final shoulderCenter = torso.start;
    final pelvisCenterFixed = torso.end;
    final shoulderAxis = Offset(math.cos(chestAngle), math.sin(chestAngle));
    final hipAxis = Offset(math.cos(pelvisAngle), math.sin(pelvisAngle));
    final leftShoulder =
        shoulderCenter - shoulderAxis * (dimensions.shoulderWidth / 2);
    final rightShoulder =
        shoulderCenter + shoulderAxis * (dimensions.shoulderWidth / 2);
    final leftHip = pelvisCenterFixed - hipAxis * (dimensions.hipWidth / 2);
    final rightHip = pelvisCenterFixed + hipAxis * (dimensions.hipWidth / 2);
    final headDirection = _safeNormalize(
      shoulderCenter - pelvisCenterFixed,
      const Offset(0, -1),
    );
    final neckCenter = shoulderCenter + headDirection * dimensions.neckLength;
    final headCenter =
        neckCenter + headDirection * (dimensions.headRadius * 1.25);
    final leftHand = input.movingLimb == BodyRigLimb.leftHand
        ? movingPoint
        : pose.leftHand;
    final rightHand = input.movingLimb == BodyRigLimb.rightHand
        ? movingPoint
        : pose.rightHand;
    final leftFoot = input.movingLimb == BodyRigLimb.leftFoot
        ? movingPoint
        : pose.leftFoot;
    final rightFoot = input.movingLimb == BodyRigLimb.rightFoot
        ? movingPoint
        : pose.rightFoot;
    final leftElbow = _jointBetween(
      root: leftShoulder,
      target: leftHand,
      bend: const Offset(-0.35, 0.72),
    );
    final rightElbow = _jointBetween(
      root: rightShoulder,
      target: rightHand,
      bend: const Offset(0.35, 0.72),
    );
    final leftKnee = _jointBetween(
      root: leftHip,
      target: leftFoot,
      bend: const Offset(-0.25, 0.82),
    );
    final rightKnee = _jointBetween(
      root: rightHip,
      target: rightFoot,
      bend: const Offset(0.25, 0.82),
    );
    final centerOfMass = _centerOfMass(
      headCenter: headCenter,
      shoulderCenter: shoulderCenter,
      pelvisCenter: pelvisCenterFixed,
      limbPoints: [
        leftShoulder,
        leftElbow,
        leftHand,
        rightShoulder,
        rightElbow,
        rightHand,
        leftHip,
        leftKnee,
        leftFoot,
        rightHip,
        rightKnee,
        rightFoot,
      ],
    );
    final balanceScore = _balanceScore(centerOfMass, input.supportLimbs);
    final balanceStatus = balanceScore >= 68
        ? BalanceStatus.stable
        : balanceScore >= 38
        ? BalanceStatus.nearLimit
        : BalanceStatus.unstable;

    return pose.copyWith(
      headCenter: headCenter,
      neckCenter: neckCenter,
      shoulderCenter: shoulderCenter,
      pelvisCenter: pelvisCenterFixed,
      leftShoulder: leftShoulder,
      rightShoulder: rightShoulder,
      leftHip: leftHip,
      rightHip: rightHip,
      leftElbow: leftElbow,
      rightElbow: rightElbow,
      leftKnee: leftKnee,
      rightKnee: rightKnee,
      leftHand: leftHand,
      rightHand: rightHand,
      leftFoot: leftFoot,
      rightFoot: rightFoot,
      shoulderAngle: chestAngle,
      pelvisAngle: pelvisAngle,
      torsoAngle: math.atan2(
        shoulderCenter.dx - pelvisCenterFixed.dx,
        pelvisCenterFixed.dy - shoulderCenter.dy,
      ),
      centerOfMass: centerOfMass,
      balanceScore: balanceScore,
      smearStability: (balanceScore - input.wallAngle.abs() * 0.45)
          .clamp(0, 100)
          .toDouble(),
      balanceStatus: balanceStatus,
      isStable: balanceStatus != BalanceStatus.unstable,
    );
  }

  double _scoreCandidate(
    PosePlannerInput input,
    DesiredComPlan desired,
    BodyRig candidate,
  ) {
    final comDistance = (candidate.centerOfMass - desired.desiredCOM).distance;
    final reachRatio = _reachRatio(input, candidate);
    final reachDistance = _reachDistance(input, candidate);
    final reachRegressionPenalty =
        math.max(0, reachDistance - _reachDistance(input, input.currentPose)) *
        12;
    final activeExtensionPenalty = math.max(0, reachRatio - 0.72) * 90;
    final handExtensionPenalty =
        _limbExtension(
          candidate.leftShoulder,
          candidate.leftHand,
          input.bodyProfile.armReach,
        ) +
        _limbExtension(
          candidate.rightShoulder,
          candidate.rightHand,
          input.bodyProfile.armReach,
        );
    final legExtensionPenalty =
        _limbExtension(
          candidate.leftHip,
          candidate.leftFoot,
          input.bodyProfile.legReach,
        ) +
        _limbExtension(
          candidate.rightHip,
          candidate.rightFoot,
          input.bodyProfile.legReach,
        );
    final supportPenalty = _supportDriftPenalty(input, candidate);
    final energyScore = _energyScore(input, candidate);
    final naturalPoseScore = _naturalPoseScore(input, desired, candidate);
    final gripStability = const GripStabilityEvaluator().evaluate(
      GripStabilityEvaluatorInput(
        pose: candidate,
        movingLimb: input.movingLimb!,
        targetHold: null,
        wallAngle: input.wallAngle,
        bodyProfile: input.bodyProfile,
        centerOfMass: candidate.centerOfMass,
        supportLimbs: input.supportLimbs,
        reachCheckResult: _reachCheckForRatio(input, reachRatio),
      ),
    );
    final gripPenalty = switch (gripStability.status) {
      GripStabilityStatus.stable => 0.0,
      GripStabilityStatus.marginal => 10.0,
      GripStabilityStatus.unstable => 80.0,
    };
    final continuityPenalty =
        (_movingPointFromPose(candidate, input.movingLimb) -
                _movingPointFromPose(input.currentPose, input.movingLimb))
            .distance *
        0.18;
    final constraintPenalty = _constraintPenalty(input);

    return naturalPoseScore +
        candidate.balanceScore * 0.82 -
        comDistance * 0.76 -
        reachDistance * 0.16 -
        reachRegressionPenalty -
        supportPenalty * 4.0 -
        activeExtensionPenalty -
        handExtensionPenalty * 18 -
        legExtensionPenalty * 16 -
        energyScore -
        (1 - gripStability.score) * 18 -
        gripPenalty -
        continuityPenalty -
        constraintPenalty;
  }

  ReachCheckResult _reachCheckForRatio(PosePlannerInput input, double ratio) {
    final isHand = _isHand(input.movingLimb);
    final extendedLimit = 1.0;
    final difficultLimit = isHand ? 1.15 : 1.10;
    if (ratio <= 0.85) {
      return ReachCheckResult(
        isAllowed: true,
        ratio: ratio,
        status: ReachCheckStatus.comfortable,
        message: '가능',
      );
    }
    if (ratio <= extendedLimit) {
      return ReachCheckResult(
        isAllowed: true,
        ratio: ratio,
        status: ReachCheckStatus.extended,
        message: '많이 뻗음',
      );
    }
    if (ratio <= difficultLimit) {
      return ReachCheckResult(
        isAllowed: true,
        ratio: ratio,
        status: ReachCheckStatus.difficult,
        message: '주의',
      );
    }
    return ReachCheckResult(
      isAllowed: false,
      ratio: ratio,
      status: ReachCheckStatus.blocked,
      message: '이동 불가',
    );
  }

  double _energyScore(PosePlannerInput input, BodyRig candidate) {
    final armExtension =
        _extensionRatio(
          candidate.leftShoulder,
          candidate.leftHand,
          input.bodyProfile.armReach,
        ) +
        _extensionRatio(
          candidate.rightShoulder,
          candidate.rightHand,
          input.bodyProfile.armReach,
        );
    final legExtension =
        _extensionRatio(
          candidate.leftHip,
          candidate.leftFoot,
          input.bodyProfile.legReach,
        ) +
        _extensionRatio(
          candidate.rightHip,
          candidate.rightFoot,
          input.bodyProfile.legReach,
        );
    final torsoRotation =
        (candidate.shoulderAngle - input.currentPose.shoulderAngle).abs() +
        (candidate.pelvisAngle - input.currentPose.pelvisAngle).abs();
    final pelvisMove =
        (candidate.pelvisCenter - input.currentPose.pelvisCenter).distance /
        math.max(1, _bodyHeightPx(input.bodyProfile));
    final kneeBend =
        _jointBendRatio(
          candidate.leftHip,
          candidate.leftKnee,
          candidate.leftFoot,
        ) +
        _jointBendRatio(
          candidate.rightHip,
          candidate.rightKnee,
          candidate.rightFoot,
        );

    return armExtension * 3 +
        legExtension * 2 +
        torsoRotation * 1 +
        pelvisMove * 1 +
        kneeBend * 0.5;
  }

  double _naturalPoseScore(
    PosePlannerInput input,
    DesiredComPlan desired,
    BodyRig candidate,
  ) {
    final armNatural =
        _naturalExtensionScore(
          candidate.leftShoulder,
          candidate.leftHand,
          input.bodyProfile.armReach,
        ) +
        _naturalExtensionScore(
          candidate.rightShoulder,
          candidate.rightHand,
          input.bodyProfile.armReach,
        );
    final legNatural =
        _naturalExtensionScore(
          candidate.leftHip,
          candidate.leftFoot,
          input.bodyProfile.legReach,
        ) +
        _naturalExtensionScore(
          candidate.rightHip,
          candidate.rightFoot,
          input.bodyProfile.legReach,
        );
    final twistPenalty =
        (candidate.shoulderAngle - candidate.pelvisAngle).abs() * 22;
    final comScore =
        36 - (candidate.centerOfMass - desired.desiredCOM).distance * 0.42;
    final overRotationPenalty =
        math.max(0, candidate.shoulderAngle.abs() - 24 * math.pi / 180) * 24 +
        math.max(0, candidate.pelvisAngle.abs() - 22 * math.pi / 180) * 24;

    return armNatural * 16 +
        legNatural * 14 +
        comScore -
        twistPenalty -
        overRotationPenalty;
  }

  double _reachRatio(PosePlannerInput input, BodyRig candidate) {
    final length = _isHand(input.movingLimb)
        ? input.bodyProfile.armReach
        : input.bodyProfile.legReach;
    return _reachDistance(input, candidate) / math.max(1, length);
  }

  double _reachDistance(PosePlannerInput input, BodyRig candidate) {
    final root = switch (input.movingLimb) {
      BodyRigLimb.leftHand => candidate.leftShoulder,
      BodyRigLimb.rightHand => candidate.rightShoulder,
      BodyRigLimb.leftFoot => candidate.leftHip,
      BodyRigLimb.rightFoot => candidate.rightHip,
      null => candidate.shoulderCenter,
    };
    return (input.targetHold - root).distance;
  }

  double _supportDriftPenalty(PosePlannerInput input, BodyRig candidate) {
    var penalty = 0.0;
    for (final support in input.supportLimbs) {
      final distances = [
        (candidate.leftHand - support).distance,
        (candidate.rightHand - support).distance,
        (candidate.leftFoot - support).distance,
        (candidate.rightFoot - support).distance,
      ];
      penalty += distances.reduce(math.min);
    }
    return penalty;
  }

  double _constraintPenalty(PosePlannerInput input) {
    final isHand = _isHand(input.movingLimb);
    if (isHand && !input.holdConstraints.allowsHands) return 1000;
    if (!isHand && !input.holdConstraints.allowsFeet) return 1000;
    return 0;
  }

  Offset _movingRoot(PosePlannerInput input) {
    final pose = input.currentPose;
    return switch (input.movingLimb) {
      BodyRigLimb.leftHand => pose.leftShoulder,
      BodyRigLimb.rightHand => pose.rightShoulder,
      BodyRigLimb.leftFoot => pose.leftHip,
      BodyRigLimb.rightFoot => pose.rightHip,
      null => pose.shoulderCenter,
    };
  }

  Offset _movingPoint(PosePlannerInput input) {
    return _movingPointFromPose(input.currentPose, input.movingLimb);
  }
}

Offset _movingPointFromPose(BodyRig pose, BodyRigLimb? limb) {
  return switch (limb) {
    BodyRigLimb.leftHand => pose.leftHand,
    BodyRigLimb.rightHand => pose.rightHand,
    BodyRigLimb.leftFoot => pose.leftFoot,
    BodyRigLimb.rightFoot => pose.rightFoot,
    null => pose.centerOfMass,
  };
}

bool _isHand(BodyRigLimb? limb) {
  return limb == BodyRigLimb.leftHand || limb == BodyRigLimb.rightHand;
}

double _bodyHeightPx(BodyDimensions dimensions) {
  return dimensions.headRadius * 2 +
      dimensions.neckLength +
      dimensions.torsoLength +
      dimensions.legReach;
}

({Offset start, Offset end}) _fitTorso(
  Offset shoulderCenter,
  Offset pelvisCenter,
  double length,
) {
  final center = Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!;
  final direction = _safeNormalize(
    shoulderCenter - pelvisCenter,
    const Offset(0, -1),
  );
  return (
    start: center + direction * (length / 2),
    end: center - direction * (length / 2),
  );
}

Offset _jointBetween({
  required Offset root,
  required Offset target,
  required Offset bend,
}) {
  final midpoint = Offset.lerp(root, target, 0.5)!;
  final distance = (target - root).distance;
  final bendAmount = (42 - distance * 0.10).clamp(8, 42).toDouble();
  return midpoint + _safeNormalize(bend, const Offset(0, 1)) * bendAmount;
}

Offset _centerOfMass({
  required Offset headCenter,
  required Offset shoulderCenter,
  required Offset pelvisCenter,
  required List<Offset> limbPoints,
}) {
  final limbCenter = _average(limbPoints);
  return Offset(
    pelvisCenter.dx * 0.50 +
        shoulderCenter.dx * 0.35 +
        headCenter.dx * 0.10 +
        limbCenter.dx * 0.05,
    pelvisCenter.dy * 0.50 +
        shoulderCenter.dy * 0.35 +
        headCenter.dy * 0.10 +
        limbCenter.dy * 0.05,
  );
}

double _balanceScore(Offset centerOfMass, List<Offset> supportLimbs) {
  if (supportLimbs.isEmpty) return 15;
  final supportCenter = _average(supportLimbs);
  final spread = supportLimbs
      .map((point) => (point - supportCenter).distance)
      .fold<double>(24, math.max);
  final distance = (centerOfMass - supportCenter).distance;
  return (100 - distance / math.max(1, spread) * 46).clamp(16, 100).toDouble();
}

double _limbExtension(Offset root, Offset end, double length) {
  final ratio = (end - root).distance / math.max(1, length);
  if (ratio <= 0.75) return 0;
  return math.pow(ratio - 0.75, 2).toDouble();
}

double _extensionRatio(Offset root, Offset end, double length) {
  return ((end - root).distance / math.max(1, length))
      .clamp(0.0, 1.4)
      .toDouble();
}

double _naturalExtensionScore(Offset root, Offset end, double length) {
  final ratio = _extensionRatio(root, end, length);
  return (1 - (ratio - 0.68).abs() / 0.42).clamp(0.0, 1.0).toDouble();
}

double _jointBendRatio(Offset root, Offset joint, Offset end) {
  final straight = (end - root).distance;
  final bent = (joint - root).distance + (end - joint).distance;
  return (1 - straight / math.max(1, bent)).clamp(0.0, 1.0).toDouble();
}

Offset _average(List<Offset> points) {
  if (points.isEmpty) return Offset.zero;
  final total = points.reduce((a, b) => a + b);
  return Offset(total.dx / points.length, total.dy / points.length);
}

Offset _clampVector(Offset value, double maxDistance) {
  if (value.distance <= maxDistance) return value;
  return _safeNormalize(value, Offset.zero) * maxDistance;
}

Offset _safeNormalize(Offset value, Offset fallback) {
  final distance = value.distance;
  if (distance <= 0.0001) return fallback;
  return value / distance;
}
