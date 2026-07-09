class SimulationCalibrationModel {
  const SimulationCalibrationModel({
    this.boltHoleSpacingCm = 20.0,
    required this.boltHolePixelDistance,
    required this.cmPerPixel,
    required this.updatedAt,
  });

  final double boltHoleSpacingCm;
  final double boltHolePixelDistance;
  final double cmPerPixel;
  final DateTime updatedAt;

  factory SimulationCalibrationModel.fromPoints({
    required double boltHoleSpacingCm,
    required double pixelDistance,
  }) {
    return SimulationCalibrationModel(
      boltHoleSpacingCm: boltHoleSpacingCm,
      boltHolePixelDistance: pixelDistance,
      cmPerPixel: boltHoleSpacingCm / pixelDistance,
      updatedAt: DateTime.now(),
    );
  }
}
