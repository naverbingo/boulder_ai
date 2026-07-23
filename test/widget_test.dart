import 'package:boulder_ai/main.dart';
import 'package:boulder_ai/models/hold.dart';
import 'package:boulder_ai/models/route_model.dart';
import 'package:boulder_ai/features/simulation/simulation_state.dart';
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
    expect(stats.match, 3);
    expect(stats.missingRecommendedMarks, isFalse);
  });

  test('hold match defaults keep hand and foot matching enabled', () {
    final hold = HoldPoint(x: 10, y: 10, type: HoldType.start);

    expect(hold.hand, isTrue);
    expect(hold.foot, isTrue);
    expect(hold.allowHandMatch, isTrue);
    expect(hold.allowFootMatch, isTrue);

    final restored = HoldPoint.fromMap({
      'id': 99,
      'x': 10.0,
      'y': 12.0,
      'size': 20.0,
      'type': HoldType.normal.name,
      'color': HoldColor.unknown.name,
      'hand': 1,
      'foot': 1,
      'match': 0,
    });

    expect(restored.allowHandMatch, isFalse);
    expect(restored.allowFootMatch, isTrue);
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

  test('simulation move history supports undo, redo, and reset', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 13);
    final route = RouteModel(
      id: 'simulation-route',
      name: 'Simulation route',
      grade: 'V1',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 101, x: 0.2, y: 0.7, type: HoldType.start),
        HoldPoint(id: 102, x: 0.4, y: 0.7, type: HoldType.start),
        HoldPoint(id: 201, x: 0.2, y: 0.9, type: HoldType.normal),
        HoldPoint(id: 202, x: 0.4, y: 0.9, type: HoldType.normal),
        HoldPoint(id: 301, x: 0.7, y: 0.4, type: HoldType.normal),
        HoldPoint(id: 401, x: 0.8, y: 0.2, type: HoldType.top),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);

    expect(controller.state.moveCount, 0);
    expect(controller.state.canUndoMove, isFalse);

    controller.attachLimbToHold(SimulationLimb.leftHand, route.holds[4]);

    expect(controller.state.leftHandHoldId, 301);
    expect(controller.state.moveCount, 1);
    expect(controller.state.canUndoMove, isTrue);

    controller.undoMove();

    expect(controller.state.leftHandHoldId, 101);
    expect(controller.state.moveCount, 0);
    expect(controller.state.canRedoMove, isTrue);

    controller.redoMove();

    expect(controller.state.leftHandHoldId, 301);
    expect(controller.state.moveCount, 1);

    controller.resetPose();

    expect(controller.state.leftHandHoldId, 101);
    expect(controller.state.moveCount, 0);
    expect(controller.state.canUndoMove, isFalse);
  });

  test(
    'simulation records foot free-space moves and clears redo on new move',
    () {
      final controller = SimulationController();
      final now = DateTime(2026, 7, 13);
      final route = RouteModel(
        id: 'free-foot-route',
        name: 'Free foot route',
        grade: 'V0',
        description: '',
        imagePath: '',
        holds: [
          HoldPoint(id: 501, x: 0.2, y: 0.7, type: HoldType.start),
          HoldPoint(id: 502, x: 0.4, y: 0.7, type: HoldType.start),
          HoldPoint(id: 601, x: 0.2, y: 0.9, type: HoldType.normal),
          HoldPoint(id: 602, x: 0.4, y: 0.9, type: HoldType.normal),
          HoldPoint(id: 701, x: 0.6, y: 0.8, type: HoldType.normal),
        ],
        createdAt: now,
        updatedAt: now,
      );

      controller.selectRoute(route);
      final initialLeftFootHoldId = controller.state.leftFootHoldId;
      controller.setFootFreePosition(
        SimulationLimb.leftFoot,
        const Offset(120, 240),
      );

      expect(controller.state.leftFootHoldId, isNull);
      expect(controller.state.leftFootFreePosition, const Offset(120, 240));
      expect(controller.state.moveHistory.single.toFreePosition, isNotNull);

      controller.clearFootPlacement(SimulationLimb.leftFoot);

      expect(controller.state.leftFootHoldId, isNull);
      expect(controller.state.leftFootFreePosition, isNull);
      expect(controller.state.leftFootContactState, FootContactState.released);
      expect(controller.state.moveCount, 2);
      expect(controller.state.moveHistory.last.fromFreePosition, isNotNull);
      expect(controller.state.moveHistory.last.toFreePosition, isNull);

      controller.undoMove();

      expect(controller.state.leftFootHoldId, isNull);
      expect(controller.state.leftFootFreePosition, const Offset(120, 240));
      expect(controller.state.leftFootContactState, FootContactState.free);
      expect(controller.state.canRedoMove, isTrue);

      controller.undoMove();

      expect(controller.state.leftFootHoldId, initialLeftFootHoldId);
      expect(controller.state.leftFootFreePosition, isNull);
      expect(controller.state.leftFootContactState, FootContactState.hold);

      controller.redoMove();
      controller.redoMove();

      expect(controller.state.leftFootHoldId, isNull);
      expect(controller.state.leftFootFreePosition, isNull);
      expect(controller.state.leftFootContactState, FootContactState.released);

      controller.attachLimbToHold(SimulationLimb.rightFoot, route.holds[4]);

      expect(controller.state.canRedoMove, isFalse);
      expect(controller.state.moveCount, 3);
    },
  );

  test('simulation move snapshots round-trip through json', () {
    final before = SimulationPoseSnapshot(
      leftHandHoldId: 1,
      rightHandHoldId: 2,
      leftFootHoldId: 3,
      rightFootHoldId: null,
      leftFootFreePosition: null,
      rightFootFreePosition: const Offset(12, 34),
      bodyCenter: const Offset(20, 40),
      isCompleted: false,
      completionDialogShown: false,
      isUnstable: false,
      phase: SimulationPhase.ready,
    );
    final after = SimulationPoseSnapshot(
      leftHandHoldId: 1,
      rightHandHoldId: 4,
      leftFootHoldId: 3,
      rightFootHoldId: null,
      leftFootFreePosition: null,
      rightFootFreePosition: const Offset(12, 34),
      bodyCenter: const Offset(24, 38),
      isCompleted: true,
      completionDialogShown: true,
      isUnstable: false,
      phase: SimulationPhase.completed,
    );
    final move = SimulationMove(
      id: 7,
      movedLimb: SimulationLimb.rightHand,
      fromHoldId: 2,
      toHoldId: 4,
      fromFreePosition: null,
      toFreePosition: null,
      bodyCenterBefore: before.bodyCenter,
      bodyCenterAfter: after.bodyCenter,
      phaseBefore: before.phase,
      phaseAfter: after.phase,
      poseBefore: before,
      poseAfter: after,
      createdAt: DateTime(2026, 7, 14, 10, 30),
    );

    final restored = SimulationMove.fromJson(move.toJson());

    expect(restored.id, 7);
    expect(restored.movedLimb, SimulationLimb.rightHand);
    expect(restored.toHoldId, 4);
    expect(restored.bodyCenterAfter, const Offset(24, 38));
    expect(restored.poseBefore.rightFootFreePosition, const Offset(12, 34));
    expect(restored.poseBefore.rightFootContactState, FootContactState.free);
    expect(restored.poseAfter.isCompleted, isTrue);
    expect(restored.phaseAfter, SimulationPhase.completed);
  });

  test('released foot is excluded from support and can attach again', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'released-foot-route',
      name: 'Released foot route',
      grade: 'V1',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 1, x: 0.2, y: 0.3, type: HoldType.start),
        HoldPoint(id: 2, x: 0.4, y: 0.3, type: HoldType.start),
        HoldPoint(id: 3, x: 0.2, y: 0.8, type: HoldType.normal),
        HoldPoint(id: 4, x: 0.4, y: 0.8, type: HoldType.normal),
        HoldPoint(id: 5, x: 0.6, y: 0.75, type: HoldType.normal),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);
    final initialSupport = controller.state.supportPointCount;

    controller.clearFootPlacement(SimulationLimb.leftFoot);

    expect(controller.state.leftFootContactState, FootContactState.released);
    expect(controller.state.leftFootHoldId, isNull);
    expect(controller.state.leftFootFreePosition, isNull);
    expect(controller.state.supportPointCount, initialSupport - 1);
    expect(controller.state.canMoveLimb(SimulationLimb.leftFoot), isTrue);

    controller.attachLimbToHold(SimulationLimb.leftFoot, route.holds.last);

    expect(controller.state.leftFootContactState, FootContactState.hold);
    expect(controller.state.leftFootHoldId, 5);
    expect(controller.state.moveCount, 2);
  });

  test('selecting a limb does not mutate pose or move history', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'selection-route',
      name: 'Selection route',
      grade: 'V1',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 1, x: 0.2, y: 0.3, type: HoldType.start),
        HoldPoint(id: 2, x: 0.4, y: 0.3, type: HoldType.start),
        HoldPoint(id: 3, x: 0.3, y: 0.7, type: HoldType.normal),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);
    final before = controller.state;

    controller.selectLimb(SimulationLimb.rightFoot);

    expect(controller.state.selectedLimb, SimulationLimb.rightFoot);
    expect(controller.state.leftHandHoldId, before.leftHandHoldId);
    expect(controller.state.rightHandHoldId, before.rightHandHoldId);
    expect(controller.state.leftFootHoldId, before.leftFootHoldId);
    expect(controller.state.rightFootHoldId, before.rightFootHoldId);
    expect(controller.state.leftFootFreePosition, before.leftFootFreePosition);
    expect(
      controller.state.rightFootFreePosition,
      before.rightFootFreePosition,
    );
    expect(controller.state.bodyCenter, before.bodyCenter);
    expect(controller.state.phase, before.phase);
    expect(controller.state.moveHistory, isEmpty);
    expect(controller.state.isCompleted, isFalse);
  });

  test('beginning and updating a drag only updates preview state', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'drag-preview-route',
      name: 'Drag preview route',
      grade: 'V1',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 1, x: 0.2, y: 0.3, type: HoldType.start),
        HoldPoint(id: 2, x: 0.4, y: 0.3, type: HoldType.start),
        HoldPoint(id: 3, x: 0.3, y: 0.7, type: HoldType.normal),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);
    final before = controller.state;

    controller.beginDrag(SimulationLimb.rightHand, const Offset(100, 120));
    controller.updateDrag(const Offset(120, 130));

    expect(controller.state.draggingLimb, SimulationLimb.rightHand);
    expect(controller.state.dragScreenPosition, const Offset(120, 130));
    expect(controller.state.leftHandHoldId, before.leftHandHoldId);
    expect(controller.state.rightHandHoldId, before.rightHandHoldId);
    expect(controller.state.leftFootHoldId, before.leftFootHoldId);
    expect(controller.state.rightFootHoldId, before.rightFootHoldId);
    expect(controller.state.bodyCenter, before.bodyCenter);
    expect(controller.state.moveHistory, isEmpty);
  });

  test('two-point support warns but does not block every movement', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'two-point-support-route',
      name: 'Two point support route',
      grade: 'V1',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 1, x: 0.2, y: 0.3, type: HoldType.start),
        HoldPoint(id: 2, x: 0.4, y: 0.3, type: HoldType.start),
        HoldPoint(id: 3, x: 0.6, y: 0.7, type: HoldType.normal, foot: false),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);

    expect(controller.state.supportPointCount, 2);
    expect(controller.state.canMoveLimb(SimulationLimb.leftHand), isTrue);
    expect(controller.state.canMoveLimb(SimulationLimb.rightHand), isTrue);
  });

  test(
    'start pose allows three-point start when only one foot is available',
    () {
      final controller = SimulationController();
      final now = DateTime(2026, 7, 14);
      final route = RouteModel(
        id: 'three-point-start-route',
        name: 'Three point start',
        grade: 'V0',
        description: '',
        imagePath: '',
        holds: [
          HoldPoint(id: 10, x: 0.2, y: 0.2, type: HoldType.start),
          HoldPoint(id: 11, x: 0.5, y: 0.2, type: HoldType.start),
          HoldPoint(id: 12, x: 0.3, y: 0.58, type: HoldType.normal),
        ],
        createdAt: now,
        updatedAt: now,
      );

      controller.selectRoute(route);

      expect(controller.state.connectedHandCount, 2);
      expect(controller.state.connectedFootCount, 1);
      expect(controller.state.supportPointCount, 3);
      expect(controller.state.phase, SimulationPhase.ready);
      expect(controller.state.canStartSimulation, isTrue);
    },
  );

  test('start pose stays in setup when only hands are available', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'hands-only-start-route',
      name: 'Hands only start',
      grade: 'V0',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 20, x: 0.2, y: 0.2, type: HoldType.start),
        HoldPoint(id: 21, x: 0.5, y: 0.2, type: HoldType.start),
        HoldPoint(id: 22, x: 0.3, y: 0.58, type: HoldType.normal, foot: false),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);

    expect(controller.state.connectedHandCount, 2);
    expect(controller.state.connectedFootCount, 0);
    expect(controller.state.supportPointCount, 2);
    expect(controller.state.phase, SimulationPhase.setup);
    expect(controller.state.canStartSimulation, isFalse);
  });

  test('both hands on the same top hold completes the simulation', () {
    final controller = SimulationController();
    final now = DateTime(2026, 7, 14);
    final route = RouteModel(
      id: 'same-top-route',
      name: 'Same top route',
      grade: 'V0',
      description: '',
      imagePath: '',
      holds: [
        HoldPoint(id: 30, x: 0.2, y: 0.7, type: HoldType.start),
        HoldPoint(id: 31, x: 0.4, y: 0.7, type: HoldType.start),
        HoldPoint(id: 32, x: 0.3, y: 0.9, type: HoldType.normal),
        HoldPoint(id: 40, x: 0.3, y: 0.2, type: HoldType.top),
      ],
      createdAt: now,
      updatedAt: now,
    );

    controller.selectRoute(route);
    controller.attachLimbToHold(SimulationLimb.leftHand, route.holds.last);
    controller.attachLimbToHold(SimulationLimb.rightHand, route.holds.last);

    expect(controller.state.leftHandHoldId, 40);
    expect(controller.state.rightHandHoldId, 40);
    expect(controller.state.isCompleted, isTrue);
    expect(controller.state.phase, SimulationPhase.completed);
  });
}
