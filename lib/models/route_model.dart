import 'hold.dart';

class RouteModel {
  const RouteModel({
    required this.id,
    required this.name,
    required this.grade,
    required this.description,
    required this.imagePath,
    required this.holds,
    required this.createdAt,
    required this.updatedAt,
    this.routeColor = HoldColor.orange,
    this.gym = '',
    this.gymId,
    this.wallId,
    this.sectorName,
  });

  final String id;
  final String name;
  final String grade;
  final String description;
  final String imagePath;
  final List<HoldPoint> holds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final HoldColor routeColor;
  final String gym;
  final String? gymId;
  final String? wallId;
  final String? sectorName;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'gym': gym,
      'grade': grade,
      'description': description,
      'image_path': imagePath,
      'route_color': routeColor.name,
      'gym_id': gymId,
      'wall_id': wallId,
      'sector_name': sectorName,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory RouteModel.fromMap(Map<String, Object?> map, List<HoldPoint> holds) {
    final createdAt = DateTime.parse(map['created_at'] as String);
    final updatedAtValue = map['updated_at'] as String?;

    return RouteModel(
      id: map['id'] as String,
      name: map['name'] as String,
      gym: (map['gym'] as String?) ?? '',
      grade: map['grade'] as String,
      description: (map['description'] as String?) ?? '',
      imagePath: map['image_path'] as String,
      holds: holds,
      routeColor: _parseRouteColor(map['route_color'] as String?, holds),
      gymId: map['gym_id'] as String?,
      wallId: map['wall_id'] as String?,
      sectorName: map['sector_name'] as String?,
      createdAt: createdAt,
      updatedAt: updatedAtValue == null
          ? createdAt
          : DateTime.parse(updatedAtValue),
    );
  }

  static HoldColor _parseRouteColor(String? value, List<HoldPoint> holds) {
    if (value != null) {
      try {
        final color = HoldColor.values.byName(value);
        if (color != HoldColor.unknown) return color;
      } catch (_) {
        // Fall through to the derived default below.
      }
    }

    for (final hold in holds) {
      if (hold.color != HoldColor.unknown) return hold.color;
    }

    return HoldColor.orange;
  }
}

typedef ClimbingRoute = RouteModel;
typedef ChallengeRouteModel = RouteModel;
