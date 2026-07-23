import 'dart:math' as math;
import 'dart:ui';

import 'models/body_dimensions.dart';
import 'models/body_rig.dart';
import 'models/limb_orientation.dart';
import 'simulation_ik_solver.dart';
import 'simulation_motion_phase.dart';
import 'simulation_motion_tuning.dart';
import 'simulation_pose_planner.dart';

class BodyRigInput {
  const BodyRigInput({
    required this.leftHand,
    required this.rightHand,
    required this.leftFoot,
    required this.rightFoot,
    required this.connectedSupportPoints,
    required this.imageRect,
    this.bodyAnchorPoints,
    this.anchorLeftHand,
    this.anchorRightHand,
    this.anchorLeftFoot,
    this.anchorRightFoot,
    this.anchorLeftFootWeight = 1.4,
    this.anchorRightFootWeight = 1.4,
    this.anchorShoulderCenter,
    this.anchorPelvisCenter,
    this.dragProgress = 1.0,
    this.motionPhase = MotionPhase.idle,
    this.activeLimb,
    this.leftHandOrientation = LimbOrientation.neutral,
    this.rightHandOrientation = LimbOrientation.neutral,
    this.leftFootOrientation = LimbOrientation.neutral,
    this.rightFootOrientation = LimbOrientation.neutral,
    this.tuning = defaultSimulationMotionTuning,
    this.wallAngleDegree = 0,
  });

  final Offset leftHand;
  final Offset rightHand;
  final Offset leftFoot;
  final Offset rightFoot;
  final List<Offset> connectedSupportPoints;
  final Rect imageRect;
  final List<Offset>? bodyAnchorPoints;
  final Offset? anchorLeftHand;
  final Offset? anchorRightHand;
  final Offset? anchorLeftFoot;
  final Offset? anchorRightFoot;
  final double anchorLeftFootWeight;
  final double anchorRightFootWeight;
  final Offset? anchorShoulderCenter;
  final Offset? anchorPelvisCenter;
  final double dragProgress;
  final MotionPhase motionPhase;
  final BodyRigLimb? activeLimb;
  final LimbOrientation leftHandOrientation;
  final LimbOrientation rightHandOrientation;
  final LimbOrientation leftFootOrientation;
  final LimbOrientation rightFootOrientation;
  final SimulationMotionTuning tuning;
  final double wallAngleDegree;
}

class BodyRigSolver {
  const BodyRigSolver();

  BodyRig solve({
    required BodyRigInput input,
    required BodyDimensions dimensions,
  }) {
    final supportedHands = _supportedHandPoints(input);
    final supportedFeet = _supportedFootPoints(input);
    final supportHandCenter = supportedHands.isEmpty
        ? _average([input.leftHand, input.rightHand])
        : _average(supportedHands);
    final supportFootCenter = supportedFeet.isEmpty
        ? _average([input.leftFoot, input.rightFoot])
        : _average(supportedFeet);
    final desiredHandCenter = _average([input.leftHand, input.rightHand]);
    final desiredFootCenter = _average([input.leftFoot, input.rightFoot]);
    final anchorShoulderBase = Offset.lerp(
      supportFootCenter,
      supportHandCenter,
      0.65,
    )!;
    final anchorPelvisBase = Offset.lerp(
      supportFootCenter,
      supportHandCenter,
      0.35,
    )!;
    final targetShoulderBase = Offset.lerp(
      desiredFootCenter,
      desiredHandCenter,
      0.65,
    )!;
    final targetPelvisBase = Offset.lerp(
      desiredFootCenter,
      desiredHandCenter,
      0.35,
    )!;
    final neutralShoulderBase = switch (input.activeLimb) {
      BodyRigLimb.leftFoot || BodyRigLimb.rightFoot => anchorShoulderBase,
      _ => targetShoulderBase,
    };
    final neutralPelvisBase = switch (input.activeLimb) {
      BodyRigLimb.leftHand || BodyRigLimb.rightHand => anchorPelvisBase,
      _ => targetPelvisBase,
    };
    final reaction = _reactionOffset(input);
    final supportPolygon = _supportPolygon(input.connectedSupportPoints);
    final supportArea = _supportArea(input.connectedSupportPoints);
    final supportCentroid = supportArea.center;
    final cogAnchor = Offset.lerp(
      Offset.lerp(neutralPelvisBase, neutralShoulderBase, 0.42)!,
      supportCentroid,
      0.34,
    )!;
    final sag = Offset(0, dimensions.torsoLength * input.tuning.gravitySag);
    final heightPx = _bodyHeightPx(dimensions);
    final maxChestTranslation =
        heightPx * input.tuning.maxChestTranslationHeightRatio;
    final maxPelvisTranslation =
        heightPx * input.tuning.maxPelvisTranslationHeightRatio;
    final progress = input.dragProgress.clamp(0.0, 1.0).toDouble();
    final phaseWeights = motionPhaseWeightsForProgress(progress);
    final isWeightShift =
        input.motionPhase == MotionPhase.weightShift ||
        phaseWeights.weightShift > 0;
    final isBodyRotation =
        input.motionPhase == MotionPhase.bodyRotation ||
        phaseWeights.bodyRotation > 0;
    final isPreReach = isWeightShift || isBodyRotation;
    final leftHandTarget = _phaseLimbTarget(
      input: input,
      limb: BodyRigLimb.leftHand,
      requested: input.leftHand,
      weights: phaseWeights,
    );
    final rightHandTarget = _phaseLimbTarget(
      input: input,
      limb: BodyRigLimb.rightHand,
      requested: input.rightHand,
      weights: phaseWeights,
    );
    final leftFootTarget = _phaseLimbTarget(
      input: input,
      limb: BodyRigLimb.leftFoot,
      requested: input.leftFoot,
      weights: phaseWeights,
    );
    final rightFootTarget = _phaseLimbTarget(
      input: input,
      limb: BodyRigLimb.rightFoot,
      requested: input.rightFoot,
      weights: phaseWeights,
    );
    final shoulderTarget =
        Offset.lerp(neutralShoulderBase + reaction.shoulder, cogAnchor, 0.18)! +
        sag * 0.25;
    final pelvisTarget =
        Offset.lerp(neutralPelvisBase + reaction.pelvis, cogAnchor, 0.24)! +
        sag;
    final limitedShoulderBase = switch (input.activeLimb) {
      BodyRigLimb.leftFoot ||
      BodyRigLimb.rightFoot => input.anchorShoulderCenter ?? anchorShoulderBase,
      _ => _clampTranslation(
        Offset.lerp(anchorShoulderBase, shoulderTarget, progress)!,
        anchorShoulderBase,
        _expandedLimit(maxChestTranslation, supportArea.score),
      ),
    };
    final limitedPelvisBase = switch (input.activeLimb) {
      BodyRigLimb.leftHand ||
      BodyRigLimb.rightHand => input.anchorPelvisCenter ?? anchorPelvisBase,
      _ => _clampTranslation(
        Offset.lerp(anchorPelvisBase, pelvisTarget, progress)!,
        anchorPelvisBase,
        _expandedLimit(maxPelvisTranslation, supportArea.score),
      ),
    };
    final normalBase = _selectBodyBaseCandidate(
      input: input,
      dimensions: dimensions,
      supportArea: supportArea,
      shoulderBase: limitedShoulderBase,
      pelvisBase: limitedPelvisBase,
      anchorShoulderBase: input.anchorShoulderCenter ?? anchorShoulderBase,
      anchorPelvisBase: input.anchorPelvisCenter ?? anchorPelvisBase,
      maxChestTranslation: _expandedLimit(
        maxChestTranslation,
        supportArea.score,
      ),
      maxPelvisTranslation: _expandedLimit(
        maxPelvisTranslation,
        supportArea.score,
      ),
      progress: progress,
    );
    final phaseBase = isBodyRotation
        ? _bodyRotationBodyBase(
            input: input,
            dimensions: dimensions,
            anchorShoulderBase:
                input.anchorShoulderCenter ?? anchorShoulderBase,
            anchorPelvisBase: input.anchorPelvisCenter ?? anchorPelvisBase,
            heightPx: heightPx,
            progress: progress,
          )
        : isWeightShift
        ? _weightShiftBodyBase(
            input: input,
            dimensions: dimensions,
            anchorShoulderBase:
                input.anchorShoulderCenter ?? anchorShoulderBase,
            anchorPelvisBase: input.anchorPelvisCenter ?? anchorPelvisBase,
            heightPx: heightPx,
            progress: progress,
          )
        : normalBase;
    final reachBlend = phaseWeights.reach;
    final selectedBase = isPreReach && reachBlend < 1
        ? (
            shoulder: Offset.lerp(
              phaseBase.shoulder,
              normalBase.shoulder,
              reachBlend,
            )!,
            pelvis: Offset.lerp(
              phaseBase.pelvis,
              normalBase.pelvis,
              reachBlend,
            )!,
          )
        : normalBase;
    final shoulderBase = selectedBase.shoulder;
    final pelvisBase = selectedBase.pelvis;
    final torso = isPreReach && reachBlend < 1
        ? _fitSegment(
            shoulderBase,
            pelvisBase,
            dimensions.torsoLength,
            input.imageRect,
          )
        : switch (input.activeLimb) {
            BodyRigLimb.leftFoot ||
            BodyRigLimb.rightFoot => _fitSegmentFromShoulder(
              shoulderBase,
              pelvisBase,
              dimensions.torsoLength,
              input.imageRect,
            ),
            BodyRigLimb.leftHand ||
            BodyRigLimb.rightHand => _fitSegmentFromPelvis(
              shoulderBase,
              pelvisBase,
              dimensions.torsoLength,
              input.imageRect,
            ),
            null => _fitSegment(
              shoulderBase,
              pelvisBase,
              dimensions.torsoLength,
              input.imageRect,
            ),
          };
    final shoulderCenter = torso.start;
    final pelvisCenter = torso.end;

    final handTilt =
        _slopeAngle(leftHandTarget, rightHandTarget) *
        (0.28 + reaction.handRotation);
    final footTilt =
        _slopeAngle(leftFootTarget, rightFootTarget) *
        (0.24 + reaction.footRotation);
    final pivot = _rotationPivot(input);
    final pivotLean = pivot == null
        ? 0.0
        : math.atan2(
                cogAnchor.dx - pivot.dx,
                (cogAnchor.dy - pivot.dy).abs() + 1,
              ) *
              0.28;
    final torsoRotationLimit = isWeightShift
        ? input.tuning.weightShiftChestRotation
        : input.tuning.maxTorsoRotation;
    final pelvisRotationLimit = isWeightShift
        ? input.tuning.weightShiftPelvisRotation
        : input.tuning.maxTorsoRotation;
    final bodyLean = _clampAngle(
      math.atan2(
                shoulderCenter.dx - pelvisCenter.dx,
                pelvisCenter.dy - shoulderCenter.dy,
              ) *
              0.65 +
          pivotLean,
      limit: torsoRotationLimit,
    );
    final torsoAngle = _clampAngle(
      bodyLean +
          handTilt * 0.18 +
          footTilt * 0.12 +
          _weightShiftChestPrepRotation(input, progress),
      limit: torsoRotationLimit,
    );
    final bodyRotation = _bodyRotationAngles(
      input: input,
      shoulderCenter: shoulderCenter,
      pelvisCenter: pelvisCenter,
      baseChestAngle: torsoAngle + handTilt,
      basePelvisAngle: torsoAngle + footTilt,
      progress: progress,
      weight: phaseWeights.bodyRotation,
    );
    final shoulderAngle = _limitAngleDelta(
      _clampAngle(
        torsoAngle +
            handTilt +
            _weightShiftChestPrepRotation(input, progress) +
            bodyRotation.chest,
        limit: torsoRotationLimit,
      ),
      torsoAngle,
      input.tuning.maxShoulderPelvisAngleDelta,
    );
    final pelvisAngle = _limitAngleDelta(
      _clampAngle(
        torsoAngle +
            footTilt +
            _weightShiftPelvisPrepRotation(input, progress) +
            bodyRotation.pelvis,
        limit: pelvisRotationLimit,
      ),
      shoulderAngle,
      input.tuning.maxShoulderPelvisAngleDelta,
    );
    final twistedAngles = _limitBodyTwist(
      shoulderAngle: shoulderAngle,
      pelvisAngle: pelvisAngle,
      maxTwist: input.tuning.maxBodyTwist,
    );
    final resolvedShoulderAngle = twistedAngles.shoulder;
    final resolvedPelvisAngle = twistedAngles.pelvis;

    final shoulderAxis = _axisVector(resolvedShoulderAngle);
    final hipAxis = _axisVector(resolvedPelvisAngle);
    final leftShoulder =
        shoulderCenter - shoulderAxis * (dimensions.shoulderWidth / 2);
    final rightShoulder =
        shoulderCenter + shoulderAxis * (dimensions.shoulderWidth / 2);
    final leftHip = pelvisCenter - hipAxis * (dimensions.hipWidth / 2);
    final rightHip = pelvisCenter + hipAxis * (dimensions.hipWidth / 2);

    final leftArm = solveTwoBoneIk(
      root: leftShoulder,
      target: leftHandTarget,
      length1: dimensions.upperArmLength,
      length2: dimensions.forearmLength,
      bendDirection: _elbowBendDirection(
        shoulder: leftShoulder,
        hand: leftHandTarget,
        torsoCenter: Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!,
        isLeft: true,
        orientation: input.leftHandOrientation,
      ),
    );
    final rightArm = solveTwoBoneIk(
      root: rightShoulder,
      target: rightHandTarget,
      length1: dimensions.upperArmLength,
      length2: dimensions.forearmLength,
      bendDirection: _elbowBendDirection(
        shoulder: rightShoulder,
        hand: rightHandTarget,
        torsoCenter: Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!,
        isLeft: false,
        orientation: input.rightHandOrientation,
      ),
    );
    final leftLeg = solveTwoBoneIk(
      root: leftHip,
      target: leftFootTarget,
      length1: dimensions.thighLength,
      length2: dimensions.shinLength,
      bendDirection: _kneeBendDirection(
        hip: leftHip,
        foot: leftFootTarget,
        torsoCenter: Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!,
        isLeft: true,
        orientation: input.leftFootOrientation,
      ),
    );
    final rightLeg = solveTwoBoneIk(
      root: rightHip,
      target: rightFootTarget,
      length1: dimensions.thighLength,
      length2: dimensions.shinLength,
      bendDirection: _kneeBendDirection(
        hip: rightHip,
        foot: rightFootTarget,
        torsoCenter: Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!,
        isLeft: false,
        orientation: input.rightFootOrientation,
      ),
    );

    final torsoUp = _safeNormalize(
      shoulderCenter - pelvisCenter,
      const Offset(0, -1),
    );
    final neckCenter = shoulderCenter + torsoUp * dimensions.neckLength;
    final headCenter = neckCenter + torsoUp * (dimensions.headRadius * 1.25);
    final centerOfMass = _centerOfMass(
      headCenter: headCenter,
      shoulderCenter: shoulderCenter,
      pelvisCenter: pelvisCenter,
      limbPoints: [
        leftShoulder,
        leftArm.jointPosition,
        leftArm.clampedTarget,
        rightShoulder,
        rightArm.jointPosition,
        rightArm.clampedTarget,
        leftHip,
        leftLeg.jointPosition,
        leftLeg.clampedTarget,
        rightHip,
        rightLeg.jointPosition,
        rightLeg.clampedTarget,
      ],
    );

    final supportBounds = supportArea.bounds;
    final balanceScore = _balanceScore(
      centerOfMass,
      supportPolygon,
      supportBounds,
      input.tuning.balanceTolerancePx,
    );
    final smearStability = _smearStability(
      balanceScore: balanceScore,
      wallAngleDegree: input.wallAngleDegree,
      footCount: _footSupportCount(input),
    );
    final balanceStatus = _balanceStatus(balanceScore, smearStability);

    final baseRig = BodyRig(
      headCenter: _clampToRect(headCenter, input.imageRect),
      neckCenter: _clampToRect(neckCenter, input.imageRect),
      shoulderCenter: shoulderCenter,
      pelvisCenter: pelvisCenter,
      leftShoulder: leftShoulder,
      rightShoulder: rightShoulder,
      leftElbow: leftArm.jointPosition,
      rightElbow: rightArm.jointPosition,
      leftHand: _displayLimbTarget(
        input: input,
        limb: BodyRigLimb.leftHand,
        requested: leftHandTarget,
        clamped: leftArm.clampedTarget,
      ),
      rightHand: _displayLimbTarget(
        input: input,
        limb: BodyRigLimb.rightHand,
        requested: rightHandTarget,
        clamped: rightArm.clampedTarget,
      ),
      leftHip: leftHip,
      rightHip: rightHip,
      leftKnee: leftLeg.jointPosition,
      rightKnee: rightLeg.jointPosition,
      leftFoot: _displayLimbTarget(
        input: input,
        limb: BodyRigLimb.leftFoot,
        requested: leftFootTarget,
        clamped: leftLeg.clampedTarget,
      ),
      rightFoot: _displayLimbTarget(
        input: input,
        limb: BodyRigLimb.rightFoot,
        requested: rightFootTarget,
        clamped: rightLeg.clampedTarget,
      ),
      torsoAngle: torsoAngle,
      shoulderAngle: resolvedShoulderAngle,
      pelvisAngle: resolvedPelvisAngle,
      centerOfMass: _clampToRect(centerOfMass, input.imageRect),
      supportPolygon: supportPolygon,
      supportBounds: supportBounds,
      balanceScore: balanceScore,
      smearStability: smearStability,
      balanceStatus: balanceStatus,
      isStable: balanceStatus != BalanceStatus.unstable,
      leftArmReachable: leftArm.reachable,
      rightArmReachable: rightArm.reachable,
      leftLegReachable: leftLeg.reachable,
      rightLegReachable: rightLeg.reachable,
    );
    if (input.activeLimb == null || progress >= 1) return baseRig;

    return const PosePlanner()
        .plan(
          PosePlannerInput(
            currentPose: baseRig,
            movingLimb: input.activeLimb,
            targetHold: _requestedTargetForActiveLimb(input),
            bodyProfile: dimensions,
            supportLimbs: input.connectedSupportPoints,
            wallAngle: input.wallAngleDegree,
            holdConstraints: PosePlannerHoldConstraints(
              allowsHands:
                  input.activeLimb == BodyRigLimb.leftHand ||
                  input.activeLimb == BodyRigLimb.rightHand,
              allowsFeet:
                  input.activeLimb == BodyRigLimb.leftFoot ||
                  input.activeLimb == BodyRigLimb.rightFoot,
            ),
          ),
        )
        .bestPreviewPose;
  }
}

List<Offset> _supportedHandPoints(BodyRigInput input) {
  return [
    input.anchorLeftHand ?? input.leftHand,
    input.anchorRightHand ?? input.rightHand,
  ].nonNulls.toList();
}

List<Offset> _supportedFootPoints(BodyRigInput input) {
  return [
    input.anchorLeftFoot ?? input.leftFoot,
    input.anchorRightFoot ?? input.rightFoot,
  ].nonNulls.toList();
}

double _bodyHeightPx(BodyDimensions dimensions) {
  return dimensions.headRadius * 2 +
      dimensions.neckLength +
      dimensions.torsoLength +
      dimensions.legReach;
}

Offset _requestedTargetForActiveLimb(BodyRigInput input) {
  return switch (input.activeLimb) {
    BodyRigLimb.leftHand => input.leftHand,
    BodyRigLimb.rightHand => input.rightHand,
    BodyRigLimb.leftFoot => input.leftFoot,
    BodyRigLimb.rightFoot => input.rightFoot,
    null => input.leftHand,
  };
}

Offset _displayLimbTarget({
  required BodyRigInput input,
  required BodyRigLimb limb,
  required Offset requested,
  required Offset clamped,
}) {
  if (_isPreReachMotionPhase(input.motionPhase)) return requested;
  if (input.activeLimb == limb) return clamped;
  if (input.connectedSupportPoints.contains(requested)) return requested;
  return clamped;
}

Offset _phaseLimbTarget({
  required BodyRigInput input,
  required BodyRigLimb limb,
  required Offset requested,
  required MotionPhaseWeights weights,
}) {
  final anchor =
      switch (limb) {
        BodyRigLimb.leftHand => input.anchorLeftHand,
        BodyRigLimb.rightHand => input.anchorRightHand,
        BodyRigLimb.leftFoot => input.anchorLeftFoot,
        BodyRigLimb.rightFoot => input.anchorRightFoot,
      } ??
      requested;
  if (input.activeLimb != limb) return anchor;
  final travel = (weights.reach * 0.92 + weights.contact * 0.08)
      .clamp(0.0, 1.0)
      .toDouble();
  return Offset.lerp(anchor, requested, travel)!;
}

bool _isPreReachMotionPhase(MotionPhase phase) {
  return phase == MotionPhase.weightShift || phase == MotionPhase.bodyRotation;
}

({Offset shoulder, Offset pelvis}) _weightShiftBodyBase({
  required BodyRigInput input,
  required BodyDimensions dimensions,
  required Offset anchorShoulderBase,
  required Offset anchorPelvisBase,
  required double heightPx,
  required double progress,
}) {
  final supportCenter = _weightedSupportCenter(input);
  if (supportCenter == null) {
    return (shoulder: anchorShoulderBase, pelvis: anchorPelvisBase);
  }

  final phaseProgress = (progress / 0.25).clamp(0.0, 1.0).toDouble();
  if (phaseProgress <= 0) {
    return (shoulder: anchorShoulderBase, pelvis: anchorPelvisBase);
  }

  final beforeCom = _approxCenterOfMass(
    anchorShoulderBase,
    anchorPelvisBase,
    dimensions,
  );
  final toSupport = supportCenter - beforeCom;
  final maxChestMove =
      heightPx *
      input.tuning.weightShiftChestTranslationHeightRatio *
      phaseProgress;
  final maxPelvisMove =
      heightPx *
      input.tuning.weightShiftPelvisTranslationHeightRatio *
      phaseProgress;

  final isFootMove =
      input.activeLimb == BodyRigLimb.leftFoot ||
      input.activeLimb == BodyRigLimb.rightFoot;
  final isHandMove =
      input.activeLimb == BodyRigLimb.leftHand ||
      input.activeLimb == BodyRigLimb.rightHand;
  final activeReach = _activeBalanceBias(input);
  final handPrep = isHandMove ? activeReach * 0.08 : Offset.zero;
  final footCounter = isFootMove ? activeReach * -0.04 : Offset.zero;

  final pelvisTarget =
      anchorPelvisBase + toSupport * (isFootMove ? 0.95 : 0.48) + footCounter;
  final shoulderTarget =
      anchorShoulderBase + toSupport * (isFootMove ? 0.34 : 0.24) + handPrep;
  final pelvis = _clampTranslation(
    pelvisTarget,
    anchorPelvisBase,
    maxPelvisMove,
  );
  final shoulder = _clampTranslation(
    shoulderTarget,
    anchorShoulderBase,
    maxChestMove,
  );
  final afterCom = _approxCenterOfMass(shoulder, pelvis, dimensions);
  final beforeDistance = (beforeCom - supportCenter).distance;
  final afterDistance = (afterCom - supportCenter).distance;
  if (afterDistance >= beforeDistance) {
    return (shoulder: anchorShoulderBase, pelvis: anchorPelvisBase);
  }

  return (shoulder: shoulder, pelvis: pelvis);
}

({Offset shoulder, Offset pelvis}) _bodyRotationBodyBase({
  required BodyRigInput input,
  required BodyDimensions dimensions,
  required Offset anchorShoulderBase,
  required Offset anchorPelvisBase,
  required double heightPx,
  required double progress,
}) {
  final weightShiftBase = _weightShiftBodyBase(
    input: input,
    dimensions: dimensions,
    anchorShoulderBase: anchorShoulderBase,
    anchorPelvisBase: anchorPelvisBase,
    heightPx: heightPx,
    progress: 0.25,
  );
  final phaseProgress = math.max(
    _bodyRotationProgress(progress),
    motionPhaseWeightsForProgress(progress).bodyRotation,
  );
  if (phaseProgress <= 0) return weightShiftBase;

  final isHandMove =
      input.activeLimb == BodyRigLimb.leftHand ||
      input.activeLimb == BodyRigLimb.rightHand;
  if (!isHandMove) return weightShiftBase;

  final targetDelta = _activeBalanceBias(input);
  final chestMoveLimit = heightPx * 0.02 * phaseProgress;
  final chestPrep = _clampTranslation(
    weightShiftBase.shoulder + targetDelta * 0.12 * phaseProgress,
    weightShiftBase.shoulder,
    chestMoveLimit,
  );
  return (shoulder: chestPrep, pelvis: weightShiftBase.pelvis);
}

Offset? _weightedSupportCenter(BodyRigInput input) {
  final supports = <_WeightedSupportPoint>[];
  void add({
    required BodyRigLimb limb,
    required Offset? point,
    required double weight,
  }) {
    if (point == null || input.activeLimb == limb) return;
    supports.add(_WeightedSupportPoint(point, weight));
  }

  add(limb: BodyRigLimb.leftHand, point: input.anchorLeftHand, weight: 1.0);
  add(limb: BodyRigLimb.rightHand, point: input.anchorRightHand, weight: 1.0);
  add(
    limb: BodyRigLimb.leftFoot,
    point: input.anchorLeftFoot,
    weight: input.anchorLeftFootWeight,
  );
  add(
    limb: BodyRigLimb.rightFoot,
    point: input.anchorRightFoot,
    weight: input.anchorRightFootWeight,
  );

  if (supports.isEmpty) return null;
  var totalWeight = 0.0;
  var x = 0.0;
  var y = 0.0;
  for (final support in supports) {
    totalWeight += support.weight;
    x += support.point.dx * support.weight;
    y += support.point.dy * support.weight;
  }
  if (totalWeight <= 0) return null;
  return Offset(x / totalWeight, y / totalWeight);
}

double _weightShiftChestPrepRotation(BodyRigInput input, double progress) {
  if (input.motionPhase != MotionPhase.weightShift) return 0;
  final delta = switch (input.activeLimb) {
    BodyRigLimb.leftHand =>
      input.leftHand - (input.anchorLeftHand ?? input.leftHand),
    BodyRigLimb.rightHand =>
      input.rightHand - (input.anchorRightHand ?? input.rightHand),
    _ => Offset.zero,
  };
  if (delta == Offset.zero) return 0;
  final phaseProgress = (progress / 0.25).clamp(0.0, 1.0).toDouble();
  final horizontalIntent = (delta.dx / 160).clamp(-1.0, 1.0).toDouble();
  return horizontalIntent *
      input.tuning.weightShiftChestRotation *
      phaseProgress;
}

double _weightShiftPelvisPrepRotation(BodyRigInput input, double progress) {
  if (input.motionPhase != MotionPhase.weightShift) return 0;
  final delta = switch (input.activeLimb) {
    BodyRigLimb.leftFoot =>
      input.leftFoot - (input.anchorLeftFoot ?? input.leftFoot),
    BodyRigLimb.rightFoot =>
      input.rightFoot - (input.anchorRightFoot ?? input.rightFoot),
    _ => Offset.zero,
  };
  if (delta == Offset.zero) return 0;
  final phaseProgress = (progress / 0.25).clamp(0.0, 1.0).toDouble();
  final horizontalIntent = (delta.dx / 170).clamp(-1.0, 1.0).toDouble();
  return horizontalIntent *
      input.tuning.weightShiftPelvisRotation *
      phaseProgress;
}

({double chest, double pelvis}) _bodyRotationAngles({
  required BodyRigInput input,
  required Offset shoulderCenter,
  required Offset pelvisCenter,
  required double baseChestAngle,
  required double basePelvisAngle,
  required double progress,
  required double weight,
}) {
  if (weight <= 0 && input.motionPhase != MotionPhase.bodyRotation) {
    return (chest: 0, pelvis: 0);
  }
  final phaseProgress = math.max(_bodyRotationProgress(progress), weight);
  if (phaseProgress <= 0) return (chest: 0, pelvis: 0);

  final bodyCenter = Offset.lerp(shoulderCenter, pelvisCenter, 0.5)!;
  return switch (input.activeLimb) {
    BodyRigLimb.leftHand => _handBodyRotation(
      target: input.leftHand,
      shoulderCenter: shoulderCenter,
      bodyCenter: bodyCenter,
      isLeft: true,
      baseAngle: baseChestAngle,
      input: input,
      phaseProgress: phaseProgress,
    ),
    BodyRigLimb.rightHand => _handBodyRotation(
      target: input.rightHand,
      shoulderCenter: shoulderCenter,
      bodyCenter: bodyCenter,
      isLeft: false,
      baseAngle: baseChestAngle,
      input: input,
      phaseProgress: phaseProgress,
    ),
    BodyRigLimb.leftFoot => _footBodyRotation(
      target: input.leftFoot,
      pelvisCenter: pelvisCenter,
      bodyCenter: bodyCenter,
      isLeft: true,
      baseAngle: basePelvisAngle,
      input: input,
      phaseProgress: phaseProgress,
    ),
    BodyRigLimb.rightFoot => _footBodyRotation(
      target: input.rightFoot,
      pelvisCenter: pelvisCenter,
      bodyCenter: bodyCenter,
      isLeft: false,
      baseAngle: basePelvisAngle,
      input: input,
      phaseProgress: phaseProgress,
    ),
    null => (chest: 0, pelvis: 0),
  };
}

({double chest, double pelvis}) _handBodyRotation({
  required Offset target,
  required Offset shoulderCenter,
  required Offset bodyCenter,
  required bool isLeft,
  required double baseAngle,
  required BodyRigInput input,
  required double phaseProgress,
}) {
  final chest = _openingRotationDelta(
    center: shoulderCenter,
    target: target,
    bodyCenter: bodyCenter,
    isLeft: isLeft,
    baseAngle: baseAngle,
    limit: input.tuning.handBodyRotationChest,
    phaseProgress: phaseProgress,
  );
  final pelvis = _clampAngle(
    chest * 0.42,
    limit: input.tuning.handBodyRotationPelvis,
  );
  final limited = _limitBodyTwist(
    shoulderAngle: chest,
    pelvisAngle: pelvis,
    maxTwist: input.tuning.maxBodyTwist,
  );
  return (chest: limited.shoulder, pelvis: limited.pelvis);
}

({double chest, double pelvis}) _footBodyRotation({
  required Offset target,
  required Offset pelvisCenter,
  required Offset bodyCenter,
  required bool isLeft,
  required double baseAngle,
  required BodyRigInput input,
  required double phaseProgress,
}) {
  final pelvis = _openingRotationDelta(
    center: pelvisCenter,
    target: target,
    bodyCenter: bodyCenter,
    isLeft: isLeft,
    baseAngle: baseAngle,
    limit: input.tuning.footBodyRotationPelvis,
    phaseProgress: phaseProgress,
  );
  final chest = _clampAngle(
    pelvis * 0.32,
    limit: input.tuning.footBodyRotationChest,
  );
  final limited = _limitBodyTwist(
    shoulderAngle: chest,
    pelvisAngle: pelvis,
    maxTwist: input.tuning.maxBodyTwist,
  );
  return (chest: limited.shoulder, pelvis: limited.pelvis);
}

double _openingRotationDelta({
  required Offset center,
  required Offset target,
  required Offset bodyCenter,
  required bool isLeft,
  required double baseAngle,
  required double limit,
  required double phaseProgress,
}) {
  final targetDirection = _safeNormalize(target - center, target - bodyCenter);
  final desiredAxis = isLeft ? -targetDirection : targetDirection;
  final desired =
      _clampAngle(
        _normalizeAngle(math.atan2(desiredAxis.dy, desiredAxis.dx) - baseAngle),
        limit: limit,
      ) *
      phaseProgress;
  return desired;
}

double _bodyRotationProgress(double progress) {
  return ((progress - 0.25) / 0.25).clamp(0.0, 1.0).toDouble();
}

({double shoulder, double pelvis}) _limitBodyTwist({
  required double shoulderAngle,
  required double pelvisAngle,
  required double maxTwist,
}) {
  final twist = shoulderAngle - pelvisAngle;
  if (twist.abs() <= maxTwist) {
    return (shoulder: shoulderAngle, pelvis: pelvisAngle);
  }
  final excess = twist.abs() - maxTwist;
  final direction = twist.sign;
  return (
    shoulder: shoulderAngle - direction * excess * 0.5,
    pelvis: pelvisAngle + direction * excess * 0.5,
  );
}

double _normalizeAngle(double angle) {
  var normalized = angle;
  while (normalized > math.pi) {
    normalized -= math.pi * 2;
  }
  while (normalized < -math.pi) {
    normalized += math.pi * 2;
  }
  return normalized;
}

class _WeightedSupportPoint {
  const _WeightedSupportPoint(this.point, this.weight);

  final Offset point;
  final double weight;
}

({Offset shoulder, Offset pelvis}) _selectBodyBaseCandidate({
  required BodyRigInput input,
  required BodyDimensions dimensions,
  required _SupportArea supportArea,
  required Offset shoulderBase,
  required Offset pelvisBase,
  required Offset anchorShoulderBase,
  required Offset anchorPelvisBase,
  required double maxChestTranslation,
  required double maxPelvisTranslation,
  required double progress,
}) {
  final balanceDelta =
      (supportArea.center -
          _approxCenterOfMass(shoulderBase, pelvisBase, dimensions)) *
      (0.20 * progress);
  final activeBias = _activeBalanceBias(input) * progress;
  final rawCandidates = <({Offset shoulder, Offset pelvis})>[
    (shoulder: shoulderBase, pelvis: pelvisBase),
    (
      shoulder: shoulderBase + balanceDelta * 0.55,
      pelvis: pelvisBase + balanceDelta * 0.85,
    ),
    (
      shoulder: shoulderBase - activeBias * 0.10,
      pelvis: pelvisBase + balanceDelta * 0.70 - activeBias * 0.18,
    ),
    (
      shoulder: shoulderBase + activeBias * 0.12,
      pelvis: pelvisBase + balanceDelta * 0.55,
    ),
    (
      shoulder: shoulderBase + const Offset(0, -4) * progress,
      pelvis: pelvisBase + const Offset(0, 3) * progress,
    ),
  ];

  var best = rawCandidates.first;
  var bestScore = double.negativeInfinity;
  for (final candidate in rawCandidates) {
    final shoulder = _clampTranslation(
      candidate.shoulder,
      anchorShoulderBase,
      maxChestTranslation,
    );
    final pelvis = _clampTranslation(
      candidate.pelvis,
      anchorPelvisBase,
      maxPelvisTranslation,
    );
    final score = _bodyCandidateScore(
      input: input,
      dimensions: dimensions,
      supportArea: supportArea,
      shoulder: shoulder,
      pelvis: pelvis,
      anchorShoulder: anchorShoulderBase,
      anchorPelvis: anchorPelvisBase,
    );
    if (score > bestScore) {
      bestScore = score;
      best = (shoulder: shoulder, pelvis: pelvis);
    }
  }
  return best;
}

double _bodyCandidateScore({
  required BodyRigInput input,
  required BodyDimensions dimensions,
  required _SupportArea supportArea,
  required Offset shoulder,
  required Offset pelvis,
  required Offset anchorShoulder,
  required Offset anchorPelvis,
}) {
  final com = _approxCenterOfMass(shoulder, pelvis, dimensions);
  final balanceDistance = _distanceToSupportArea(com, supportArea);
  final activeReachPenalty = _activeReachRatio(
    input,
    dimensions,
    shoulder,
    pelvis,
  );
  final movePenalty =
      (shoulder - anchorShoulder).distance * 0.10 +
      (pelvis - anchorPelvis).distance * 0.12;
  final torsoPenalty = ((shoulder - pelvis).distance - dimensions.torsoLength)
      .abs();
  return supportArea.score -
      balanceDistance * 1.8 -
      activeReachPenalty * 28 -
      movePenalty -
      torsoPenalty * 0.8;
}

Offset _approxCenterOfMass(
  Offset shoulder,
  Offset pelvis,
  BodyDimensions dimensions,
) {
  final torsoUp = _safeNormalize(shoulder - pelvis, const Offset(0, -1));
  final head =
      shoulder + torsoUp * (dimensions.neckLength + dimensions.headRadius);
  final limbCenter = Offset.lerp(shoulder, pelvis, 0.5)!;
  return Offset(
    pelvis.dx * 0.50 +
        shoulder.dx * 0.35 +
        head.dx * 0.10 +
        limbCenter.dx * 0.05,
    pelvis.dy * 0.50 +
        shoulder.dy * 0.35 +
        head.dy * 0.10 +
        limbCenter.dy * 0.05,
  );
}

Offset _activeBalanceBias(BodyRigInput input) {
  return switch (input.activeLimb) {
    BodyRigLimb.leftHand =>
      input.leftHand - (input.anchorLeftHand ?? input.leftHand),
    BodyRigLimb.rightHand =>
      input.rightHand - (input.anchorRightHand ?? input.rightHand),
    BodyRigLimb.leftFoot =>
      input.leftFoot - (input.anchorLeftFoot ?? input.leftFoot),
    BodyRigLimb.rightFoot =>
      input.rightFoot - (input.anchorRightFoot ?? input.rightFoot),
    null => Offset.zero,
  };
}

double _activeReachRatio(
  BodyRigInput input,
  BodyDimensions dimensions,
  Offset shoulder,
  Offset pelvis,
) {
  final shoulderAxis = _axisVector(0);
  final hipAxis = _axisVector(0);
  final leftShoulder = shoulder - shoulderAxis * (dimensions.shoulderWidth / 2);
  final rightShoulder =
      shoulder + shoulderAxis * (dimensions.shoulderWidth / 2);
  final leftHip = pelvis - hipAxis * (dimensions.hipWidth / 2);
  final rightHip = pelvis + hipAxis * (dimensions.hipWidth / 2);
  return switch (input.activeLimb) {
    BodyRigLimb.leftHand =>
      ((input.leftHand - leftShoulder).distance / dimensions.armReach - 1)
          .clamp(0, 1)
          .toDouble(),
    BodyRigLimb.rightHand =>
      ((input.rightHand - rightShoulder).distance / dimensions.armReach - 1)
          .clamp(0, 1)
          .toDouble(),
    BodyRigLimb.leftFoot =>
      ((input.leftFoot - leftHip).distance / dimensions.legReach - 1)
          .clamp(0, 1)
          .toDouble(),
    BodyRigLimb.rightFoot =>
      ((input.rightFoot - rightHip).distance / dimensions.legReach - 1)
          .clamp(0, 1)
          .toDouble(),
    null => 0,
  };
}

double _expandedLimit(double base, double supportScore) {
  final expansion = supportScore >= 75
      ? 1.18
      : supportScore >= 45
      ? 1.10
      : 1.0;
  return base * expansion;
}

({Offset start, Offset end}) _fitSegment(
  Offset shoulderBase,
  Offset pelvisBase,
  double length,
  Rect imageRect,
) {
  final midpoint = Offset.lerp(shoulderBase, pelvisBase, 0.5)!;
  final direction = _safeNormalize(
    shoulderBase - pelvisBase,
    const Offset(0, -1),
  );
  final half = direction * (length / 2);
  return (
    start: _clampToRect(midpoint + half, imageRect),
    end: _clampToRect(midpoint - half, imageRect),
  );
}

({Offset start, Offset end}) _fitSegmentFromShoulder(
  Offset shoulderBase,
  Offset pelvisBase,
  double length,
  Rect imageRect,
) {
  final start = _clampToRect(shoulderBase, imageRect);
  final direction = _safeNormalize(
    pelvisBase - shoulderBase,
    const Offset(0, 1),
  );
  return (
    start: start,
    end: _clampToRect(start + direction * length, imageRect),
  );
}

({Offset start, Offset end}) _fitSegmentFromPelvis(
  Offset shoulderBase,
  Offset pelvisBase,
  double length,
  Rect imageRect,
) {
  final end = _clampToRect(pelvisBase, imageRect);
  final direction = _safeNormalize(
    shoulderBase - pelvisBase,
    const Offset(0, -1),
  );
  return (start: _clampToRect(end + direction * length, imageRect), end: end);
}

({Offset shoulder, Offset pelvis, double handRotation, double footRotation})
_reactionOffset(BodyRigInput input) {
  final activeLimb = input.activeLimb;
  if (activeLimb == null) {
    return (
      shoulder: Offset.zero,
      pelvis: Offset.zero,
      handRotation: 0,
      footRotation: 0,
    );
  }

  Offset handDelta(Offset active, Offset opposite) => active - opposite;
  Offset footDelta(Offset active, Offset opposite) => active - opposite;

  switch (activeLimb) {
    case BodyRigLimb.leftHand:
      final delta = handDelta(input.leftHand, input.rightHand);
      return (
        shoulder: delta * input.tuning.handShoulderFollow,
        pelvis: delta * input.tuning.handPelvisFollow,
        handRotation: input.tuning.torsoRotationStrength,
        footRotation: input.tuning.torsoRotationStrength * 0.25,
      );
    case BodyRigLimb.rightHand:
      final delta = handDelta(input.rightHand, input.leftHand);
      return (
        shoulder: delta * input.tuning.handShoulderFollow,
        pelvis: delta * input.tuning.handPelvisFollow,
        handRotation: input.tuning.torsoRotationStrength,
        footRotation: input.tuning.torsoRotationStrength * 0.25,
      );
    case BodyRigLimb.leftFoot:
      final delta = footDelta(input.leftFoot, input.rightFoot);
      return (
        shoulder: delta * input.tuning.footShoulderFollow,
        pelvis: delta * input.tuning.footPelvisFollow,
        handRotation: input.tuning.pelvisRotationStrength * 0.25,
        footRotation: input.tuning.pelvisRotationStrength,
      );
    case BodyRigLimb.rightFoot:
      final delta = footDelta(input.rightFoot, input.leftFoot);
      return (
        shoulder: delta * input.tuning.footShoulderFollow,
        pelvis: delta * input.tuning.footPelvisFollow,
        handRotation: input.tuning.pelvisRotationStrength * 0.25,
        footRotation: input.tuning.pelvisRotationStrength,
      );
  }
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

class _SupportArea {
  const _SupportArea({
    required this.points,
    required this.bounds,
    required this.center,
    required this.score,
  });

  final List<Offset> points;
  final Rect? bounds;
  final Offset center;
  final double score;
}

_SupportArea _supportArea(List<Offset> supportPoints) {
  final polygon = _supportPolygon(supportPoints);
  if (polygon.length >= 3) {
    return _SupportArea(
      points: polygon,
      bounds: _supportBounds(polygon),
      center: _polygonCentroid(polygon),
      score: 100,
    );
  }
  if (polygon.length == 2) {
    final bounds = Rect.fromPoints(polygon.first, polygon.last).inflate(22);
    return _SupportArea(
      points: polygon,
      bounds: bounds,
      center: Offset.lerp(polygon.first, polygon.last, 0.5)!,
      score: 58,
    );
  }
  if (polygon.length == 1) {
    return _SupportArea(
      points: polygon,
      bounds: Rect.fromCircle(center: polygon.first, radius: 28),
      center: polygon.first,
      score: 32,
    );
  }
  return const _SupportArea(
    points: [],
    bounds: null,
    center: Offset.zero,
    score: 12,
  );
}

double _distanceToSupportArea(Offset point, _SupportArea area) {
  if (area.points.length >= 3 && _containsPoint(area.points, point)) return 0;
  if (area.points.length == 2) {
    return _distanceToSegment(point, area.points.first, area.points.last);
  }
  if (area.points.length == 1) {
    return math.max(0, (point - area.points.first).distance - 28);
  }
  final bounds = area.bounds;
  if (bounds != null && bounds.contains(point)) return 0;
  return (point - area.center).distance;
}

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lengthSquared <= 0.0001) return (point - a).distance;
  final ap = point - a;
  final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared)
      .clamp(0.0, 1.0)
      .toDouble();
  final projection = a + ab * t;
  return (point - projection).distance;
}

List<Offset> _supportPolygon(List<Offset> supportPoints) {
  final unique = <Offset>[];
  for (final point in supportPoints) {
    if (!unique.contains(point)) unique.add(point);
  }
  if (unique.length < 3) return unique;
  unique.sort((a, b) {
    final dx = a.dx.compareTo(b.dx);
    return dx == 0 ? a.dy.compareTo(b.dy) : dx;
  });

  double cross(Offset o, Offset a, Offset b) {
    return (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
  }

  final lower = <Offset>[];
  for (final point in unique) {
    while (lower.length >= 2 &&
        cross(lower[lower.length - 2], lower.last, point) <= 0) {
      lower.removeLast();
    }
    lower.add(point);
  }

  final upper = <Offset>[];
  for (final point in unique.reversed) {
    while (upper.length >= 2 &&
        cross(upper[upper.length - 2], upper.last, point) <= 0) {
      upper.removeLast();
    }
    upper.add(point);
  }

  return [...lower.take(lower.length - 1), ...upper.take(upper.length - 1)];
}

Rect? _supportBounds(List<Offset> supportPolygon) {
  if (supportPolygon.length < 3) return null;
  final xs = supportPolygon.map((point) => point.dx);
  final ys = supportPolygon.map((point) => point.dy);
  return Rect.fromLTRB(
    xs.reduce(math.min),
    ys.reduce(math.min),
    xs.reduce(math.max),
    ys.reduce(math.max),
  );
}

double _balanceScore(
  Offset centerOfMass,
  List<Offset> supportPolygon,
  Rect? supportBounds,
  double tolerancePx,
) {
  if (supportPolygon.length < 3 || supportBounds == null) {
    if (supportPolygon.length == 2) {
      final distance = _distanceToSegment(
        centerOfMass,
        supportPolygon.first,
        supportPolygon.last,
      );
      return (62 - distance / math.max(1, tolerancePx) * 24)
          .clamp(22, 62)
          .toDouble();
    }
    if (supportPolygon.length == 1) {
      final distance = (centerOfMass - supportPolygon.first).distance;
      return (42 - distance / math.max(1, tolerancePx) * 18)
          .clamp(12, 42)
          .toDouble();
    }
    return 15;
  }
  final polygonCenter = _polygonCentroid(supportPolygon);
  final maxDistance = math.max(
    1.0,
    supportPolygon
        .map((point) => (point - polygonCenter).distance)
        .fold<double>(0, math.max),
  );
  final distanceRatio = ((centerOfMass - polygonCenter).distance / maxDistance)
      .clamp(0.0, 1.5);
  if (_containsPoint(supportPolygon, centerOfMass)) {
    return (100 - distanceRatio * 34).clamp(66, 100).toDouble();
  }

  final nearBounds = supportBounds.inflate(tolerancePx);
  if (nearBounds.contains(centerOfMass)) {
    return (62 - (distanceRatio - 1).clamp(0.0, 0.5) * 44)
        .clamp(40, 65)
        .toDouble();
  }
  return 20;
}

double _smearStability({
  required double balanceScore,
  required double wallAngleDegree,
  required int footCount,
}) {
  final wallPenalty = wallAngleDegree.abs().clamp(0, 45) / 45 * 24;
  final footBonus = footCount * 8;
  return (balanceScore + footBonus - wallPenalty).clamp(0, 100).toDouble();
}

BalanceStatus _balanceStatus(double balanceScore, double smearStability) {
  final combined = balanceScore * 0.78 + smearStability * 0.22;
  if (combined >= 68) return BalanceStatus.stable;
  if (combined >= 38) return BalanceStatus.nearLimit;
  return BalanceStatus.unstable;
}

Offset? _rotationPivot(BodyRigInput input) {
  return switch (input.activeLimb) {
    BodyRigLimb.leftHand => input.rightHand,
    BodyRigLimb.rightHand => input.leftHand,
    BodyRigLimb.leftFoot => input.rightFoot,
    BodyRigLimb.rightFoot => input.leftFoot,
    null => null,
  };
}

int _footSupportCount(BodyRigInput input) {
  var count = 0;
  if (input.connectedSupportPoints.contains(input.leftFoot)) count++;
  if (input.connectedSupportPoints.contains(input.rightFoot)) count++;
  return count;
}

bool _containsPoint(List<Offset> polygon, Offset point) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final pi = polygon[i];
    final pj = polygon[j];
    final intersects =
        ((pi.dy > point.dy) != (pj.dy > point.dy)) &&
        (point.dx <
            (pj.dx - pi.dx) * (point.dy - pi.dy) / (pj.dy - pi.dy) + pi.dx);
    if (intersects) inside = !inside;
  }
  return inside;
}

Offset _polygonCentroid(List<Offset> polygon) {
  if (polygon.isEmpty) return Offset.zero;
  if (polygon.length < 3) return _average(polygon);
  var signedArea = 0.0;
  var cx = 0.0;
  var cy = 0.0;
  for (var i = 0; i < polygon.length; i++) {
    final current = polygon[i];
    final next = polygon[(i + 1) % polygon.length];
    final cross = current.dx * next.dy - next.dx * current.dy;
    signedArea += cross;
    cx += (current.dx + next.dx) * cross;
    cy += (current.dy + next.dy) * cross;
  }
  signedArea *= 0.5;
  if (signedArea.abs() < 0.0001) return _average(polygon);
  return Offset(cx / (6 * signedArea), cy / (6 * signedArea));
}

Offset _clampTranslation(Offset target, Offset origin, double maxDistance) {
  final delta = target - origin;
  if (delta.distance <= maxDistance) return target;
  return origin + _safeNormalize(delta, Offset.zero) * maxDistance;
}

double _limitAngleDelta(double value, double reference, double maxDelta) {
  return value.clamp(reference - maxDelta, reference + maxDelta).toDouble();
}

Offset _elbowBendDirection({
  required Offset shoulder,
  required Offset hand,
  required Offset torsoCenter,
  required bool isLeft,
  required LimbOrientation orientation,
}) {
  final side = isLeft ? -1.0 : 1.0;
  final toTorso = _safeNormalize(torsoCenter - shoulder, Offset(0, 1));
  final inward = Offset(-side, 0);
  final outward = Offset(side, 0);
  final natural = Offset(
    outward.dx * 0.55,
    hand.dy < shoulder.dy ? -0.25 : 0.72,
  );
  return switch (orientation) {
    LimbOrientation.neutral => _safeNormalize(natural, outward),
    LimbOrientation.inside => _safeNormalize(
      inward * 0.85 + toTorso * 0.25 + natural * 0.20,
      natural,
    ),
    LimbOrientation.outside => _safeNormalize(
      outward * 0.95 + natural * 0.20,
      natural,
    ),
  };
}

Offset _kneeBendDirection({
  required Offset hip,
  required Offset foot,
  required Offset torsoCenter,
  required bool isLeft,
  required LimbOrientation orientation,
}) {
  final side = isLeft ? -1.0 : 1.0;
  final toTorso = _safeNormalize(torsoCenter - hip, Offset(0, -1));
  final inward = Offset(-side, 0);
  final outward = Offset(side, 0);
  final footSide = foot.dx < hip.dx ? -1.0 : 1.0;
  final natural = Offset(footSide * 0.45 + side * 0.25, 0.9);
  return switch (orientation) {
    LimbOrientation.neutral => _safeNormalize(natural, outward),
    LimbOrientation.inside => _safeNormalize(
      inward * 0.65 + toTorso * 0.25 + natural * 0.35,
      natural,
    ),
    LimbOrientation.outside => _safeNormalize(
      outward * 0.85 + natural * 0.30,
      natural,
    ),
  };
}

Offset _average(List<Offset> points) {
  if (points.isEmpty) return Offset.zero;
  final total = points.reduce((a, b) => a + b);
  return Offset(total.dx / points.length, total.dy / points.length);
}

double _slopeAngle(Offset left, Offset right) {
  return math.atan2(right.dy - left.dy, right.dx - left.dx);
}

double _clampAngle(double value, {required double limit}) {
  return value.clamp(-limit, limit);
}

Offset _axisVector(double angle) => Offset(math.cos(angle), math.sin(angle));

Offset _safeNormalize(Offset value, Offset fallback) {
  final distance = value.distance;
  if (distance <= 0.0001) return fallback;
  return value / distance;
}

Offset _clampToRect(Offset point, Rect rect) {
  final safeRect = rect.deflate(24);
  if (safeRect.isEmpty) return point;
  return Offset(
    point.dx.clamp(safeRect.left, safeRect.right),
    point.dy.clamp(safeRect.top, safeRect.bottom),
  );
}
