class GripStabilitySettings {
  const GripStabilitySettings({
    this.stableThreshold = 0.65,
    this.marginalThreshold = 0.40,
    this.reachWeight = 0.24,
    this.extensionWeight = 0.24,
    this.comWeight = 0.24,
    this.twistWeight = 0.14,
    this.wallWeight = 0.08,
    this.gripTypeWeight = 0.06,
  });

  final double stableThreshold;
  final double marginalThreshold;
  final double reachWeight;
  final double extensionWeight;
  final double comWeight;
  final double twistWeight;
  final double wallWeight;
  final double gripTypeWeight;
}

const defaultGripStabilitySettings = GripStabilitySettings();
