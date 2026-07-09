import 'package:boulder_ai/main.dart';
import 'package:boulder_ai/models/hold.dart';
import 'package:boulder_ai/models/route_model.dart';
import 'package:boulder_ai/services/ai_analysis_service.dart';
import 'package:boulder_ai/services/vision_service.dart';
import 'package:boulder_ai/viewmodels/editor_provider.dart';
import 'package:boulder_ai/widgets/route_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Boulder AI app renders home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BoulderAIApp()));

    expect(find.text('Boulder AI'), findsOneWidget);
    expect(find.text('도전루트 만들기'), findsOneWidget);
    expect(find.text('즐겨찾기 암장'), findsOneWidget);
  });

  test('loading and saving a route resets undo and redo history', () {
    final controller = EditorController(VisionService());
    final now = DateTime(2026, 7, 8);
    final route = RouteModel(
      id: 'route-1',
      name: 'V2 노랑',
      gym: '테스트 암장',
      grade: 'V2',
      description: '밸런스 문제',
      imagePath: 'test-wall.jpg',
      holds: [
        HoldPoint(x: 10, y: 10, type: HoldType.start),
        HoldPoint(x: 30, y: 30, type: HoldType.normal),
        HoldPoint(x: 50, y: 50, type: HoldType.top),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.loadRoute(route);

    expect(controller.state.canUndo, isFalse);
    expect(controller.state.canRedo, isFalse);
    expect(controller.state.holds.length, 3);

    expect(controller.addHold(70, 70), isNull);

    expect(controller.state.canUndo, isTrue);
    expect(controller.state.holds.length, 4);

    controller.undo();

    expect(controller.state.holds.length, 3);
    expect(controller.state.canUndo, isFalse);
    expect(controller.state.canRedo, isTrue);

    controller.redo();
    expect(controller.state.holds.length, 4);

    controller.markRouteSaved(
      RouteModel(
        id: route.id,
        name: route.name,
        gym: route.gym,
        grade: route.grade,
        description: route.description,
        imagePath: route.imagePath,
        holds: controller.state.holds,
        routeColor: route.routeColor,
        createdAt: route.createdAt,
        updatedAt: now.add(const Duration(minutes: 1)),
      ),
    );

    expect(controller.state.canUndo, isFalse);
    expect(controller.state.canRedo, isFalse);
  });

  test('route hold stats counts type and usage flags', () {
    final stats = RouteHoldStats.fromHolds([
      HoldPoint(
        x: 10,
        y: 10,
        type: HoldType.start,
        hand: true,
        foot: true,
        match: true,
      ),
      HoldPoint(x: 20, y: 20, type: HoldType.normal, hand: true, foot: false),
      HoldPoint(x: 30, y: 30, type: HoldType.top, hand: false, foot: true),
    ]);

    expect(stats.total, 3);
    expect(stats.start, 1);
    expect(stats.top, 1);
    expect(stats.hand, 2);
    expect(stats.foot, 2);
    expect(stats.match, 1);
    expect(stats.missingRecommendedMarks, isFalse);
  });

  test('AI analysis mock reports missing start and top holds', () async {
    final now = DateTime(2026, 7, 9);
    final route = RouteModel(
      id: 'draft',
      name: '테스트 루트',
      grade: 'V3',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(
          x: 10,
          y: 10,
          type: HoldType.normal,
          foot: false,
          match: true,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final data = await AiAnalysisService().analyzeRoute(route);
    final result = data.result;

    expect(result.estimatedGrade, 'V3');
    expect(result.summary, contains('짧고 압축적인 루트'));
    expect(result.cruxHint, contains('매치'));
    expect(result.footworkHint, contains('발 홀드가 부족'));
    expect(result.warnings, contains('START 홀드가 없습니다.'));
    expect(result.warnings, contains('TOP 홀드가 없습니다.'));
    expect(data.request.holdCount, 1);
    expect(data.request.holds.first.match, isTrue);
    expect(data.prompt, contains('너는 클라이밍 루트 분석 전문가다.'));
    expect(data.prompt, contains('홀드별 좌표'));
  });
}
