class WallModel {
  const WallModel({
    required this.id,
    required this.gymId,
    required this.name,
    required this.sectorName,
    this.imagePath = '',
    required this.memo,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String gymId;
  final String name;
  final String sectorName;
  final String imagePath;
  final String memo;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayName {
    if (sectorName.trim().isEmpty) return name;
    if (name.trim().isEmpty) return sectorName;
    return '$name · $sectorName';
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'gym_id': gymId,
      'name': name,
      'sector_name': sectorName,
      'image_path': imagePath,
      'memo': memo,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory WallModel.fromMap(Map<String, Object?> map) {
    final createdAt = DateTime.parse(map['created_at'] as String);
    final updatedAtValue = map['updated_at'] as String?;

    return WallModel(
      id: map['id'] as String,
      gymId: map['gym_id'] as String,
      name: map['name'] as String,
      sectorName: (map['sector_name'] as String?) ?? '',
      imagePath: (map['image_path'] as String?) ?? '',
      memo: (map['memo'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt: updatedAtValue == null
          ? createdAt
          : DateTime.parse(updatedAtValue),
    );
  }

  WallModel copyWith({
    String? id,
    String? gymId,
    String? name,
    String? sectorName,
    String? imagePath,
    String? memo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WallModel(
      id: id ?? this.id,
      gymId: gymId ?? this.gymId,
      name: name ?? this.name,
      sectorName: sectorName ?? this.sectorName,
      imagePath: imagePath ?? this.imagePath,
      memo: memo ?? this.memo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
