import '../../../models/user_profile.dart';

class BodyDimensions {
  const BodyDimensions({
    required this.upperArmLength,
    required this.forearmLength,
    required this.thighLength,
    required this.shinLength,
    required this.shoulderWidth,
    required this.hipWidth,
    required this.torsoLength,
    required this.neckLength,
    required this.headRadius,
    required this.cmPerPixel,
  });

  final double upperArmLength;
  final double forearmLength;
  final double thighLength;
  final double shinLength;
  final double shoulderWidth;
  final double hipWidth;
  final double torsoLength;
  final double neckLength;
  final double headRadius;
  final double? cmPerPixel;

  double get armReach => upperArmLength + forearmLength;

  double get legReach => thighLength + shinLength;

  BodyDimensions scaledForRender(double scale) {
    return BodyDimensions(
      upperArmLength: upperArmLength * scale,
      forearmLength: forearmLength * scale,
      thighLength: thighLength * scale,
      shinLength: shinLength * scale,
      shoulderWidth: shoulderWidth * scale,
      hipWidth: hipWidth * scale,
      torsoLength: torsoLength * scale,
      neckLength: neckLength * scale,
      headRadius: headRadius * scale,
      cmPerPixel: cmPerPixel,
    );
  }

  factory BodyDimensions.fromProfile(
    UserProfile profile, {
    double? cmPerPixel,
    double? fallbackImageExtent,
  }) {
    final heightCm = profile.heightCm ?? 170;
    final armSpanCm = profile.armSpanCm ?? heightCm;
    final legLengthCm = profile.legLengthCm ?? heightCm * 0.48;
    final shoulderWidthCm = (heightCm * 0.22).clamp(34.0, 46.0);
    final hipWidthCm = shoulderWidthCm * 0.72;
    final oneArmCm = ((armSpanCm - shoulderWidthCm) / 2).clamp(45.0, 95.0);
    final torsoCm = (heightCm * 0.30).clamp(42.0, 62.0);

    double calibratedPixels(double cm) => cm / cmPerPixel!;

    if (cmPerPixel != null && cmPerPixel > 0) {
      return BodyDimensions(
        upperArmLength: calibratedPixels(oneArmCm * 0.48),
        forearmLength: calibratedPixels(oneArmCm * 0.52),
        thighLength: calibratedPixels(legLengthCm * 0.52),
        shinLength: calibratedPixels(legLengthCm * 0.48),
        shoulderWidth: calibratedPixels(shoulderWidthCm),
        hipWidth: calibratedPixels(hipWidthCm),
        torsoLength: calibratedPixels(torsoCm),
        neckLength: calibratedPixels(heightCm * 0.035),
        headRadius: calibratedPixels(heightCm * 0.055),
        cmPerPixel: cmPerPixel,
      );
    }

    final imageExtent = (fallbackImageExtent ?? 420).clamp(220.0, 900.0);
    final armRatio = (armSpanCm / 170).clamp(0.8, 1.2);
    final legRatio = (legLengthCm / (170 * 0.48)).clamp(0.8, 1.2);
    final heightRatio = (heightCm / 170).clamp(0.8, 1.2);
    final armReachPx = imageExtent * 0.18 * armRatio;
    final legReachPx = imageExtent * 0.16 * legRatio;
    final torsoPx = imageExtent * 0.14 * heightRatio;
    final shoulderPx = imageExtent * 0.085 * heightRatio;

    return BodyDimensions(
      upperArmLength: armReachPx * 0.48,
      forearmLength: armReachPx * 0.52,
      thighLength: legReachPx * 0.52,
      shinLength: legReachPx * 0.48,
      shoulderWidth: shoulderPx,
      hipWidth: shoulderPx * 0.72,
      torsoLength: torsoPx,
      neckLength: imageExtent * 0.013 * heightRatio,
      headRadius: imageExtent * 0.020 * heightRatio,
      cmPerPixel: cmPerPixel,
    );
  }
}
