import 'hold.dart';

enum OfficialRouteStatus { draft, active, expired, archived }

class OfficialRouteModel {
  const OfficialRouteModel({
    required this.id,
    required this.gymId,
    required this.wallId,
    required this.grade,
    required this.gradeColor,
    required this.holds,
    required this.activeFrom,
    required this.activeTo,
    required this.status,
    required this.source,
  });

  final String id;
  final String gymId;
  final String wallId;
  final String grade;
  final HoldColor gradeColor;
  final List<HoldPoint> holds;
  final DateTime activeFrom;
  final DateTime? activeTo;
  final OfficialRouteStatus status;
  final String source;
}
