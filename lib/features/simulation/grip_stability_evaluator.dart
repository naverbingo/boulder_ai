import 'dart:math' as math;
import 'dart:ui';

import '../../models/hold.dart';
import 'models/body_dimensions.dart';
import 'models/body_rig.dart';
import 'models/simulation_feasibility.dart';
import 'simulation_grip_settings.dart';

enum GripStabilityStatus { stable, marginal, unstable }

enum GripType { neutral, jug, crimp, sloper, pinch, pocket, foothold }

class GripStabilityResult {
  const GripStabilityResult({
    required this.isStable,
    required this.score,
    required this.status,
    required this.message,
  });

  final bool isStable;
  final double score;
  final GripStabilityStatus status;
  final String message;
}

class GripStabilityEvaluatorInput {
  const GripStabilityEvaluatorInput({
    required this.pose,
    required this.movingLimb,
    required this.targetHold,
    required this.wallAngle,
    required this.bodyProfile,
    required this.centerOfMass,
    required this.supportLimbs,
    required this.reachCheckResult,
    this.gripType = GripType.neutral,
  });

  final BodyRig pose;
  final BodyRigLimb movingLimb;
  final HoldPoint? targetHold;
  final double wallAngle;
  final BodyDimensions bodyProfile;
  final Offset centerOfMass;
  final List<Offset> supportLimbs;
  final ReachCheckResult reachCheckResult;
  final GripType gripType;
}

class GripStabilityEvaluator {
  const GripStabilityEvaluator({this.settings = defaultGripStabilitySettings});

  final GripStabilitySettings settings;

  GripStabilityResult evaluate(GripStabilityEvaluatorInput input) {
    final reach = _reachScore(input.reachCheckResult.status);
    final extension = _extensionScore(input);
    final com = _comScore(input.centerOfMass, input.supportLimbs);
    final twist = _twistScore(input.pose);
    final wall = _wallScore(input);
    final grip = _gripTypeScore(input);
    final weighted =
        reach * settings.reachWeight +
        extension * settings.extensionWeight +
        com * settings.comWeight +
        twist * settings.twistWeight +
        wall * settings.wallWeight +
        grip * settings.gripTypeWeight;
    final score = weighted.clamp(0.0, 1.0).toDouble();
    final status = score >= settings.stableThreshold
        ? GripStabilityStatus.stable
        : score >= settings.marginalThreshold
        ? GripStabilityStatus.marginal
        : GripStabilityStatus.unstable;

    return GripStabilityResult(
      isStable: status != GripStabilityStatus.unstable,
      score: score,
      status: status,
      message: switch (status) {
        GripStabilityStatus.stable => '접촉 안정',
        GripStabilityStatus.marginal => '접촉 주의',
        GripStabilityStatus.unstable => '접촉 불안정',
      },
    );
  }

  double _reachScore(ReachCheckStatus status) {
    return switch (status) {
      ReachCheckStatus.comfortable => 1.0,
      ReachCheckStatus.extended => 0.76,
      ReachCheckStatus.difficult => 0.42,
      ReachCheckStatus.blocked => 0.0,
    };
  }

  double _extensionScore(GripStabilityEvaluatorInput input) {
    final ratio = _extensionRatio(input);
    if (_isHand(input.movingLimb)) {
      if (ratio >= 0.55 && ratio <= 0.90) return 1.0;
      if (ratio > 0.90) return (1.0 - (ratio - 0.90) / 0.22).clamp(0.0, 1.0);
      return (0.82 + ratio * 0.18 / 0.55).clamp(0.0, 1.0);
    }
    if (ratio >= 0.45 && ratio <= 0.88) return 1.0;
    if (ratio > 0.88) return (1.0 - (ratio - 0.88) / 0.20).clamp(0.0, 1.0);
    return (0.75 + ratio * 0.25 / 0.45).clamp(0.0, 1.0);
  }

  double _comScore(Offset centerOfMass, List<Offset> supports) {
    if (supports.isEmpty) return 0.25;
    final supportCenter = _average(supports);
    final spread = supports
        .map((point) => (point - supportCenter).distance)
        .fold<double>(28, math.max);
    final distance = _distanceToSupportRegion(centerOfMass, supports);
    if (distance <= 0) return 1.0;
    return (1.0 - distance / math.max(1, spread * 0.72)).clamp(0.0, 1.0);
  }

  double _twistScore(BodyRig pose) {
    final twist = (pose.shoulderAngle - pose.pelvisAngle).abs();
    const maxTwist = 22 * math.pi / 180;
    return (1.0 - twist / maxTwist).clamp(0.0, 1.0);
  }

  double _wallScore(GripStabilityEvaluatorInput input) {
    final angle = input.wallAngle.abs().clamp(0, 45) / 45;
    if (_isHand(input.movingLimb)) {
      final extension = _extensionRatio(input);
      return (1.0 - angle * (0.22 + extension * 0.28)).clamp(0.0, 1.0);
    }
    return (0.86 + angle * 0.12).clamp(0.0, 1.0);
  }

  double _gripTypeScore(GripStabilityEvaluatorInput input) {
    final ratio = _extensionRatio(input);
    final isHand = _isHand(input.movingLimb);
    return switch (input.gripType) {
      GripType.neutral => 0.80,
      GripType.jug => isHand ? 0.94 : 0.78,
      GripType.crimp => (0.86 - math.max(0, ratio - 0.92) * 0.55).clamp(
        0.0,
        1.0,
      ),
      GripType.sloper => _sloperScore(input, ratio),
      GripType.pinch => (0.82 - math.max(0, ratio - 0.90) * 0.45).clamp(
        0.0,
        1.0,
      ),
      GripType.pocket => 0.70,
      GripType.foothold => isHand ? 0.0 : 0.92,
    };
  }

  double _sloperScore(GripStabilityEvaluatorInput input, double ratio) {
    final overhang = input.wallAngle.abs().clamp(0, 45) / 45;
    final hold = input.targetHold;
    final target = hold == null
        ? _movingPoint(input.pose, input.movingLimb)
        : Offset(hold.x, hold.y);
    final chestBelowBonus = input.pose.shoulderCenter.dy > target.dy
        ? 0.08
        : 0.0;
    return (0.72 -
            overhang * 0.30 -
            math.max(0, ratio - 0.88) * 0.70 +
            chestBelowBonus)
        .clamp(0.0, 1.0);
  }

  double _extensionRatio(GripStabilityEvaluatorInput input) {
    final root = switch (input.movingLimb) {
      BodyRigLimb.leftHand => input.pose.leftShoulder,
      BodyRigLimb.rightHand => input.pose.rightShoulder,
      BodyRigLimb.leftFoot => input.pose.leftHip,
      BodyRigLimb.rightFoot => input.pose.rightHip,
    };
    final point = _movingPoint(input.pose, input.movingLimb);
    final length = _isHand(input.movingLimb)
        ? input.bodyProfile.armReach
        : input.bodyProfile.legReach;
    return (point - root).distance / math.max(1, length);
  }
}

bool _isHand(BodyRigLimb limb) {
  return limb == BodyRigLimb.leftHand || limb == BodyRigLimb.rightHand;
}

Offset _movingPoint(BodyRig pose, BodyRigLimb limb) {
  return switch (limb) {
    BodyRigLimb.leftHand => pose.leftHand,
    BodyRigLimb.rightHand => pose.rightHand,
    BodyRigLimb.leftFoot => pose.leftFoot,
    BodyRigLimb.rightFoot => pose.rightFoot,
  };
}

double _distanceToSupportRegion(Offset point, List<Offset> supports) {
  final polygon = _supportPolygon(supports);
  if (polygon.length >= 3 && _containsPoint(polygon, point)) return 0;
  if (polygon.length == 2) {
    return math.max(
      0,
      _distanceToSegment(point, polygon.first, polygon.last) - 18,
    );
  }
  if (polygon.length == 1) {
    return math.max(0, (point - polygon.first).distance - 24);
  }
  return double.infinity;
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

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lengthSquared <= 0.0001) return (point - a).distance;
  final ap = point - a;
  final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared)
      .clamp(0.0, 1.0)
      .toDouble();
  return (point - (a + ab * t)).distance;
}

Offset _average(List<Offset> points) {
  if (points.isEmpty) return Offset.zero;
  final total = points.reduce((a, b) => a + b);
  return Offset(total.dx / points.length, total.dy / points.length);
}
