import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/widgets.dart';

import '../../models/hold.dart';
import '../../models/route_model.dart';
import '../../models/simulation_calibration.dart';
import 'models/limb_orientation.dart';

enum SimulationLimb { leftHand, rightHand, leftFoot, rightFoot }

enum SimulationPhase { setup, ready, moving, completed, unstable }

enum FootContactState { hold, free, released }

class SimulationMove {
  const SimulationMove({
    required this.id,
    required this.movedLimb,
    required this.fromHoldId,
    required this.toHoldId,
    required this.fromFreePosition,
    required this.toFreePosition,
    required this.bodyCenterBefore,
    required this.bodyCenterAfter,
    required this.phaseBefore,
    required this.phaseAfter,
    required this.poseBefore,
    required this.poseAfter,
    required this.createdAt,
  });

  final int id;
  final SimulationLimb movedLimb;
  final int? fromHoldId;
  final int? toHoldId;
  final Offset? fromFreePosition;
  final Offset? toFreePosition;
  final Offset? bodyCenterBefore;
  final Offset? bodyCenterAfter;
  final SimulationPhase phaseBefore;
  final SimulationPhase phaseAfter;
  final SimulationPoseSnapshot poseBefore;
  final SimulationPoseSnapshot poseAfter;
  final DateTime createdAt;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'movedLimb': movedLimb.name,
      'fromHoldId': fromHoldId,
      'toHoldId': toHoldId,
      'fromFreePosition': _offsetToJson(fromFreePosition),
      'toFreePosition': _offsetToJson(toFreePosition),
      'bodyCenterBefore': _offsetToJson(bodyCenterBefore),
      'bodyCenterAfter': _offsetToJson(bodyCenterAfter),
      'phaseBefore': phaseBefore.name,
      'phaseAfter': phaseAfter.name,
      'poseBefore': poseBefore.toJson(),
      'poseAfter': poseAfter.toJson(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory SimulationMove.fromJson(Map<String, Object?> json) {
    final limbName =
        json['movedLimb'] as String? ?? SimulationLimb.leftHand.name;
    final phaseBeforeName =
        json['phaseBefore'] as String? ?? SimulationPhase.ready.name;
    final phaseAfterName =
        json['phaseAfter'] as String? ?? SimulationPhase.ready.name;

    return SimulationMove(
      id: (json['id'] as num?)?.toInt() ?? 0,
      movedLimb: SimulationLimb.values.byName(limbName),
      fromHoldId: (json['fromHoldId'] as num?)?.toInt(),
      toHoldId: (json['toHoldId'] as num?)?.toInt(),
      fromFreePosition: _offsetFromJson(json['fromFreePosition']),
      toFreePosition: _offsetFromJson(json['toFreePosition']),
      bodyCenterBefore: _offsetFromJson(json['bodyCenterBefore']),
      bodyCenterAfter: _offsetFromJson(json['bodyCenterAfter']),
      phaseBefore: SimulationPhase.values.byName(phaseBeforeName),
      phaseAfter: SimulationPhase.values.byName(phaseAfterName),
      poseBefore: SimulationPoseSnapshot.fromJson(
        (json['poseBefore'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      poseAfter: SimulationPoseSnapshot.fromJson(
        (json['poseAfter'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class SimulationPoseSnapshot {
  const SimulationPoseSnapshot({
    required this.leftHandHoldId,
    required this.rightHandHoldId,
    required this.leftFootHoldId,
    required this.rightFootHoldId,
    required this.leftFootFreePosition,
    required this.rightFootFreePosition,
    this.leftFootContactState,
    this.rightFootContactState,
    required this.bodyCenter,
    this.shoulderCenter,
    this.pelvisCenter,
    required this.isCompleted,
    required this.completionDialogShown,
    required this.isUnstable,
    required this.phase,
  });

  final int? leftHandHoldId;
  final int? rightHandHoldId;
  final int? leftFootHoldId;
  final int? rightFootHoldId;
  final Offset? leftFootFreePosition;
  final Offset? rightFootFreePosition;
  final FootContactState? leftFootContactState;
  final FootContactState? rightFootContactState;
  final Offset? bodyCenter;
  final Offset? shoulderCenter;
  final Offset? pelvisCenter;
  final bool isCompleted;
  final bool completionDialogShown;
  final bool isUnstable;
  final SimulationPhase phase;

  Map<String, Object?> toJson() {
    return {
      'leftHandHoldId': leftHandHoldId,
      'rightHandHoldId': rightHandHoldId,
      'leftFootHoldId': leftFootHoldId,
      'rightFootHoldId': rightFootHoldId,
      'leftFootFreePosition': _offsetToJson(leftFootFreePosition),
      'rightFootFreePosition': _offsetToJson(rightFootFreePosition),
      'leftFootContactState': effectiveLeftFootContactState.name,
      'rightFootContactState': effectiveRightFootContactState.name,
      'bodyCenter': _offsetToJson(bodyCenter),
      'shoulderCenter': _offsetToJson(shoulderCenter),
      'pelvisCenter': _offsetToJson(pelvisCenter),
      'isCompleted': isCompleted,
      'completionDialogShown': completionDialogShown,
      'isUnstable': isUnstable,
      'phase': phase.name,
      'simulationPhase': phase.name,
    };
  }

  factory SimulationPoseSnapshot.fromJson(Map<String, Object?> json) {
    final phaseName =
        json['simulationPhase'] as String? ??
        json['phase'] as String? ??
        SimulationPhase.ready.name;
    return SimulationPoseSnapshot(
      leftHandHoldId: (json['leftHandHoldId'] as num?)?.toInt(),
      rightHandHoldId: (json['rightHandHoldId'] as num?)?.toInt(),
      leftFootHoldId: (json['leftFootHoldId'] as num?)?.toInt(),
      rightFootHoldId: (json['rightFootHoldId'] as num?)?.toInt(),
      leftFootFreePosition: _offsetFromJson(json['leftFootFreePosition']),
      rightFootFreePosition: _offsetFromJson(json['rightFootFreePosition']),
      leftFootContactState: _footContactStateFromJson(
        json['leftFootContactState'],
        holdId: (json['leftFootHoldId'] as num?)?.toInt(),
        freePosition: _offsetFromJson(json['leftFootFreePosition']),
      ),
      rightFootContactState: _footContactStateFromJson(
        json['rightFootContactState'],
        holdId: (json['rightFootHoldId'] as num?)?.toInt(),
        freePosition: _offsetFromJson(json['rightFootFreePosition']),
      ),
      bodyCenter: _offsetFromJson(json['bodyCenter']),
      shoulderCenter: _offsetFromJson(json['shoulderCenter']),
      pelvisCenter: _offsetFromJson(json['pelvisCenter']),
      isCompleted: json['isCompleted'] as bool? ?? false,
      completionDialogShown: json['completionDialogShown'] as bool? ?? false,
      isUnstable: json['isUnstable'] as bool? ?? false,
      phase: SimulationPhase.values.byName(phaseName),
    );
  }

  FootContactState get effectiveLeftFootContactState =>
      leftFootContactState ??
      _deriveFootContactState(leftFootHoldId, leftFootFreePosition);

  FootContactState get effectiveRightFootContactState =>
      rightFootContactState ??
      _deriveFootContactState(rightFootHoldId, rightFootFreePosition);
}

Map<String, Object?>? _offsetToJson(Offset? value) {
  if (value == null) return null;
  return {'x': value.dx, 'y': value.dy};
}

Offset? _offsetFromJson(Object? value) {
  if (value is! Map) return null;
  final x = value['x'];
  final y = value['y'];
  if (x is! num || y is! num) return null;
  return Offset(x.toDouble(), y.toDouble());
}

FootContactState _deriveFootContactState(int? holdId, Offset? freePosition) {
  if (holdId != null) return FootContactState.hold;
  if (freePosition != null) return FootContactState.free;
  return FootContactState.released;
}

FootContactState _footContactStateFromJson(
  Object? value, {
  required int? holdId,
  required Offset? freePosition,
}) {
  if (value is String) {
    for (final state in FootContactState.values) {
      if (state.name == value) return state;
    }
  }
  return _deriveFootContactState(holdId, freePosition);
}

class SimulationState {
  const SimulationState({
    this.selectedRoute,
    this.leftHandHoldId,
    this.rightHandHoldId,
    this.leftFootHoldId,
    this.rightFootHoldId,
    this.leftFootFreePosition,
    this.rightFootFreePosition,
    this.leftFootContactState = FootContactState.released,
    this.rightFootContactState = FootContactState.released,
    this.bodyCenter,
    this.draggingLimb,
    this.dragScreenPosition,
    this.dragStartScreenPosition,
    this.isCompleted = false,
    this.completionDialogShown = false,
    this.isUnstable = false,
    this.phase = SimulationPhase.setup,
    this.calibration,
    this.isCalibrating = false,
    this.calibrationPoints = const [],
    this.debugOverlayEnabled = false,
    this.selectedLimb = SimulationLimb.leftHand,
    this.leftHandOrientation = LimbOrientation.neutral,
    this.rightHandOrientation = LimbOrientation.neutral,
    this.leftFootOrientation = LimbOrientation.neutral,
    this.rightFootOrientation = LimbOrientation.neutral,
    this.moveHistory = const [],
    this.redoMoveHistory = const [],
  });

  final RouteModel? selectedRoute;
  final int? leftHandHoldId;
  final int? rightHandHoldId;
  final int? leftFootHoldId;
  final int? rightFootHoldId;
  final Offset? leftFootFreePosition;
  final Offset? rightFootFreePosition;
  final FootContactState leftFootContactState;
  final FootContactState rightFootContactState;
  final Offset? bodyCenter;
  final SimulationLimb? draggingLimb;
  final Offset? dragScreenPosition;
  final Offset? dragStartScreenPosition;
  final bool isCompleted;
  final bool completionDialogShown;
  final bool isUnstable;
  final SimulationPhase phase;
  final SimulationCalibrationModel? calibration;
  final bool isCalibrating;
  final List<Offset> calibrationPoints;
  final bool debugOverlayEnabled;
  final SimulationLimb selectedLimb;
  final LimbOrientation leftHandOrientation;
  final LimbOrientation rightHandOrientation;
  final LimbOrientation leftFootOrientation;
  final LimbOrientation rightFootOrientation;
  final List<SimulationMove> moveHistory;
  final List<SimulationMove> redoMoveHistory;

  int get moveCount => moveHistory.length;

  bool get canUndoMove => moveHistory.isNotEmpty;

  bool get canRedoMove => redoMoveHistory.isNotEmpty;

  int get connectedHandCount =>
      (leftHandHoldId == null ? 0 : 1) + (rightHandHoldId == null ? 0 : 1);

  int get connectedFootCount =>
      (leftFootContactState == FootContactState.released ? 0 : 1) +
      (rightFootContactState == FootContactState.released ? 0 : 1);

  int get connectedLimbCount => connectedHandCount + connectedFootCount;

  int get supportPointCount => connectedLimbCount;

  String get supportLabel {
    return switch (supportPointCount) {
      >= 4 => '4점 지지',
      3 => '3점 지지',
      2 => '2점 지지',
      _ => '불안정',
    };
  }

  bool get hasInitialPose => connectedHandCount >= 1 && connectedFootCount >= 1;

  bool get canStartSimulation =>
      connectedHandCount >= 1 && connectedLimbCount >= 3;

  bool canMoveLimb(SimulationLimb limb) {
    if (phase == SimulationPhase.setup || !hasInitialPose) return true;
    final remainingSupport =
        supportPointCount - (_isLimbConnected(limb) ? 1 : 0);
    return remainingSupport >= 1;
  }

  LimbOrientation orientationFor(SimulationLimb limb) {
    return switch (limb) {
      SimulationLimb.leftHand => leftHandOrientation,
      SimulationLimb.rightHand => rightHandOrientation,
      SimulationLimb.leftFoot => leftFootOrientation,
      SimulationLimb.rightFoot => rightFootOrientation,
    };
  }

  SimulationState copyWith({
    RouteModel? selectedRoute,
    int? leftHandHoldId,
    int? rightHandHoldId,
    int? leftFootHoldId,
    int? rightFootHoldId,
    Offset? leftFootFreePosition,
    Offset? rightFootFreePosition,
    FootContactState? leftFootContactState,
    FootContactState? rightFootContactState,
    Offset? bodyCenter,
    SimulationLimb? draggingLimb,
    Offset? dragScreenPosition,
    Offset? dragStartScreenPosition,
    bool? isCompleted,
    bool? completionDialogShown,
    bool? isUnstable,
    SimulationPhase? phase,
    SimulationCalibrationModel? calibration,
    bool? isCalibrating,
    List<Offset>? calibrationPoints,
    bool? debugOverlayEnabled,
    SimulationLimb? selectedLimb,
    LimbOrientation? leftHandOrientation,
    LimbOrientation? rightHandOrientation,
    LimbOrientation? leftFootOrientation,
    LimbOrientation? rightFootOrientation,
    List<SimulationMove>? moveHistory,
    List<SimulationMove>? redoMoveHistory,
    bool clearLeftFoot = false,
    bool clearRightFoot = false,
    bool clearLeftFootFreePosition = false,
    bool clearRightFootFreePosition = false,
    bool clearDrag = false,
    bool clearCalibration = false,
  }) {
    return SimulationState(
      selectedRoute: selectedRoute ?? this.selectedRoute,
      leftHandHoldId: leftHandHoldId ?? this.leftHandHoldId,
      rightHandHoldId: rightHandHoldId ?? this.rightHandHoldId,
      leftFootHoldId: clearLeftFoot
          ? null
          : leftFootHoldId ?? this.leftFootHoldId,
      rightFootHoldId: clearRightFoot
          ? null
          : rightFootHoldId ?? this.rightFootHoldId,
      leftFootFreePosition: clearLeftFootFreePosition
          ? null
          : leftFootFreePosition ?? this.leftFootFreePosition,
      rightFootFreePosition: clearRightFootFreePosition
          ? null
          : rightFootFreePosition ?? this.rightFootFreePosition,
      leftFootContactState: leftFootContactState ?? this.leftFootContactState,
      rightFootContactState:
          rightFootContactState ?? this.rightFootContactState,
      bodyCenter: bodyCenter ?? this.bodyCenter,
      draggingLimb: clearDrag ? null : draggingLimb ?? this.draggingLimb,
      dragScreenPosition: clearDrag
          ? null
          : dragScreenPosition ?? this.dragScreenPosition,
      dragStartScreenPosition: clearDrag
          ? null
          : dragStartScreenPosition ?? this.dragStartScreenPosition,
      isCompleted: isCompleted ?? this.isCompleted,
      completionDialogShown:
          completionDialogShown ?? this.completionDialogShown,
      isUnstable: isUnstable ?? this.isUnstable,
      phase: phase ?? this.phase,
      calibration: clearCalibration ? null : calibration ?? this.calibration,
      isCalibrating: isCalibrating ?? this.isCalibrating,
      calibrationPoints: calibrationPoints ?? this.calibrationPoints,
      debugOverlayEnabled: debugOverlayEnabled ?? this.debugOverlayEnabled,
      selectedLimb: selectedLimb ?? this.selectedLimb,
      leftHandOrientation: leftHandOrientation ?? this.leftHandOrientation,
      rightHandOrientation: rightHandOrientation ?? this.rightHandOrientation,
      leftFootOrientation: leftFootOrientation ?? this.leftFootOrientation,
      rightFootOrientation: rightFootOrientation ?? this.rightFootOrientation,
      moveHistory: moveHistory ?? this.moveHistory,
      redoMoveHistory: redoMoveHistory ?? this.redoMoveHistory,
    );
  }

  bool _isLimbConnected(SimulationLimb limb) {
    return switch (limb) {
      SimulationLimb.leftHand => leftHandHoldId != null,
      SimulationLimb.rightHand => rightHandHoldId != null,
      SimulationLimb.leftFoot =>
        leftFootContactState != FootContactState.released,
      SimulationLimb.rightFoot =>
        rightFootContactState != FootContactState.released,
    };
  }
}

final simulationProvider =
    StateNotifierProvider<SimulationController, SimulationState>((ref) {
      return SimulationController();
    });

class SimulationController extends StateNotifier<SimulationState> {
  SimulationController() : super(const SimulationState());

  int _nextMoveId = 1;
  DateTime? _lastDragUpdateAt;
  Offset? _lastDragUpdatePosition;

  void selectRoute(RouteModel route) {
    _nextMoveId = 1;
    final starts =
        route.holds.where((hold) => hold.type == HoldType.start).toList()
          ..sort((a, b) => a.x.compareTo(b.x));
    final leftHandHoldId = starts.isEmpty ? null : starts.first.id;
    final rightHandHoldId = starts.length > 1
        ? starts.last.id
        : starts.isEmpty
        ? null
        : starts.first.id;
    final startCenter = _averageHolds(starts);
    final footHolds = _initialFootHolds(route, startCenter);
    int? leftFootHoldId;
    int? rightFootHoldId;
    if (footHolds.length >= 2) {
      final sortedFeet = [...footHolds]..sort((a, b) => a.x.compareTo(b.x));
      leftFootHoldId = sortedFeet.first.id;
      rightFootHoldId = sortedFeet.last.id;
    } else if (footHolds.length == 1) {
      final foot = footHolds.first;
      final centerX = startCenter?.dx ?? foot.x;
      if (foot.x <= centerX) {
        leftFootHoldId = foot.id;
      } else {
        rightFootHoldId = foot.id;
      }
    }
    final supportCount = _supportPointCount(
      leftHandHoldId: leftHandHoldId,
      rightHandHoldId: rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      leftFootFreePosition: null,
      rightFootFreePosition: null,
      leftFootContactState: leftFootHoldId == null
          ? FootContactState.released
          : FootContactState.hold,
      rightFootContactState: rightFootHoldId == null
          ? FootContactState.released
          : FootContactState.hold,
    );
    final phase = supportCount >= 3
        ? SimulationPhase.ready
        : SimulationPhase.setup;

    state = SimulationState(
      selectedRoute: route,
      leftHandHoldId: leftHandHoldId,
      rightHandHoldId: rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      leftFootContactState: leftFootHoldId == null
          ? FootContactState.released
          : FootContactState.hold,
      rightFootContactState: rightFootHoldId == null
          ? FootContactState.released
          : FootContactState.hold,
      bodyCenter: _calculateStoredBodyCenter(
        route,
        leftHandHoldId,
        rightHandHoldId,
        leftFootHoldId,
        rightFootHoldId,
        null,
        null,
      ),
      isCompleted: false,
      completionDialogShown: false,
      isUnstable: false,
      phase: phase,
      calibration: state.calibration,
      selectedLimb: SimulationLimb.leftHand,
      moveHistory: const [],
      redoMoveHistory: const [],
    );
    _logBodyCenterRecalculated('initialPose');
  }

  void selectLimb(SimulationLimb limb) {
    state = state.copyWith(selectedLimb: limb);
  }

  void setLimbOrientation(SimulationLimb limb, LimbOrientation orientation) {
    state = switch (limb) {
      SimulationLimb.leftHand => state.copyWith(
        selectedLimb: limb,
        leftHandOrientation: orientation,
      ),
      SimulationLimb.rightHand => state.copyWith(
        selectedLimb: limb,
        rightHandOrientation: orientation,
      ),
      SimulationLimb.leftFoot => state.copyWith(
        selectedLimb: limb,
        leftFootOrientation: orientation,
      ),
      SimulationLimb.rightFoot => state.copyWith(
        selectedLimb: limb,
        rightFootOrientation: orientation,
      ),
    };
  }

  void moveSelectedLimbToHold(HoldPoint hold) {
    attachLimbToHold(state.selectedLimb, hold);
  }

  void attachLimbToHold(SimulationLimb limb, HoldPoint hold) {
    final before = _snapshot(state);
    int? leftHandHoldId = state.leftHandHoldId;
    int? rightHandHoldId = state.rightHandHoldId;
    int? leftFootHoldId = state.leftFootHoldId;
    int? rightFootHoldId = state.rightFootHoldId;

    switch (limb) {
      case SimulationLimb.leftHand:
        leftHandHoldId = hold.id;
      case SimulationLimb.rightHand:
        rightHandHoldId = hold.id;
      case SimulationLimb.leftFoot:
        leftFootHoldId = hold.id;
      case SimulationLimb.rightFoot:
        rightFootHoldId = hold.id;
    }

    final leftFootFreePosition = limb == SimulationLimb.leftFoot
        ? null
        : state.leftFootFreePosition;
    final rightFootFreePosition = limb == SimulationLimb.rightFoot
        ? null
        : state.rightFootFreePosition;
    final leftFootContactState = limb == SimulationLimb.leftFoot
        ? FootContactState.hold
        : state.leftFootContactState;
    final rightFootContactState = limb == SimulationLimb.rightFoot
        ? FootContactState.hold
        : state.rightFootContactState;

    final completed = _isCompleted(
      state.selectedRoute,
      leftHandHoldId,
      rightHandHoldId,
    );
    final unstable =
        _supportPointCount(
          leftHandHoldId: leftHandHoldId,
          rightHandHoldId: rightHandHoldId,
          leftFootHoldId: leftFootHoldId,
          rightFootHoldId: rightFootHoldId,
          leftFootFreePosition: leftFootFreePosition,
          rightFootFreePosition: rightFootFreePosition,
          leftFootContactState: leftFootContactState,
          rightFootContactState: rightFootContactState,
        ) <=
        1;

    final next = state.copyWith(
      leftHandHoldId: leftHandHoldId,
      rightHandHoldId: rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      leftFootContactState: leftFootContactState,
      rightFootContactState: rightFootContactState,
      bodyCenter: _calculateStoredBodyCenter(
        state.selectedRoute,
        leftHandHoldId,
        rightHandHoldId,
        leftFootHoldId,
        rightFootHoldId,
        leftFootFreePosition,
        rightFootFreePosition,
      ),
      isCompleted: completed,
      completionDialogShown: completed && state.isCompleted
          ? state.completionDialogShown
          : false,
      isUnstable: unstable,
      phase: completed
          ? SimulationPhase.completed
          : unstable
          ? SimulationPhase.unstable
          : SimulationPhase.ready,
      selectedLimb: limb,
      leftFootFreePosition: leftFootFreePosition,
      rightFootFreePosition: rightFootFreePosition,
      clearLeftFootFreePosition: limb == SimulationLimb.leftFoot,
      clearRightFootFreePosition: limb == SimulationLimb.rightFoot,
      clearDrag: true,
    );
    state = _withRecordedMove(before: before, after: next, limb: limb);
  }

  void setFootFreePosition(SimulationLimb limb, Offset position) {
    final before = _snapshot(state);
    if (limb == SimulationLimb.leftFoot) {
      final supportCount = _supportPointCount(
        leftHandHoldId: state.leftHandHoldId,
        rightHandHoldId: state.rightHandHoldId,
        leftFootHoldId: null,
        rightFootHoldId: state.rightFootHoldId,
        leftFootFreePosition: position,
        rightFootFreePosition: state.rightFootFreePosition,
        leftFootContactState: FootContactState.free,
        rightFootContactState: state.rightFootContactState,
      );
      final next = state.copyWith(
        leftFootFreePosition: position,
        leftFootContactState: FootContactState.free,
        bodyCenter: _calculateStoredBodyCenter(
          state.selectedRoute,
          state.leftHandHoldId,
          state.rightHandHoldId,
          null,
          state.rightFootHoldId,
          position,
          state.rightFootFreePosition,
        ),
        selectedLimb: limb,
        clearLeftFoot: true,
        clearDrag: true,
        isUnstable: supportCount <= 1,
        phase: supportCount <= 1
            ? SimulationPhase.unstable
            : SimulationPhase.ready,
      );
      state = _withRecordedMove(before: before, after: next, limb: limb);
      return;
    }
    if (limb == SimulationLimb.rightFoot) {
      final supportCount = _supportPointCount(
        leftHandHoldId: state.leftHandHoldId,
        rightHandHoldId: state.rightHandHoldId,
        leftFootHoldId: state.leftFootHoldId,
        rightFootHoldId: null,
        leftFootFreePosition: state.leftFootFreePosition,
        rightFootFreePosition: position,
        leftFootContactState: state.leftFootContactState,
        rightFootContactState: FootContactState.free,
      );
      final next = state.copyWith(
        rightFootFreePosition: position,
        rightFootContactState: FootContactState.free,
        bodyCenter: _calculateStoredBodyCenter(
          state.selectedRoute,
          state.leftHandHoldId,
          state.rightHandHoldId,
          state.leftFootHoldId,
          null,
          state.leftFootFreePosition,
          position,
        ),
        selectedLimb: limb,
        clearRightFoot: true,
        clearDrag: true,
        isUnstable: supportCount <= 1,
        phase: supportCount <= 1
            ? SimulationPhase.unstable
            : SimulationPhase.ready,
      );
      state = _withRecordedMove(before: before, after: next, limb: limb);
    }
  }

  void clearFootPlacement(SimulationLimb limb) {
    if (limb != SimulationLimb.leftFoot && limb != SimulationLimb.rightFoot) {
      return;
    }
    final before = _snapshot(state);
    final leftFootHoldId = limb == SimulationLimb.leftFoot
        ? null
        : state.leftFootHoldId;
    final rightFootHoldId = limb == SimulationLimb.rightFoot
        ? null
        : state.rightFootHoldId;
    final leftFootFreePosition = limb == SimulationLimb.leftFoot
        ? null
        : state.leftFootFreePosition;
    final rightFootFreePosition = limb == SimulationLimb.rightFoot
        ? null
        : state.rightFootFreePosition;
    final leftFootContactState = limb == SimulationLimb.leftFoot
        ? FootContactState.released
        : state.leftFootContactState;
    final rightFootContactState = limb == SimulationLimb.rightFoot
        ? FootContactState.released
        : state.rightFootContactState;
    final supportCount = _supportPointCount(
      leftHandHoldId: state.leftHandHoldId,
      rightHandHoldId: state.rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      leftFootFreePosition: leftFootFreePosition,
      rightFootFreePosition: rightFootFreePosition,
      leftFootContactState: leftFootContactState,
      rightFootContactState: rightFootContactState,
    );
    final completed = _isCompleted(
      state.selectedRoute,
      state.leftHandHoldId,
      state.rightHandHoldId,
    );
    final next = state.copyWith(
      selectedLimb: limb,
      bodyCenter: _calculateStoredBodyCenter(
        state.selectedRoute,
        state.leftHandHoldId,
        state.rightHandHoldId,
        leftFootHoldId,
        rightFootHoldId,
        leftFootFreePosition,
        rightFootFreePosition,
      ),
      isCompleted: completed,
      isUnstable: supportCount <= 1,
      phase: completed
          ? SimulationPhase.completed
          : supportCount <= 1
          ? SimulationPhase.unstable
          : SimulationPhase.ready,
      clearLeftFoot: limb == SimulationLimb.leftFoot,
      clearRightFoot: limb == SimulationLimb.rightFoot,
      clearLeftFootFreePosition: limb == SimulationLimb.leftFoot,
      clearRightFootFreePosition: limb == SimulationLimb.rightFoot,
      leftFootContactState: leftFootContactState,
      rightFootContactState: rightFootContactState,
      clearDrag: true,
    );
    state = _withRecordedMove(before: before, after: next, limb: limb);
  }

  void beginDrag(SimulationLimb limb, Offset screenPosition) {
    _lastDragUpdateAt = DateTime.now();
    _lastDragUpdatePosition = screenPosition;
    state = state.copyWith(
      selectedLimb: limb,
      draggingLimb: limb,
      dragScreenPosition: screenPosition,
      dragStartScreenPosition: screenPosition,
      phase: SimulationPhase.moving,
    );
  }

  void updateDrag(Offset screenPosition) {
    if (state.draggingLimb == null) return;
    final now = DateTime.now();
    final lastAt = _lastDragUpdateAt;
    final lastPosition = _lastDragUpdatePosition;
    if (lastAt != null && lastPosition != null) {
      final elapsedMs = now.difference(lastAt).inMilliseconds;
      final distance = (screenPosition - lastPosition).distance;
      if (elapsedMs < 16 && distance < 1.5) return;
    }
    _lastDragUpdateAt = now;
    _lastDragUpdatePosition = screenPosition;
    state = state.copyWith(dragScreenPosition: screenPosition);
  }

  void cancelDrag() {
    _lastDragUpdateAt = null;
    _lastDragUpdatePosition = null;
    state = state.copyWith(clearDrag: true, phase: SimulationPhase.ready);
  }

  void resetPose() {
    final route = state.selectedRoute;
    if (route == null) return;
    final debugOverlayEnabled = state.debugOverlayEnabled;
    selectRoute(route);
    state = state.copyWith(debugOverlayEnabled: debugOverlayEnabled);
  }

  void undoMove() {
    if (state.moveHistory.isEmpty) return;
    final move = state.moveHistory.last;
    final remainingHistory = state.moveHistory.sublist(
      0,
      state.moveHistory.length - 1,
    );
    state = _restoreSnapshot(
      move.poseBefore,
      selectedLimb: move.movedLimb,
      moveHistory: remainingHistory,
      redoMoveHistory: [move, ...state.redoMoveHistory],
    );
    _logBodyCenterRecalculated('undo');
  }

  void redoMove() {
    if (state.redoMoveHistory.isEmpty) return;
    final move = state.redoMoveHistory.first;
    state = _restoreSnapshot(
      move.poseAfter,
      selectedLimb: move.movedLimb,
      moveHistory: [...state.moveHistory, move],
      redoMoveHistory: state.redoMoveHistory.sublist(1),
    );
    _logBodyCenterRecalculated('redo');
  }

  void markCompletionDialogShown() {
    state = state.copyWith(completionDialogShown: true);
  }

  void startCalibration() {
    state = state.copyWith(isCalibrating: true, calibrationPoints: const []);
  }

  void cancelCalibration() {
    state = state.copyWith(isCalibrating: false, calibrationPoints: const []);
  }

  void clearCalibration() {
    state = state.copyWith(
      isCalibrating: false,
      calibrationPoints: const [],
      clearCalibration: true,
    );
  }

  void addCalibrationPoint(Offset point, {required double boltHoleSpacingCm}) {
    if (!state.isCalibrating) return;
    final points = [...state.calibrationPoints, point];
    if (points.length < 2) {
      state = state.copyWith(calibrationPoints: points);
      return;
    }

    final pixelDistance = (points[1] - points[0]).distance;
    if (pixelDistance <= 0) {
      state = state.copyWith(calibrationPoints: const []);
      return;
    }

    state = state.copyWith(
      calibration: SimulationCalibrationModel.fromPoints(
        boltHoleSpacingCm: boltHoleSpacingCm,
        pixelDistance: pixelDistance,
      ),
      isCalibrating: false,
      calibrationPoints: points.take(2).toList(),
    );
  }

  void toggleDebugOverlay() {
    state = state.copyWith(debugOverlayEnabled: !state.debugOverlayEnabled);
  }

  Offset? _calculateStoredBodyCenter(
    RouteModel? route,
    int? leftHandHoldId,
    int? rightHandHoldId,
    int? leftFootHoldId,
    int? rightFootHoldId,
    Offset? leftFootFreePosition,
    Offset? rightFootFreePosition,
  ) {
    if (route == null) return null;

    Offset? byId(int? id) {
      if (id == null) return null;
      for (final hold in route.holds) {
        if (hold.id == id) return Offset(hold.x, hold.y);
      }
      return null;
    }

    final points = [
      byId(leftHandHoldId),
      byId(rightHandHoldId),
      byId(leftFootHoldId),
      byId(rightFootHoldId),
      leftFootFreePosition,
      rightFootFreePosition,
    ].nonNulls.toList();
    if (points.isEmpty) return null;

    final x = points.map((point) => point.dx).reduce((a, b) => a + b);
    final y = points.map((point) => point.dy).reduce((a, b) => a + b);
    return Offset(x / points.length, y / points.length);
  }

  bool _isCompleted(
    RouteModel? route,
    int? leftHandHoldId,
    int? rightHandHoldId,
  ) {
    if (route == null || leftHandHoldId == null || rightHandHoldId == null) {
      return false;
    }

    bool isTop(int id) {
      for (final hold in route.holds) {
        if (hold.id == id) return hold.type == HoldType.top;
      }
      return false;
    }

    return isTop(leftHandHoldId) && isTop(rightHandHoldId);
  }

  List<HoldPoint> _initialFootHolds(RouteModel route, Offset? startCenter) {
    final candidates = route.holds.where((hold) {
      if (!hold.foot || hold.type == HoldType.start) return false;
      if (startCenter == null) return true;
      return hold.y >= startCenter.dy;
    }).toList();
    if (startCenter == null) return candidates;

    candidates.sort((a, b) {
      final distanceA = (Offset(a.x, a.y) - startCenter).distance;
      final distanceB = (Offset(b.x, b.y) - startCenter).distance;
      return distanceA.compareTo(distanceB);
    });
    final maxDistance = _autoFootMaxDistance(route, startCenter);
    return candidates
        .where((hold) {
          return (Offset(hold.x, hold.y) - startCenter).distance <= maxDistance;
        })
        .take(2)
        .toList();
  }

  double _autoFootMaxDistance(RouteModel route, Offset startCenter) {
    final normalized = route.holds.every((hold) {
      return hold.x >= 0 && hold.x <= 1 && hold.y >= 0 && hold.y <= 1;
    });
    if (normalized) return 0.52;

    final farthest = route.holds.fold<double>(0, (distance, hold) {
      return math.max(
        distance,
        (Offset(hold.x, hold.y) - startCenter).distance,
      );
    });
    return farthest <= 0 ? 240 : farthest * 0.42;
  }

  Offset? _averageHolds(List<HoldPoint> holds) {
    if (holds.isEmpty) return null;
    final x = holds.map((hold) => hold.x).reduce((a, b) => a + b);
    final y = holds.map((hold) => hold.y).reduce((a, b) => a + b);
    return Offset(x / holds.length, y / holds.length);
  }

  SimulationState _withRecordedMove({
    required SimulationPoseSnapshot before,
    required SimulationState after,
    required SimulationLimb limb,
  }) {
    _lastDragUpdateAt = null;
    _lastDragUpdatePosition = null;
    final afterSnapshot = _snapshot(after);
    if (_samePose(before, afterSnapshot)) {
      return after.copyWith(redoMoveHistory: const []);
    }
    _logBodyCenterRecalculated('limbMoveCompleted');

    final move = SimulationMove(
      id: _nextMoveId++,
      movedLimb: limb,
      fromHoldId: _holdIdForLimb(before, limb),
      toHoldId: _holdIdForLimb(afterSnapshot, limb),
      fromFreePosition: _freePositionForLimb(before, limb),
      toFreePosition: _freePositionForLimb(afterSnapshot, limb),
      bodyCenterBefore: before.bodyCenter,
      bodyCenterAfter: afterSnapshot.bodyCenter,
      phaseBefore: before.phase,
      phaseAfter: afterSnapshot.phase,
      poseBefore: before,
      poseAfter: afterSnapshot,
      createdAt: DateTime.now(),
    );

    return after.copyWith(
      moveHistory: [...state.moveHistory, move],
      redoMoveHistory: const [],
    );
  }

  void _logBodyCenterRecalculated(String reason) {
    developer.log(
      'bodyCenter recalculated: reason=$reason',
      name: 'BoulderAI.Simulation',
    );
  }

  SimulationPoseSnapshot _snapshot(SimulationState value) {
    return SimulationPoseSnapshot(
      leftHandHoldId: value.leftHandHoldId,
      rightHandHoldId: value.rightHandHoldId,
      leftFootHoldId: value.leftFootHoldId,
      rightFootHoldId: value.rightFootHoldId,
      leftFootFreePosition: value.leftFootFreePosition,
      rightFootFreePosition: value.rightFootFreePosition,
      leftFootContactState: value.leftFootContactState,
      rightFootContactState: value.rightFootContactState,
      bodyCenter: value.bodyCenter,
      isCompleted: value.isCompleted,
      completionDialogShown: value.completionDialogShown,
      isUnstable: value.isUnstable,
      phase: value.phase,
    );
  }

  SimulationState _restoreSnapshot(
    SimulationPoseSnapshot snapshot, {
    required SimulationLimb selectedLimb,
    required List<SimulationMove> moveHistory,
    required List<SimulationMove> redoMoveHistory,
  }) {
    return SimulationState(
      selectedRoute: state.selectedRoute,
      leftHandHoldId: snapshot.leftHandHoldId,
      rightHandHoldId: snapshot.rightHandHoldId,
      leftFootHoldId: snapshot.leftFootHoldId,
      rightFootHoldId: snapshot.rightFootHoldId,
      leftFootFreePosition: snapshot.leftFootFreePosition,
      rightFootFreePosition: snapshot.rightFootFreePosition,
      leftFootContactState: snapshot.effectiveLeftFootContactState,
      rightFootContactState: snapshot.effectiveRightFootContactState,
      bodyCenter: snapshot.bodyCenter,
      isCompleted: snapshot.isCompleted,
      completionDialogShown: snapshot.completionDialogShown,
      isUnstable: snapshot.isUnstable,
      phase: snapshot.phase,
      calibration: state.calibration,
      isCalibrating: state.isCalibrating,
      calibrationPoints: state.calibrationPoints,
      debugOverlayEnabled: state.debugOverlayEnabled,
      selectedLimb: selectedLimb,
      dragStartScreenPosition: null,
      leftHandOrientation: state.leftHandOrientation,
      rightHandOrientation: state.rightHandOrientation,
      leftFootOrientation: state.leftFootOrientation,
      rightFootOrientation: state.rightFootOrientation,
      moveHistory: moveHistory,
      redoMoveHistory: redoMoveHistory,
    );
  }

  bool _samePose(SimulationPoseSnapshot a, SimulationPoseSnapshot b) {
    return a.leftHandHoldId == b.leftHandHoldId &&
        a.rightHandHoldId == b.rightHandHoldId &&
        a.leftFootHoldId == b.leftFootHoldId &&
        a.rightFootHoldId == b.rightFootHoldId &&
        a.leftFootFreePosition == b.leftFootFreePosition &&
        a.rightFootFreePosition == b.rightFootFreePosition &&
        a.effectiveLeftFootContactState == b.effectiveLeftFootContactState &&
        a.effectiveRightFootContactState == b.effectiveRightFootContactState &&
        a.bodyCenter == b.bodyCenter &&
        a.isCompleted == b.isCompleted &&
        a.phase == b.phase;
  }

  int? _holdIdForLimb(SimulationPoseSnapshot snapshot, SimulationLimb limb) {
    return switch (limb) {
      SimulationLimb.leftHand => snapshot.leftHandHoldId,
      SimulationLimb.rightHand => snapshot.rightHandHoldId,
      SimulationLimb.leftFoot => snapshot.leftFootHoldId,
      SimulationLimb.rightFoot => snapshot.rightFootHoldId,
    };
  }

  Offset? _freePositionForLimb(
    SimulationPoseSnapshot snapshot,
    SimulationLimb limb,
  ) {
    return switch (limb) {
      SimulationLimb.leftFoot => snapshot.leftFootFreePosition,
      SimulationLimb.rightFoot => snapshot.rightFootFreePosition,
      SimulationLimb.leftHand || SimulationLimb.rightHand => null,
    };
  }

  int _supportPointCount({
    required int? leftHandHoldId,
    required int? rightHandHoldId,
    required int? leftFootHoldId,
    required int? rightFootHoldId,
    required Offset? leftFootFreePosition,
    required Offset? rightFootFreePosition,
    required FootContactState leftFootContactState,
    required FootContactState rightFootContactState,
  }) {
    return (leftHandHoldId == null ? 0 : 1) +
        (rightHandHoldId == null ? 0 : 1) +
        (leftFootContactState == FootContactState.released ? 0 : 1) +
        (rightFootContactState == FootContactState.released ? 0 : 1);
  }
}
