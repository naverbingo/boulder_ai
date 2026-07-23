import 'dart:ui';

import '../simulation_state.dart';
import 'body_dimensions.dart';
import 'body_rig.dart';

enum ReachCheckStatus { comfortable, extended, difficult, blocked }

class ReachCheckResult {
  const ReachCheckResult({
    required this.isAllowed,
    required this.ratio,
    required this.status,
    required this.message,
  });

  final bool isAllowed;
  final double ratio;
  final ReachCheckStatus status;
  final String message;
}

class ReachChecker {
  const ReachChecker();

  ReachCheckResult check({
    required SimulationLimb limb,
    required Offset target,
    required BodyRig rig,
    required BodyDimensions dimensions,
  }) {
    final isHand =
        limb == SimulationLimb.leftHand || limb == SimulationLimb.rightHand;
    final root = isHand ? _shoulderFor(limb, rig) : _pelvisFor(limb, rig);
    final lengthPx = isHand ? dimensions.armReach : dimensions.legReach;
    final ratio = (target - root).distance / lengthPx.clamp(1, double.infinity);

    if (isHand) {
      if (ratio <= 0.85) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.comfortable,
          message: '가능',
        );
      }
      if (ratio <= 1.0) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.extended,
          message: '많이 뻗음',
        );
      }
      if (ratio <= 1.15) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.difficult,
          message: '동적 무브 필요',
        );
      }
    } else {
      if (ratio <= 0.85) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.comfortable,
          message: '가능',
        );
      }
      if (ratio <= 1.0) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.extended,
          message: '많이 뻗음',
        );
      }
      if (ratio <= 1.10) {
        return ReachCheckResult(
          isAllowed: true,
          ratio: ratio,
          status: ReachCheckStatus.difficult,
          message: '높은 유연성 필요',
        );
      }
    }

    return ReachCheckResult(
      isAllowed: false,
      ratio: ratio,
      status: ReachCheckStatus.blocked,
      message: '이동 불가',
    );
  }

  Offset _shoulderFor(SimulationLimb limb, BodyRig rig) {
    return switch (limb) {
      SimulationLimb.leftHand => rig.leftShoulder,
      SimulationLimb.rightHand => rig.rightShoulder,
      SimulationLimb.leftFoot || SimulationLimb.rightFoot => rig.shoulderCenter,
    };
  }

  Offset _pelvisFor(SimulationLimb limb, BodyRig rig) {
    return switch (limb) {
      SimulationLimb.leftFoot => rig.leftHip,
      SimulationLimb.rightFoot => rig.rightHip,
      SimulationLimb.leftHand || SimulationLimb.rightHand => rig.pelvisCenter,
    };
  }
}
