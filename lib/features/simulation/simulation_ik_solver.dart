import 'dart:math' as math;
import 'dart:ui';

class TwoBoneIkResult {
  const TwoBoneIkResult({
    required this.jointPosition,
    required this.clampedTarget,
    required this.reachable,
  });

  final Offset jointPosition;
  final Offset clampedTarget;
  final bool reachable;
}

TwoBoneIkResult solveTwoBoneIk({
  required Offset root,
  required Offset target,
  required double length1,
  required double length2,
  required Offset bendDirection,
}) {
  final rawVector = target - root;
  final rawDistance = rawVector.distance;
  final maxReach = math.max(1, length1 + length2);
  final minReach = math.max(4, (length1 - length2).abs() + 6);
  final reachable = rawDistance <= maxReach && rawDistance >= minReach;

  final direction = _safeNormalize(rawVector, fallback: const Offset(0, 1));
  final clampedDistance = rawDistance.clamp(minReach, maxReach).toDouble();
  final clampedTarget = root + direction * clampedDistance;
  final distance = (clampedTarget - root).distance;

  final cosAngle =
      ((length1 * length1) + (distance * distance) - (length2 * length2)) /
      (2 * length1 * distance);
  final along = length1 * cosAngle.clamp(-1.0, 1.0).toDouble();
  final heightSquared = math.max(0, (length1 * length1) - (along * along));
  final reachRatio = (distance / maxReach).clamp(0.0, 1.0).toDouble();
  final bendScale = _bendScaleForReach(reachRatio);
  final height = math.sqrt(heightSquared) * bendScale;

  final perpendicular = Offset(-direction.dy, direction.dx);
  final bend = _safeNormalize(bendDirection, fallback: perpendicular);
  final bendNormal = _safeNormalize(
    bend - direction * _dot(bend, direction),
    fallback: perpendicular,
  );
  final jointPosition = root + direction * along + bendNormal * height;

  return TwoBoneIkResult(
    jointPosition: jointPosition,
    clampedTarget: clampedTarget,
    reachable: reachable,
  );
}

Offset _safeNormalize(Offset value, {required Offset fallback}) {
  final distance = value.distance;
  if (distance <= 0.0001) return fallback;
  return value / distance;
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

double _bendScaleForReach(double reachRatio) {
  if (reachRatio >= 0.85) return 0.22;
  if (reachRatio >= 0.60) {
    final t = (reachRatio - 0.60) / 0.25;
    return _lerpDouble(0.78, 0.22, t);
  }
  return 0.82;
}

double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
