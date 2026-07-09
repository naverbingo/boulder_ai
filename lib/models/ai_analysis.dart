import 'hold.dart';
import 'route_model.dart';

class AiAnalysisRequest {
  const AiAnalysisRequest({
    required this.routeId,
    required this.routeName,
    required this.grade,
    required this.description,
    required this.holdCount,
    required this.startCount,
    required this.topCount,
    required this.handHoldCount,
    required this.footHoldCount,
    required this.matchHoldCount,
    required this.holds,
  });

  factory AiAnalysisRequest.fromRoute(RouteModel route) {
    final holds = route.holds.map(AiAnalysisHold.fromHold).toList();

    return AiAnalysisRequest(
      routeId: route.id,
      routeName: _fallback(route.name, '이름 없는 루트'),
      grade: _fallback(route.grade, '미정'),
      description: route.description.trim(),
      holdCount: holds.length,
      startCount: route.holds
          .where((hold) => hold.type == HoldType.start)
          .length,
      topCount: route.holds.where((hold) => hold.type == HoldType.top).length,
      handHoldCount: route.holds.where((hold) => hold.hand).length,
      footHoldCount: route.holds.where((hold) => hold.foot).length,
      matchHoldCount: route.holds.where((hold) => hold.match).length,
      holds: holds,
    );
  }

  final String routeId;
  final String routeName;
  final String grade;
  final String description;
  final int holdCount;
  final int startCount;
  final int topCount;
  final int handHoldCount;
  final int footHoldCount;
  final int matchHoldCount;
  final List<AiAnalysisHold> holds;

  double get averageHoldSize {
    if (holds.isEmpty) return 0;
    final total = holds.fold<double>(0, (sum, hold) => sum + hold.size);
    return total / holds.length;
  }

  static String _fallback(String value, String fallback) {
    return value.trim().isEmpty ? fallback : value.trim();
  }
}

class AiAnalysisHold {
  const AiAnalysisHold({
    required this.id,
    required this.x,
    required this.y,
    required this.size,
    required this.type,
    required this.color,
    required this.hand,
    required this.foot,
    required this.match,
  });

  factory AiAnalysisHold.fromHold(HoldPoint hold) {
    return AiAnalysisHold(
      id: hold.id,
      x: hold.x,
      y: hold.y,
      size: hold.size,
      type: hold.type.name,
      color: hold.color.name,
      hand: hold.hand,
      foot: hold.foot,
      match: hold.match,
    );
  }

  final int id;
  final double x;
  final double y;
  final double size;
  final String type;
  final String color;
  final bool hand;
  final bool foot;
  final bool match;
}

class AiAnalysisResult {
  const AiAnalysisResult({
    required this.estimatedGrade,
    required this.summary,
    required this.cruxHint,
    required this.reachHint,
    required this.balanceHint,
    required this.footworkHint,
    required this.warnings,
  });

  final String estimatedGrade;
  final String summary;
  final String cruxHint;
  final String reachHint;
  final String balanceHint;
  final String footworkHint;
  final List<String> warnings;
}

class AiAnalysisViewData {
  const AiAnalysisViewData({
    required this.request,
    required this.prompt,
    required this.result,
  });

  final AiAnalysisRequest request;
  final String prompt;
  final AiAnalysisResult result;
}
