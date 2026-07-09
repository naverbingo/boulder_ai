import 'hold.dart';

class GymGradeColorModel {
  const GymGradeColorModel({
    required this.id,
    required this.gymId,
    required this.grade,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String gymId;
  final String grade;
  final HoldColor color;
  final DateTime createdAt;
  final DateTime updatedAt;
}
