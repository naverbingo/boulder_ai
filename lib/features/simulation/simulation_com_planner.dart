import 'dart:math' as math;
import 'dart:ui';

import 'models/body_dimensions.dart';
import 'models/body_rig.dart';

class ComPlannerInput {
  const ComPlannerInput({
    required this.currentPose,
    required this.supportLimbs,
    required this.movingLimb,
    required this.targetHold,
    required this.bodyProfile,
    required this.wallAngle,
  });

  final BodyRig currentPose;
  final List<Offset> supportLimbs;
  final BodyRigLimb? movingLimb;
  final Offset targetHold;
  final BodyDimensions bodyProfile;
  final double wallAngle;
}

class DesiredComPlan {
  const DesiredComPlan({
    required this.desiredCOM,
    required this.desiredChest,
    required this.desiredPelvis,
    required this.supportCenter,
    required this.supportPolygon,
  });

  final Offset desiredCOM;
  final Offset desiredChest;
  final Offset desiredPelvis;
  final Offset supportCenter;
  final List<Offset> supportPolygon;
}

class ComPlanner {
  const ComPlanner();

  DesiredComPlan plan(ComPlannerInput input) {
    final supportPolygon = _supportPolygon(input.supportLimbs);
    final supportCenter = supportPolygon.isEmpty
        ? input.currentPose.centerOfMass
        : _average(supportPolygon);
    final targetDirection = _safeNormalize(
      input.targetHold - input.currentPose.centerOfMass,
      Offset.zero,
    );
    final supportPull = supportCenter - input.currentPose.centerOfMass;
    final spread = _supportSpread(supportPolygon, supportCenter);
    final isHandMove = _isHand(input.movingLimb);
    final wallBias = Offset(input.wallAngle.clamp(-45, 45) / 45 * 8, 0);

    final rawDesiredCOM = isHandMove
        ? supportCenter +
              _clampVector(targetDirection * (spread * 0.22), spread * 0.22) -
              wallBias
        : input.currentPose.centerOfMass +
              _clampVector(supportPull * 0.70, spread * 0.34) -
              wallBias;
    final desiredCOM = _clampToSupportArea(
      rawDesiredCOM,
      supportPolygon,
      supportCenter,
      spread * 0.34,
    );
    final comDelta = desiredCOM - input.currentPose.centerOfMass;
    final desiredPelvis = input.currentPose.pelvisCenter + comDelta * 0.72;
    final desiredChest =
        input.currentPose.shoulderCenter +
        comDelta * (isHandMove ? 0.54 : 0.36) +
        targetDirection * (isHandMove ? spread * 0.05 : -spread * 0.03);

    return DesiredComPlan(
      desiredCOM: desiredCOM,
      desiredChest: desiredChest,
      desiredPelvis: desiredPelvis,
      supportCenter: supportCenter,
      supportPolygon: supportPolygon,
    );
  }
}

Offset _clampToSupportArea(
  Offset point,
  List<Offset> polygon,
  Offset supportCenter,
  double tolerance,
) {
  if (polygon.length >= 3 && _containsPoint(polygon, point)) return point;
  if (polygon.length == 2) {
    final projected = _projectToSegment(point, polygon.first, polygon.last);
    return projected +
        _clampVector(point - projected, math.max(12, tolerance * 0.35));
  }
  if (polygon.length == 1) {
    return polygon.first +
        _clampVector(point - polygon.first, math.max(12, tolerance));
  }
  return supportCenter +
      _clampVector(point - supportCenter, math.max(12, tolerance));
}

double _supportSpread(List<Offset> polygon, Offset center) {
  if (polygon.isEmpty) return 36;
  return polygon
      .map((point) => (point - center).distance)
      .fold<double>(36, math.max);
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

Offset _projectToSegment(Offset point, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lengthSquared <= 0.0001) return a;
  final ap = point - a;
  final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lengthSquared)
      .clamp(0.0, 1.0)
      .toDouble();
  return a + ab * t;
}

Offset _clampVector(Offset value, double maxDistance) {
  if (value.distance <= maxDistance) return value;
  return _safeNormalize(value, Offset.zero) * maxDistance;
}

Offset _average(List<Offset> points) {
  if (points.isEmpty) return Offset.zero;
  final total = points.reduce((a, b) => a + b);
  return Offset(total.dx / points.length, total.dy / points.length);
}

Offset _safeNormalize(Offset value, Offset fallback) {
  final distance = value.distance;
  if (distance <= 0.0001) return fallback;
  return value / distance;
}

bool _isHand(BodyRigLimb? limb) {
  return limb == BodyRigLimb.leftHand || limb == BodyRigLimb.rightHand;
}
