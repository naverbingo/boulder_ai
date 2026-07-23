import 'dart:ui';

enum BodyRigLimb { leftHand, rightHand, leftFoot, rightFoot }

enum BalanceStatus { stable, nearLimit, unstable }

class BodyRig {
  const BodyRig({
    required this.headCenter,
    required this.neckCenter,
    required this.shoulderCenter,
    required this.pelvisCenter,
    required this.leftShoulder,
    required this.rightShoulder,
    required this.leftElbow,
    required this.rightElbow,
    required this.leftHand,
    required this.rightHand,
    required this.leftHip,
    required this.rightHip,
    required this.leftKnee,
    required this.rightKnee,
    required this.leftFoot,
    required this.rightFoot,
    required this.torsoAngle,
    required this.shoulderAngle,
    required this.pelvisAngle,
    required this.centerOfMass,
    required this.supportPolygon,
    required this.supportBounds,
    required this.balanceScore,
    required this.smearStability,
    required this.balanceStatus,
    required this.isStable,
    required this.leftArmReachable,
    required this.rightArmReachable,
    required this.leftLegReachable,
    required this.rightLegReachable,
  });

  final Offset headCenter;
  final Offset neckCenter;
  final Offset shoulderCenter;
  final Offset pelvisCenter;
  final Offset leftShoulder;
  final Offset rightShoulder;
  final Offset leftElbow;
  final Offset rightElbow;
  final Offset leftHand;
  final Offset rightHand;
  final Offset leftHip;
  final Offset rightHip;
  final Offset leftKnee;
  final Offset rightKnee;
  final Offset leftFoot;
  final Offset rightFoot;
  final double torsoAngle;
  final double shoulderAngle;
  final double pelvisAngle;
  final Offset centerOfMass;
  final List<Offset> supportPolygon;
  final Rect? supportBounds;
  final double balanceScore;
  final double smearStability;
  final BalanceStatus balanceStatus;
  final bool isStable;
  final bool leftArmReachable;
  final bool rightArmReachable;
  final bool leftLegReachable;
  final bool rightLegReachable;

  BodyRig copyWith({
    Offset? headCenter,
    Offset? neckCenter,
    Offset? shoulderCenter,
    Offset? pelvisCenter,
    Offset? leftShoulder,
    Offset? rightShoulder,
    Offset? leftElbow,
    Offset? rightElbow,
    Offset? leftHand,
    Offset? rightHand,
    Offset? leftHip,
    Offset? rightHip,
    Offset? leftKnee,
    Offset? rightKnee,
    Offset? leftFoot,
    Offset? rightFoot,
    double? torsoAngle,
    double? shoulderAngle,
    double? pelvisAngle,
    Offset? centerOfMass,
    List<Offset>? supportPolygon,
    Rect? supportBounds,
    double? balanceScore,
    double? smearStability,
    BalanceStatus? balanceStatus,
    bool? isStable,
    bool? leftArmReachable,
    bool? rightArmReachable,
    bool? leftLegReachable,
    bool? rightLegReachable,
  }) {
    return BodyRig(
      headCenter: headCenter ?? this.headCenter,
      neckCenter: neckCenter ?? this.neckCenter,
      shoulderCenter: shoulderCenter ?? this.shoulderCenter,
      pelvisCenter: pelvisCenter ?? this.pelvisCenter,
      leftShoulder: leftShoulder ?? this.leftShoulder,
      rightShoulder: rightShoulder ?? this.rightShoulder,
      leftElbow: leftElbow ?? this.leftElbow,
      rightElbow: rightElbow ?? this.rightElbow,
      leftHand: leftHand ?? this.leftHand,
      rightHand: rightHand ?? this.rightHand,
      leftHip: leftHip ?? this.leftHip,
      rightHip: rightHip ?? this.rightHip,
      leftKnee: leftKnee ?? this.leftKnee,
      rightKnee: rightKnee ?? this.rightKnee,
      leftFoot: leftFoot ?? this.leftFoot,
      rightFoot: rightFoot ?? this.rightFoot,
      torsoAngle: torsoAngle ?? this.torsoAngle,
      shoulderAngle: shoulderAngle ?? this.shoulderAngle,
      pelvisAngle: pelvisAngle ?? this.pelvisAngle,
      centerOfMass: centerOfMass ?? this.centerOfMass,
      supportPolygon: supportPolygon ?? this.supportPolygon,
      supportBounds: supportBounds ?? this.supportBounds,
      balanceScore: balanceScore ?? this.balanceScore,
      smearStability: smearStability ?? this.smearStability,
      balanceStatus: balanceStatus ?? this.balanceStatus,
      isStable: isStable ?? this.isStable,
      leftArmReachable: leftArmReachable ?? this.leftArmReachable,
      rightArmReachable: rightArmReachable ?? this.rightArmReachable,
      leftLegReachable: leftLegReachable ?? this.leftLegReachable,
      rightLegReachable: rightLegReachable ?? this.rightLegReachable,
    );
  }

  static BodyRig lerp(BodyRig a, BodyRig b, double t) {
    Offset point(Offset x, Offset y) => Offset.lerp(x, y, t)!;
    return BodyRig(
      headCenter: point(a.headCenter, b.headCenter),
      neckCenter: point(a.neckCenter, b.neckCenter),
      shoulderCenter: point(a.shoulderCenter, b.shoulderCenter),
      pelvisCenter: point(a.pelvisCenter, b.pelvisCenter),
      leftShoulder: point(a.leftShoulder, b.leftShoulder),
      rightShoulder: point(a.rightShoulder, b.rightShoulder),
      leftElbow: point(a.leftElbow, b.leftElbow),
      rightElbow: point(a.rightElbow, b.rightElbow),
      leftHand: point(a.leftHand, b.leftHand),
      rightHand: point(a.rightHand, b.rightHand),
      leftHip: point(a.leftHip, b.leftHip),
      rightHip: point(a.rightHip, b.rightHip),
      leftKnee: point(a.leftKnee, b.leftKnee),
      rightKnee: point(a.rightKnee, b.rightKnee),
      leftFoot: point(a.leftFoot, b.leftFoot),
      rightFoot: point(a.rightFoot, b.rightFoot),
      torsoAngle: lerpDouble(a.torsoAngle, b.torsoAngle, t)!,
      shoulderAngle: lerpDouble(a.shoulderAngle, b.shoulderAngle, t)!,
      pelvisAngle: lerpDouble(a.pelvisAngle, b.pelvisAngle, t)!,
      centerOfMass: point(a.centerOfMass, b.centerOfMass),
      supportPolygon: t < 0.5 ? a.supportPolygon : b.supportPolygon,
      supportBounds: t < 0.5 ? a.supportBounds : b.supportBounds,
      balanceScore: lerpDouble(a.balanceScore, b.balanceScore, t)!,
      smearStability: lerpDouble(a.smearStability, b.smearStability, t)!,
      balanceStatus: t < 0.5 ? a.balanceStatus : b.balanceStatus,
      isStable: t < 0.5 ? a.isStable : b.isStable,
      leftArmReachable: t < 0.5 ? a.leftArmReachable : b.leftArmReachable,
      rightArmReachable: t < 0.5 ? a.rightArmReachable : b.rightArmReachable,
      leftLegReachable: t < 0.5 ? a.leftLegReachable : b.leftLegReachable,
      rightLegReachable: t < 0.5 ? a.rightLegReachable : b.rightLegReachable,
    );
  }

  @override
  String toString() {
    return 'BodyRig(shoulder: $shoulderCenter, pelvis: $pelvisCenter, '
        'torsoAngle: ${torsoAngle.toStringAsFixed(2)}, '
        'balance: $balanceStatus)';
  }

  @override
  bool operator ==(Object other) {
    return other is BodyRig &&
        other.headCenter == headCenter &&
        other.neckCenter == neckCenter &&
        other.shoulderCenter == shoulderCenter &&
        other.pelvisCenter == pelvisCenter &&
        other.leftShoulder == leftShoulder &&
        other.rightShoulder == rightShoulder &&
        other.leftElbow == leftElbow &&
        other.rightElbow == rightElbow &&
        other.leftHand == leftHand &&
        other.rightHand == rightHand &&
        other.leftHip == leftHip &&
        other.rightHip == rightHip &&
        other.leftKnee == leftKnee &&
        other.rightKnee == rightKnee &&
        other.leftFoot == leftFoot &&
        other.rightFoot == rightFoot &&
        other.torsoAngle == torsoAngle &&
        other.shoulderAngle == shoulderAngle &&
        other.pelvisAngle == pelvisAngle &&
        other.centerOfMass == centerOfMass &&
        _sameOffsets(other.supportPolygon, supportPolygon) &&
        other.supportBounds == supportBounds &&
        other.balanceScore == balanceScore &&
        other.smearStability == smearStability &&
        other.balanceStatus == balanceStatus &&
        other.isStable == isStable &&
        other.leftArmReachable == leftArmReachable &&
        other.rightArmReachable == rightArmReachable &&
        other.leftLegReachable == leftLegReachable &&
        other.rightLegReachable == rightLegReachable;
  }

  @override
  int get hashCode => Object.hashAll([
    headCenter,
    neckCenter,
    shoulderCenter,
    pelvisCenter,
    leftShoulder,
    rightShoulder,
    leftElbow,
    rightElbow,
    leftHand,
    rightHand,
    leftHip,
    rightHip,
    leftKnee,
    rightKnee,
    leftFoot,
    rightFoot,
    torsoAngle,
    shoulderAngle,
    pelvisAngle,
    centerOfMass,
    Object.hashAll(supportPolygon),
    supportBounds,
    balanceScore,
    smearStability,
    balanceStatus,
    isStable,
    leftArmReachable,
    rightArmReachable,
    leftLegReachable,
    rightLegReachable,
  ]);
}

bool _sameOffsets(List<Offset> a, List<Offset> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
