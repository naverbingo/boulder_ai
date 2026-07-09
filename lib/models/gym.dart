class GymModel {
  const GymModel({
    required this.id,
    required this.name,
    required this.address,
    required this.memo,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String address;
  final String memo;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'memo': memo,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory GymModel.fromMap(Map<String, Object?> map) {
    final createdAt = DateTime.parse(map['created_at'] as String);
    final updatedAtValue = map['updated_at'] as String?;

    return GymModel(
      id: map['id'] as String,
      name: map['name'] as String,
      address: (map['address'] as String?) ?? '',
      memo: (map['memo'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt: updatedAtValue == null
          ? createdAt
          : DateTime.parse(updatedAtValue),
    );
  }
}
