import 'hold.dart';

class ClimbingRoute {
  final String id;
  final String name;
  final String gym;
  final String grade;
  final String imagePath;
  final DateTime createdAt;
  final List<HoldPoint> holds;

  ClimbingRoute({
    required this.id,
    required this.name,
    required this.gym,
    required this.grade,
    required this.imagePath,
    required this.createdAt,
    required this.holds,
  });
}
