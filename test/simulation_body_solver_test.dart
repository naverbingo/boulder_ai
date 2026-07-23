import 'dart:math' as math;
import 'dart:ui';

import 'package:boulder_ai/features/simulation/models/body_dimensions.dart';
import 'package:boulder_ai/features/simulation/models/body_rig.dart';
import 'package:boulder_ai/features/simulation/models/limb_orientation.dart';
import 'package:boulder_ai/features/simulation/models/simulation_feasibility.dart';
import 'package:boulder_ai/features/simulation/grip_stability_evaluator.dart';
import 'package:boulder_ai/features/simulation/simulation_body_solver.dart';
import 'package:boulder_ai/features/simulation/simulation_com_planner.dart';
import 'package:boulder_ai/features/simulation/simulation_ik_solver.dart';
import 'package:boulder_ai/features/simulation/simulation_motion_phase.dart';
import 'package:boulder_ai/features/simulation/simulation_state.dart';
import 'package:boulder_ai/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('body dimensions converts profile measurements to pixels', () {
    final dimensions = BodyDimensions.fromProfile(
      const UserProfile(heightCm: 180, armSpanCm: 184, legLengthCm: 92),
      cmPerPixel: 0.5,
    );

    expect(dimensions.armReach, greaterThan(120));
    expect(dimensions.legReach, closeTo(184, 0.001));
    expect(dimensions.shoulderWidth, greaterThan(dimensions.hipWidth));
    expect(dimensions.torsoLength, greaterThan(80));
  });

  test(
    'body dimensions fallback uses image extent instead of oversized cm scale',
    () {
      final dimensions = BodyDimensions.fromProfile(
        const UserProfile(heightCm: 180, armSpanCm: 184, legLengthCm: 92),
        fallbackImageExtent: 400,
      );

      expect(dimensions.armReach, closeTo(400 * 0.18 * (184 / 170), 0.001));
      expect(dimensions.legReach, lessThan(80));
      expect(dimensions.torsoLength, lessThan(70));
      expect(dimensions.headRadius, lessThan(10));
    },
  );

  test('two bone IK bends a reachable limb and clamps unreachable targets', () {
    final reachable = solveTwoBoneIk(
      root: Offset.zero,
      target: const Offset(80, 40),
      length1: 60,
      length2: 60,
      bendDirection: const Offset(0, 1),
    );

    expect(reachable.reachable, isTrue);
    expect(reachable.jointPosition.dy, isNonZero);

    final unreachable = solveTwoBoneIk(
      root: Offset.zero,
      target: const Offset(200, 0),
      length1: 50,
      length2: 50,
      bendDirection: const Offset(0, 1),
    );

    expect(unreachable.reachable, isFalse);
    expect(unreachable.clampedTarget.distance, closeTo(100, 0.001));
  });

  test('two bone IK straightens as the target approaches max reach', () {
    final close = solveTwoBoneIk(
      root: Offset.zero,
      target: const Offset(55, 0),
      length1: 50,
      length2: 50,
      bendDirection: const Offset(0, 1),
    );
    final far = solveTwoBoneIk(
      root: Offset.zero,
      target: const Offset(92, 0),
      length1: 50,
      length2: 50,
      bendDirection: const Offset(0, 1),
    );

    expect(far.jointPosition.dy.abs(), lessThan(close.jointPosition.dy.abs()));
  });

  test('body rig moves shoulder and pelvis toward active side targets', () {
    final dimensions = BodyDimensions.fromProfile(
      const UserProfile(heightCm: 170, armSpanCm: 174, legLengthCm: 86),
    );
    final solver = const BodyRigSolver();
    final rect = const Rect.fromLTWH(0, 0, 400, 600);
    final neutral = solver.solve(
      input: BodyRigInput(
        leftHand: Offset(150, 180),
        rightHand: Offset(250, 180),
        leftFoot: Offset(160, 430),
        rightFoot: Offset(240, 430),
        connectedSupportPoints: const [
          Offset(150, 180),
          Offset(250, 180),
          Offset(160, 430),
          Offset(240, 430),
        ],
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: dimensions,
    );
    final rightReach = solver.solve(
      input: BodyRigInput(
        leftHand: Offset(150, 180),
        rightHand: Offset(320, 130),
        leftFoot: Offset(160, 430),
        rightFoot: Offset(240, 430),
        connectedSupportPoints: const [
          Offset(150, 180),
          Offset(160, 430),
          Offset(240, 430),
        ],
        anchorLeftHand: Offset(150, 180),
        anchorRightHand: Offset(250, 180),
        anchorLeftFoot: Offset(160, 430),
        anchorRightFoot: Offset(240, 430),
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: dimensions,
    );
    final rightFootReach = solver.solve(
      input: BodyRigInput(
        leftHand: Offset(150, 180),
        rightHand: Offset(250, 180),
        leftFoot: Offset(160, 430),
        rightFoot: Offset(320, 410),
        connectedSupportPoints: const [
          Offset(150, 180),
          Offset(250, 180),
          Offset(160, 430),
        ],
        anchorLeftHand: Offset(150, 180),
        anchorRightHand: Offset(250, 180),
        anchorLeftFoot: Offset(160, 430),
        anchorRightFoot: Offset(240, 430),
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightFoot,
      ),
      dimensions: dimensions,
    );

    final heightPx =
        dimensions.headRadius * 2 +
        dimensions.neckLength +
        dimensions.torsoLength +
        dimensions.legReach;
    final handChestShift =
        (rightReach.shoulderCenter - neutral.shoulderCenter).distance;
    final handPelvisShift =
        (rightReach.pelvisCenter - neutral.pelvisCenter).distance;
    expect(
      (rightReach.shoulderAngle - neutral.shoulderAngle).abs(),
      greaterThan((rightReach.pelvisAngle - neutral.pelvisAngle).abs()),
    );
    expect(handChestShift, lessThanOrEqualTo(heightPx * 0.04 + 2));
    expect(handPelvisShift, lessThanOrEqualTo(heightPx * 0.03 + 2));
    expect(rightReach.torsoAngle, isNot(equals(neutral.torsoAngle)));
    final footChestShift =
        (rightFootReach.shoulderCenter - neutral.shoulderCenter).distance;
    final footPelvisShift =
        (rightFootReach.pelvisCenter - neutral.pelvisCenter).distance;
    expect(footChestShift, lessThanOrEqualTo(heightPx * 0.04 + 2));
    expect(footPelvisShift, lessThanOrEqualTo(heightPx * 0.03 + 2));
    expect(rightReach.leftHand, const Offset(150, 180));
    expect(rightReach.leftFoot, const Offset(160, 430));
    expect(rightReach.rightFoot, const Offset(240, 430));
    expect(rightFootReach.leftHand, const Offset(150, 180));
    expect(rightFootReach.rightHand, const Offset(250, 180));
    expect(rightFootReach.leftFoot, const Offset(160, 430));
    expect(
      (rightReach.rightShoulder - rightReach.rightElbow).distance,
      closeTo(dimensions.upperArmLength, 0.001),
    );
    expect(
      (rightReach.rightElbow - rightReach.rightHand).distance,
      closeTo(dimensions.forearmLength, 0.001),
    );
    expect(
      (rightFootReach.rightHip - rightFootReach.rightKnee).distance,
      closeTo(dimensions.thighLength, 0.001),
    );
    expect(
      (rightFootReach.rightKnee - rightFootReach.rightFoot).distance,
      closeTo(dimensions.shinLength, 0.001),
    );
    expect(
      (rightReach.shoulderCenter - rightReach.pelvisCenter).distance,
      closeTo(dimensions.torsoLength, 0.001),
    );
    expect(neutral.centerOfMass.dy, greaterThan(neutral.shoulderCenter.dy));
    expect(neutral.isStable, isTrue);
    expect(neutral.balanceStatus, BalanceStatus.stable);
    expect(neutral.supportPolygon.length, 4);
    expect(neutral.balanceScore, inInclusiveRange(0, 100));
    expect(neutral.smearStability, inInclusiveRange(0, 100));
  });

  test(
    'weight shift keeps contact limbs fixed and moves COM toward support',
    () {
      final dimensions = BodyDimensions.fromProfile(
        const UserProfile(heightCm: 170, armSpanCm: 174, legLengthCm: 86),
      );
      final solver = const BodyRigSolver();
      final rect = const Rect.fromLTWH(0, 0, 400, 600);
      const leftHand = Offset(150, 180);
      const rightHand = Offset(250, 180);
      const leftFoot = Offset(160, 430);
      const rightFoot = Offset(240, 430);
      final neutral = solver.solve(
        input: BodyRigInput(
          leftHand: leftHand,
          rightHand: rightHand,
          leftFoot: leftFoot,
          rightFoot: rightFoot,
          connectedSupportPoints: const [
            leftHand,
            rightHand,
            leftFoot,
            rightFoot,
          ],
          imageRect: rect,
        ),
        dimensions: dimensions,
      );

      final rightFootShift = solver.solve(
        input: BodyRigInput(
          leftHand: leftHand,
          rightHand: rightHand,
          leftFoot: leftFoot,
          rightFoot: const Offset(315, 392),
          connectedSupportPoints: const [leftHand, rightHand, leftFoot],
          anchorLeftHand: leftHand,
          anchorRightHand: rightHand,
          anchorLeftFoot: leftFoot,
          anchorRightFoot: rightFoot,
          anchorShoulderCenter: neutral.shoulderCenter,
          anchorPelvisCenter: neutral.pelvisCenter,
          dragProgress: 0.12,
          motionPhase: MotionPhase.weightShift,
          imageRect: rect,
          activeLimb: BodyRigLimb.rightFoot,
        ),
        dimensions: dimensions,
      );
      final footSupportCenter = _weightedCenter(const [
        (leftHand, 1.0),
        (rightHand, 1.0),
        (leftFoot, 1.4),
      ]);

      expect(rightFootShift.leftHand, leftHand);
      expect(rightFootShift.rightHand, rightHand);
      expect(rightFootShift.leftFoot, leftFoot);
      expect(rightFootShift.rightFoot, rightFoot);
      expect(
        (rightFootShift.centerOfMass - footSupportCenter).distance,
        lessThan((neutral.centerOfMass - footSupportCenter).distance),
      );
      expect(
        (rightFootShift.shoulderCenter - neutral.shoulderCenter).distance,
        lessThanOrEqualTo(_bodyHeightPx(dimensions) * 0.02 + 1),
      );
      expect(
        (rightFootShift.pelvisCenter - neutral.pelvisCenter).distance,
        lessThanOrEqualTo(_bodyHeightPx(dimensions) * 0.03 + 1),
      );
      expect(
        (rightFootShift.shoulderCenter - rightFootShift.pelvisCenter).distance,
        closeTo(dimensions.torsoLength, 0.001),
      );

      final rightHandShift = solver.solve(
        input: BodyRigInput(
          leftHand: leftHand,
          rightHand: const Offset(318, 152),
          leftFoot: leftFoot,
          rightFoot: rightFoot,
          connectedSupportPoints: const [leftHand, leftFoot, rightFoot],
          anchorLeftHand: leftHand,
          anchorRightHand: rightHand,
          anchorLeftFoot: leftFoot,
          anchorRightFoot: rightFoot,
          anchorShoulderCenter: neutral.shoulderCenter,
          anchorPelvisCenter: neutral.pelvisCenter,
          dragProgress: 0.12,
          motionPhase: MotionPhase.weightShift,
          imageRect: rect,
          activeLimb: BodyRigLimb.rightHand,
        ),
        dimensions: dimensions,
      );
      final handSupportCenter = _weightedCenter(const [
        (leftHand, 1.0),
        (leftFoot, 1.4),
        (rightFoot, 1.4),
      ]);

      expect(rightHandShift.leftHand, leftHand);
      expect(rightHandShift.rightHand, rightHand);
      expect(rightHandShift.leftFoot, leftFoot);
      expect(rightHandShift.rightFoot, rightFoot);
      expect(
        (rightHandShift.centerOfMass - handSupportCenter).distance,
        lessThan((neutral.centerOfMass - handSupportCenter).distance),
      );
      expect(
        (rightHandShift.shoulderAngle - neutral.shoulderAngle).abs(),
        lessThanOrEqualTo(8 * 3.141592653589793 / 180 + 0.001),
      );
    },
  );

  test('body rotation opens chest or pelvis before moving the active limb', () {
    final dimensions = BodyDimensions.fromProfile(
      const UserProfile(heightCm: 170, armSpanCm: 174, legLengthCm: 86),
    );
    final solver = const BodyRigSolver();
    final rect = const Rect.fromLTWH(0, 0, 400, 600);
    const leftHand = Offset(150, 180);
    const rightHand = Offset(250, 180);
    const leftFoot = Offset(160, 430);
    const rightFoot = Offset(240, 430);
    final neutral = solver.solve(
      input: BodyRigInput(
        leftHand: leftHand,
        rightHand: rightHand,
        leftFoot: leftFoot,
        rightFoot: rightFoot,
        connectedSupportPoints: const [
          leftHand,
          rightHand,
          leftFoot,
          rightFoot,
        ],
        imageRect: rect,
      ),
      dimensions: dimensions,
    );

    final rightHandRotation = solver.solve(
      input: BodyRigInput(
        leftHand: leftHand,
        rightHand: const Offset(330, 135),
        leftFoot: leftFoot,
        rightFoot: rightFoot,
        connectedSupportPoints: const [leftHand, leftFoot, rightFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: rightHand,
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        dragProgress: 0.38,
        motionPhase: MotionPhase.bodyRotation,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: dimensions,
    );
    final rightHandWeightShift = solver.solve(
      input: BodyRigInput(
        leftHand: leftHand,
        rightHand: const Offset(330, 135),
        leftFoot: leftFoot,
        rightFoot: rightFoot,
        connectedSupportPoints: const [leftHand, leftFoot, rightFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: rightHand,
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        dragProgress: 0.25,
        motionPhase: MotionPhase.weightShift,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: dimensions,
    );

    expect(rightHandRotation.leftHand, leftHand);
    expect((rightHandRotation.rightHand - rightHand).distance, greaterThan(0));
    expect(
      (rightHandRotation.rightHand - const Offset(330, 135)).distance,
      greaterThan(18),
    );
    expect(rightHandRotation.leftFoot, leftFoot);
    expect(rightHandRotation.rightFoot, rightFoot);
    expect(
      rightHandRotation.rightShoulder.dy,
      lessThan(rightHandWeightShift.rightShoulder.dy),
    );
    expect(
      (rightHandRotation.shoulderAngle - rightHandWeightShift.shoulderAngle)
          .abs(),
      greaterThan(
        (rightHandRotation.pelvisAngle - rightHandWeightShift.pelvisAngle)
            .abs(),
      ),
    );
    expect(
      (rightHandRotation.shoulderAngle - rightHandRotation.pelvisAngle).abs(),
      lessThanOrEqualTo(22 * math.pi / 180 + 0.001),
    );
    expect(
      (rightHandRotation.shoulderCenter - rightHandRotation.pelvisCenter)
          .distance,
      closeTo(dimensions.torsoLength, 0.001),
    );

    final rightFootRotation = solver.solve(
      input: BodyRigInput(
        leftHand: leftHand,
        rightHand: rightHand,
        leftFoot: leftFoot,
        rightFoot: const Offset(322, 330),
        connectedSupportPoints: const [leftHand, rightHand, leftFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: rightHand,
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        dragProgress: 0.38,
        motionPhase: MotionPhase.bodyRotation,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightFoot,
      ),
      dimensions: dimensions,
    );
    final rightFootWeightShift = solver.solve(
      input: BodyRigInput(
        leftHand: leftHand,
        rightHand: rightHand,
        leftFoot: leftFoot,
        rightFoot: const Offset(322, 330),
        connectedSupportPoints: const [leftHand, rightHand, leftFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: rightHand,
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        anchorShoulderCenter: neutral.shoulderCenter,
        anchorPelvisCenter: neutral.pelvisCenter,
        dragProgress: 0.25,
        motionPhase: MotionPhase.weightShift,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightFoot,
      ),
      dimensions: dimensions,
    );

    expect(rightFootRotation.leftHand, leftHand);
    expect(rightFootRotation.rightHand, rightHand);
    expect(rightFootRotation.leftFoot, leftFoot);
    expect((rightFootRotation.rightFoot - rightFoot).distance, greaterThan(0));
    expect(
      (rightFootRotation.rightFoot - const Offset(322, 330)).distance,
      greaterThan(18),
    );
    expect(
      rightFootRotation.rightHip.dy,
      lessThan(rightFootWeightShift.rightHip.dy),
    );
    expect(
      (rightFootRotation.pelvisAngle - rightFootWeightShift.pelvisAngle).abs(),
      greaterThan(
        (rightFootRotation.shoulderAngle - rightFootWeightShift.shoulderAngle)
            .abs(),
      ),
    );
    expect(
      (rightFootRotation.shoulderAngle - rightFootRotation.pelvisAngle).abs(),
      lessThanOrEqualTo(22 * math.pi / 180 + 0.001),
    );
  });

  test('body rig orientation changes elbow and knee pole direction', () {
    final dimensions = BodyDimensions.fromProfile(
      const UserProfile(heightCm: 180, armSpanCm: 190, legLengthCm: 96),
      fallbackImageExtent: 620,
    );
    final solver = const BodyRigSolver();
    final baseInput = BodyRigInput(
      leftHand: const Offset(135, 185),
      rightHand: const Offset(245, 175),
      leftFoot: const Offset(150, 410),
      rightFoot: const Offset(240, 420),
      connectedSupportPoints: const [
        Offset(135, 185),
        Offset(245, 175),
        Offset(150, 410),
        Offset(240, 420),
      ],
      imageRect: const Rect.fromLTWH(0, 0, 360, 560),
      activeLimb: BodyRigLimb.leftHand,
    );

    final inside = solver.solve(
      input: BodyRigInput(
        leftHand: baseInput.leftHand,
        rightHand: baseInput.rightHand,
        leftFoot: baseInput.leftFoot,
        rightFoot: baseInput.rightFoot,
        connectedSupportPoints: baseInput.connectedSupportPoints,
        imageRect: baseInput.imageRect,
        activeLimb: baseInput.activeLimb,
        leftHandOrientation: LimbOrientation.inside,
        leftFootOrientation: LimbOrientation.inside,
      ),
      dimensions: dimensions,
    );
    final outside = solver.solve(
      input: BodyRigInput(
        leftHand: baseInput.leftHand,
        rightHand: baseInput.rightHand,
        leftFoot: baseInput.leftFoot,
        rightFoot: baseInput.rightFoot,
        connectedSupportPoints: baseInput.connectedSupportPoints,
        imageRect: baseInput.imageRect,
        activeLimb: baseInput.activeLimb,
        leftHandOrientation: LimbOrientation.outside,
        leftFootOrientation: LimbOrientation.outside,
      ),
      dimensions: dimensions,
    );

    expect(inside.leftElbow.dx, isNot(equals(outside.leftElbow.dx)));
    expect(inside.leftKnee.dx, isNot(equals(outside.leftKnee.dx)));
  });

  test('body rig gives limited stability for two-point support', () {
    final dimensions = BodyDimensions.fromProfile(const UserProfile());
    final rig = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: Offset(120, 160),
        rightHand: Offset(140, 160),
        leftFoot: Offset(120, 420),
        rightFoot: Offset(140, 420),
        connectedSupportPoints: [Offset(120, 160), Offset(120, 420)],
        imageRect: Rect.fromLTWH(0, 0, 300, 500),
      ),
      dimensions: dimensions,
    );

    expect(rig.balanceScore, inInclusiveRange(0, 62));
    expect(rig.balanceStatus, isNot(BalanceStatus.stable));
  });

  test('body rig reports near limit when mass is close to support bounds', () {
    final dimensions = BodyDimensions.fromProfile(const UserProfile());
    final rig = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: Offset(90, 170),
        rightHand: Offset(125, 170),
        leftFoot: Offset(90, 410),
        rightFoot: Offset(125, 410),
        connectedSupportPoints: [
          Offset(90, 170),
          Offset(125, 170),
          Offset(90, 410),
        ],
        imageRect: Rect.fromLTWH(0, 0, 300, 500),
      ),
      dimensions: dimensions,
    );

    expect(rig.balanceStatus, isNot(BalanceStatus.unstable));
    expect(rig.supportBounds, isNotNull);
  });

  test('body rig computes support polygon and wall smear stability', () {
    final dimensions = BodyDimensions.fromProfile(const UserProfile());
    final flat = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: Offset(120, 180),
        rightHand: Offset(240, 180),
        leftFoot: Offset(135, 410),
        rightFoot: Offset(250, 405),
        connectedSupportPoints: [
          Offset(120, 180),
          Offset(240, 180),
          Offset(135, 410),
          Offset(250, 405),
        ],
        imageRect: Rect.fromLTWH(0, 0, 360, 560),
      ),
      dimensions: dimensions,
    );
    final steep = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: Offset(120, 180),
        rightHand: Offset(240, 180),
        leftFoot: Offset(135, 410),
        rightFoot: Offset(250, 405),
        connectedSupportPoints: [
          Offset(120, 180),
          Offset(240, 180),
          Offset(135, 410),
          Offset(250, 405),
        ],
        imageRect: Rect.fromLTWH(0, 0, 360, 560),
        wallAngleDegree: 35,
      ),
      dimensions: dimensions,
    );

    expect(flat.supportPolygon.length, 4);
    expect(flat.balanceScore, inInclusiveRange(0, 100));
    expect(steep.smearStability, lessThan(flat.smearStability));
  });

  test('COM planner keeps desired COM near remaining support', () {
    final dimensions = _testDimensions();
    final rig = _testRig();
    const supportLimbs = [Offset(150, 180), Offset(160, 430), Offset(240, 430)];
    final plan = const ComPlanner().plan(
      ComPlannerInput(
        currentPose: rig,
        supportLimbs: supportLimbs,
        movingLimb: BodyRigLimb.rightHand,
        targetHold: Offset(330, 135),
        bodyProfile: dimensions,
        wallAngle: 0,
      ),
    );
    final supportSpread = supportLimbs
        .map((point) => (point - plan.supportCenter).distance)
        .fold<double>(36, math.max);

    expect(
      (plan.desiredCOM - plan.supportCenter).distance,
      lessThanOrEqualTo(supportSpread + 1),
    );
    expect(plan.desiredChest, isNot(equals(rig.shoulderCenter)));
    expect(plan.desiredPelvis, isNot(equals(rig.pelvisCenter)));
  });

  test('pose planner produces different preview poses by body profile', () {
    const rect = Rect.fromLTWH(0, 0, 400, 600);
    const leftHand = Offset(150, 180);
    const rightHand = Offset(310, 142);
    const leftFoot = Offset(160, 430);
    const rightFoot = Offset(240, 430);
    final shortRig = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: leftHand,
        rightHand: rightHand,
        leftFoot: leftFoot,
        rightFoot: rightFoot,
        connectedSupportPoints: [leftHand, leftFoot, rightFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: Offset(250, 180),
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        dragProgress: 0.55,
        motionPhase: MotionPhase.reach,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: BodyDimensions.fromProfile(
        const UserProfile(heightCm: 160, armSpanCm: 162, legLengthCm: 80),
      ),
    );
    final tallRig = const BodyRigSolver().solve(
      input: const BodyRigInput(
        leftHand: leftHand,
        rightHand: rightHand,
        leftFoot: leftFoot,
        rightFoot: rightFoot,
        connectedSupportPoints: [leftHand, leftFoot, rightFoot],
        anchorLeftHand: leftHand,
        anchorRightHand: Offset(250, 180),
        anchorLeftFoot: leftFoot,
        anchorRightFoot: rightFoot,
        dragProgress: 0.55,
        motionPhase: MotionPhase.reach,
        imageRect: rect,
        activeLimb: BodyRigLimb.rightHand,
      ),
      dimensions: BodyDimensions.fromProfile(
        const UserProfile(heightCm: 185, armSpanCm: 190, legLengthCm: 94),
      ),
    );

    expect(shortRig.shoulderCenter, isNot(equals(tallRig.shoulderCenter)));
    expect(shortRig.rightElbow, isNot(equals(tallRig.rightElbow)));
  });

  test('grip stability scores reach, extension, COM, and twist risk', () {
    final rig = _testRig();
    final dimensions = _testDimensions();
    const evaluator = GripStabilityEvaluator();
    const support = [Offset(150, 180), Offset(160, 430), Offset(240, 430)];
    const supportedCom = Offset(183.3333333333, 346.6666666667);
    const comfortableReach = ReachCheckResult(
      isAllowed: true,
      ratio: 0.72,
      status: ReachCheckStatus.comfortable,
      message: '가능',
    );

    final comfortablePose = rig.copyWith(
      rightHand: rig.rightShoulder + Offset(dimensions.armReach * 0.72, 0),
    );

    final stable = evaluator.evaluate(
      GripStabilityEvaluatorInput(
        pose: comfortablePose,
        movingLimb: BodyRigLimb.rightHand,
        targetHold: null,
        wallAngle: 0,
        bodyProfile: dimensions,
        centerOfMass: supportedCom,
        supportLimbs: support,
        reachCheckResult: comfortableReach,
      ),
    );
    final extended = evaluator.evaluate(
      GripStabilityEvaluatorInput(
        pose: comfortablePose.copyWith(
          rightHand: rig.rightShoulder + Offset(dimensions.armReach * 0.99, 0),
        ),
        movingLimb: BodyRigLimb.rightHand,
        targetHold: null,
        wallAngle: 0,
        bodyProfile: dimensions,
        centerOfMass: supportedCom,
        supportLimbs: support,
        reachCheckResult: comfortableReach,
      ),
    );
    final comOutside = evaluator.evaluate(
      GripStabilityEvaluatorInput(
        pose: comfortablePose,
        movingLimb: BodyRigLimb.rightHand,
        targetHold: null,
        wallAngle: 0,
        bodyProfile: dimensions,
        centerOfMass: const Offset(360, 120),
        supportLimbs: support,
        reachCheckResult: comfortableReach,
      ),
    );
    final twisted = evaluator.evaluate(
      GripStabilityEvaluatorInput(
        pose: comfortablePose.copyWith(
          shoulderAngle: 18 * math.pi / 180,
          pelvisAngle: -14 * math.pi / 180,
        ),
        movingLimb: BodyRigLimb.rightHand,
        targetHold: null,
        wallAngle: 0,
        bodyProfile: dimensions,
        centerOfMass: supportedCom,
        supportLimbs: support,
        reachCheckResult: comfortableReach,
      ),
    );

    expect(stable.score, greaterThanOrEqualTo(0.65));
    expect(extended.score, lessThan(stable.score));
    expect(comOutside.score, lessThan(stable.score));
    expect(twisted.score, lessThan(stable.score));
  });

  test('reach checker grades hand distance thresholds', () {
    final rig = _testRig();
    final dimensions = _testDimensions();
    final comfortable = const ReachChecker().check(
      limb: SimulationLimb.rightHand,
      target: rig.rightShoulder + Offset(dimensions.armReach * 0.80, 0),
      rig: rig,
      dimensions: dimensions,
    );
    final difficult = const ReachChecker().check(
      limb: SimulationLimb.rightHand,
      target: rig.rightShoulder + Offset(dimensions.armReach * 1.08, 0),
      rig: rig,
      dimensions: dimensions,
    );
    final blocked = const ReachChecker().check(
      limb: SimulationLimb.rightHand,
      target: rig.rightShoulder + Offset(dimensions.armReach * 1.18, 0),
      rig: rig,
      dimensions: dimensions,
    );

    expect(comfortable.status, ReachCheckStatus.comfortable);
    expect(difficult.status, ReachCheckStatus.difficult);
    expect(blocked.status, ReachCheckStatus.blocked);
    expect(blocked.isAllowed, isFalse);
  });

  test('reach checker grades foot distance thresholds', () {
    final rig = _testRig();
    final dimensions = _testDimensions();
    final comfortable = const ReachChecker().check(
      limb: SimulationLimb.leftFoot,
      target: rig.leftHip + Offset(0, dimensions.legReach * 0.80),
      rig: rig,
      dimensions: dimensions,
    );
    final difficult = const ReachChecker().check(
      limb: SimulationLimb.leftFoot,
      target: rig.leftHip + Offset(0, dimensions.legReach * 1.05),
      rig: rig,
      dimensions: dimensions,
    );
    final blocked = const ReachChecker().check(
      limb: SimulationLimb.leftFoot,
      target: rig.leftHip + Offset(0, dimensions.legReach * 1.12),
      rig: rig,
      dimensions: dimensions,
    );

    expect(comfortable.status, ReachCheckStatus.comfortable);
    expect(difficult.status, ReachCheckStatus.difficult);
    expect(blocked.status, ReachCheckStatus.blocked);
  });
}

BodyDimensions _testDimensions() {
  final profile = const UserProfile(
    heightCm: 170,
    armSpanCm: 174,
    legLengthCm: 86,
  );
  return BodyDimensions.fromProfile(profile, fallbackImageExtent: 500);
}

BodyRig _testRig() {
  final dimensions = _testDimensions();
  const imageRect = Rect.fromLTWH(0, 0, 400, 600);
  const leftHand = Offset(150, 180);
  const rightHand = Offset(250, 180);
  const leftFoot = Offset(160, 430);
  const rightFoot = Offset(240, 430);
  return const BodyRigSolver().solve(
    input: const BodyRigInput(
      leftHand: leftHand,
      rightHand: rightHand,
      leftFoot: leftFoot,
      rightFoot: rightFoot,
      connectedSupportPoints: [leftHand, rightHand, leftFoot, rightFoot],
      imageRect: imageRect,
      activeLimb: BodyRigLimb.rightHand,
    ),
    dimensions: dimensions,
  );
}

Offset _weightedCenter(List<(Offset, double)> points) {
  var totalWeight = 0.0;
  var x = 0.0;
  var y = 0.0;
  for (final (point, weight) in points) {
    totalWeight += weight;
    x += point.dx * weight;
    y += point.dy * weight;
  }
  return Offset(x / totalWeight, y / totalWeight);
}

double _bodyHeightPx(BodyDimensions dimensions) {
  return dimensions.headRadius * 2 +
      dimensions.neckLength +
      dimensions.torsoLength +
      dimensions.legReach;
}
