enum MotionPhase {
  idle,
  weightShift,
  bodyRotation,
  reach,
  grip,
  balanceRecovery,
}

MotionPhase motionPhaseForProgress(double progress) {
  final clamped = progress.clamp(0.0, 1.0).toDouble();
  if (clamped <= 0) return MotionPhase.idle;
  if (clamped < 0.25) return MotionPhase.weightShift;
  if (clamped < 0.50) return MotionPhase.bodyRotation;
  if (clamped < 0.72) return MotionPhase.reach;
  if (clamped < 0.90) return MotionPhase.grip;
  return MotionPhase.balanceRecovery;
}

class MotionPhaseWeights {
  const MotionPhaseWeights({
    required this.weightShift,
    required this.bodyRotation,
    required this.reach,
    required this.contact,
  });

  final double weightShift;
  final double bodyRotation;
  final double reach;
  final double contact;
}

MotionPhaseWeights motionPhaseWeightsForProgress(double progress) {
  final clamped = progress.clamp(0.0, 1.0).toDouble();
  return MotionPhaseWeights(
    weightShift: _phaseBell(clamped, start: 0.0, peak: 0.18, end: 0.30),
    bodyRotation: _phaseBell(clamped, start: 0.15, peak: 0.35, end: 0.55),
    reach: _phaseRamp(clamped, start: 0.25, end: 0.95),
    contact: _phaseRamp(clamped, start: 0.90, end: 1.0),
  );
}

double _phaseBell(
  double progress, {
  required double start,
  required double peak,
  required double end,
}) {
  if (progress <= start || progress >= end) return 0;
  if (progress <= peak) return _smoothStep((progress - start) / (peak - start));
  return 1 - _smoothStep((progress - peak) / (end - peak));
}

double _phaseRamp(
  double progress, {
  required double start,
  required double end,
}) {
  if (progress <= start) return 0;
  if (progress >= end) return 1;
  return _smoothStep((progress - start) / (end - start));
}

double _smoothStep(double value) {
  final t = value.clamp(0.0, 1.0).toDouble();
  return t * t * (3 - 2 * t);
}
