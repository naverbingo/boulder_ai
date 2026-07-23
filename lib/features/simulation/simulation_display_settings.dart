class SimulationDisplaySettings {
  const SimulationDisplaySettings({
    this.limbControlSize = 30,
    this.handFootMarkerSize = 10,
    this.jointMarkerSize = 3,
    this.limbStrokeWidth = 2.2,
    this.bodyRenderScale = 0.88,
    this.physicalReachScale = 1.0,
    this.holdMarkerSize = 22,
    this.holdNumberVisible = true,
    this.holdNumberSize = 9,
  });

  final double limbControlSize;
  final double handFootMarkerSize;
  final double jointMarkerSize;
  final double limbStrokeWidth;
  final double bodyRenderScale;
  final double physicalReachScale;
  final double holdMarkerSize;
  final bool holdNumberVisible;
  final double holdNumberSize;

  SimulationDisplaySettings copyWith({
    double? limbControlSize,
    double? handFootMarkerSize,
    double? jointMarkerSize,
    double? limbStrokeWidth,
    double? bodyRenderScale,
    double? physicalReachScale,
    double? holdMarkerSize,
    bool? holdNumberVisible,
    double? holdNumberSize,
  }) {
    return SimulationDisplaySettings(
      limbControlSize: limbControlSize ?? this.limbControlSize,
      handFootMarkerSize: handFootMarkerSize ?? this.handFootMarkerSize,
      jointMarkerSize: jointMarkerSize ?? this.jointMarkerSize,
      limbStrokeWidth: limbStrokeWidth ?? this.limbStrokeWidth,
      bodyRenderScale: bodyRenderScale ?? this.bodyRenderScale,
      physicalReachScale: physicalReachScale ?? this.physicalReachScale,
      holdMarkerSize: holdMarkerSize ?? this.holdMarkerSize,
      holdNumberVisible: holdNumberVisible ?? this.holdNumberVisible,
      holdNumberSize: holdNumberSize ?? this.holdNumberSize,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'limbControlSize': limbControlSize,
      'handFootMarkerSize': handFootMarkerSize,
      'jointMarkerSize': jointMarkerSize,
      'limbStrokeWidth': limbStrokeWidth,
      'bodyRenderScale': bodyRenderScale,
      'physicalReachScale': physicalReachScale,
      'holdMarkerSize': holdMarkerSize,
      'holdNumberVisible': holdNumberVisible,
      'holdNumberSize': holdNumberSize,
    };
  }

  factory SimulationDisplaySettings.fromJson(Map<String, Object?> json) {
    double readDouble(String key, double fallback) {
      final value = json[key];
      return value is num ? value.toDouble() : fallback;
    }

    bool readBool(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    return SimulationDisplaySettings(
      limbControlSize: readDouble('limbControlSize', 30),
      handFootMarkerSize: readDouble('handFootMarkerSize', 10),
      jointMarkerSize: readDouble('jointMarkerSize', 3),
      limbStrokeWidth: readDouble('limbStrokeWidth', 2.2),
      bodyRenderScale: readDouble('bodyRenderScale', 0.88),
      physicalReachScale: readDouble('physicalReachScale', 1.0),
      holdMarkerSize: readDouble('holdMarkerSize', 22),
      holdNumberVisible: readBool('holdNumberVisible', true),
      holdNumberSize: readDouble('holdNumberSize', 9),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SimulationDisplaySettings &&
        other.limbControlSize == limbControlSize &&
        other.handFootMarkerSize == handFootMarkerSize &&
        other.jointMarkerSize == jointMarkerSize &&
        other.limbStrokeWidth == limbStrokeWidth &&
        other.bodyRenderScale == bodyRenderScale &&
        other.physicalReachScale == physicalReachScale &&
        other.holdMarkerSize == holdMarkerSize &&
        other.holdNumberVisible == holdNumberVisible &&
        other.holdNumberSize == holdNumberSize;
  }

  @override
  int get hashCode => Object.hash(
    limbControlSize,
    handFootMarkerSize,
    jointMarkerSize,
    limbStrokeWidth,
    bodyRenderScale,
    physicalReachScale,
    holdMarkerSize,
    holdNumberVisible,
    holdNumberSize,
  );
}

const defaultSimulationDisplaySettings = SimulationDisplaySettings();
