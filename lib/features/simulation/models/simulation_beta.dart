import '../../../models/simulation_calibration.dart';
import '../../../models/user_profile.dart';
import '../simulation_state.dart';

class BetaBodyProfileSnapshot {
  const BetaBodyProfileSnapshot({
    this.heightCm,
    this.armSpanCm,
    this.legLengthCm,
    this.apeIndex,
  });

  final double? heightCm;
  final double? armSpanCm;
  final double? legLengthCm;
  final double? apeIndex;

  factory BetaBodyProfileSnapshot.fromProfile(UserProfile profile) {
    return BetaBodyProfileSnapshot(
      heightCm: profile.heightCm,
      armSpanCm: profile.armSpanCm,
      legLengthCm: profile.legLengthCm,
      apeIndex: profile.apeIndex,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'heightCm': heightCm,
      'armSpanCm': armSpanCm,
      'legLengthCm': legLengthCm,
      'apeIndex': apeIndex,
    };
  }

  factory BetaBodyProfileSnapshot.fromJson(Map<String, Object?> json) {
    double? read(String key) => (json[key] as num?)?.toDouble();
    return BetaBodyProfileSnapshot(
      heightCm: read('heightCm'),
      armSpanCm: read('armSpanCm'),
      legLengthCm: read('legLengthCm'),
      apeIndex: read('apeIndex'),
    );
  }
}

class SimulationCalibrationSnapshot {
  const SimulationCalibrationSnapshot({
    required this.boltHoleSpacingCm,
    required this.boltHolePixelDistance,
    required this.cmPerPixel,
    required this.calibratedAt,
  });

  final double boltHoleSpacingCm;
  final double boltHolePixelDistance;
  final double cmPerPixel;
  final DateTime calibratedAt;

  factory SimulationCalibrationSnapshot.fromCalibration(
    SimulationCalibrationModel calibration,
  ) {
    return SimulationCalibrationSnapshot(
      boltHoleSpacingCm: calibration.boltHoleSpacingCm,
      boltHolePixelDistance: calibration.boltHolePixelDistance,
      cmPerPixel: calibration.cmPerPixel,
      calibratedAt: calibration.updatedAt,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'boltHoleSpacingCm': boltHoleSpacingCm,
      'boltHolePixelDistance': boltHolePixelDistance,
      'cmPerPixel': cmPerPixel,
      'calibratedAt': calibratedAt.toIso8601String(),
    };
  }

  factory SimulationCalibrationSnapshot.fromJson(Map<String, Object?> json) {
    return SimulationCalibrationSnapshot(
      boltHoleSpacingCm: (json['boltHoleSpacingCm'] as num?)?.toDouble() ?? 20,
      boltHolePixelDistance:
          (json['boltHolePixelDistance'] as num?)?.toDouble() ?? 0,
      cmPerPixel: (json['cmPerPixel'] as num?)?.toDouble() ?? 0,
      calibratedAt:
          DateTime.tryParse(json['calibratedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class SimulationBetaModel {
  const SimulationBetaModel({
    required this.id,
    required this.routeId,
    required this.name,
    required this.description,
    required this.moves,
    required this.totalMoveCount,
    required this.isCompleted,
    required this.startStateSnapshot,
    required this.endStateSnapshot,
    required this.bodyProfileSnapshot,
    required this.calibrationSnapshot,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String routeId;
  final String name;
  final String description;
  final List<SimulationMove> moves;
  final int totalMoveCount;
  final bool isCompleted;
  final SimulationPoseSnapshot? startStateSnapshot;
  final SimulationPoseSnapshot? endStateSnapshot;
  final BetaBodyProfileSnapshot? bodyProfileSnapshot;
  final SimulationCalibrationSnapshot? calibrationSnapshot;
  final DateTime createdAt;
  final DateTime updatedAt;

  SimulationBetaModel copyWith({
    String? name,
    String? description,
    DateTime? updatedAt,
  }) {
    return SimulationBetaModel(
      id: id,
      routeId: routeId,
      name: name ?? this.name,
      description: description ?? this.description,
      moves: moves,
      totalMoveCount: totalMoveCount,
      isCompleted: isCompleted,
      startStateSnapshot: startStateSnapshot,
      endStateSnapshot: endStateSnapshot,
      bodyProfileSnapshot: bodyProfileSnapshot,
      calibrationSnapshot: calibrationSnapshot,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
