import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/widgets.dart';

import '../../models/hold.dart';
import '../../models/route_model.dart';
import '../../models/simulation_calibration.dart';

enum SimulationLimb { leftHand, rightHand, leftFoot, rightFoot }

class SimulationState {
  const SimulationState({
    this.selectedRoute,
    this.leftHandHoldId,
    this.rightHandHoldId,
    this.leftFootHoldId,
    this.rightFootHoldId,
    this.bodyCenter,
    this.draggingLimb,
    this.dragScreenPosition,
    this.isCompleted = false,
    this.completionDialogShown = false,
    this.calibration,
    this.isCalibrating = false,
    this.calibrationPoints = const [],
    this.debugOverlayEnabled = false,
    this.selectedLimb = SimulationLimb.leftHand,
  });

  final RouteModel? selectedRoute;
  final int? leftHandHoldId;
  final int? rightHandHoldId;
  final int? leftFootHoldId;
  final int? rightFootHoldId;
  final Offset? bodyCenter;
  final SimulationLimb? draggingLimb;
  final Offset? dragScreenPosition;
  final bool isCompleted;
  final bool completionDialogShown;
  final SimulationCalibrationModel? calibration;
  final bool isCalibrating;
  final List<Offset> calibrationPoints;
  final bool debugOverlayEnabled;
  final SimulationLimb selectedLimb;

  SimulationState copyWith({
    RouteModel? selectedRoute,
    int? leftHandHoldId,
    int? rightHandHoldId,
    int? leftFootHoldId,
    int? rightFootHoldId,
    Offset? bodyCenter,
    SimulationLimb? draggingLimb,
    Offset? dragScreenPosition,
    bool? isCompleted,
    bool? completionDialogShown,
    SimulationCalibrationModel? calibration,
    bool? isCalibrating,
    List<Offset>? calibrationPoints,
    bool? debugOverlayEnabled,
    SimulationLimb? selectedLimb,
    bool clearLeftFoot = false,
    bool clearRightFoot = false,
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
      bodyCenter: bodyCenter ?? this.bodyCenter,
      draggingLimb: clearDrag ? null : draggingLimb ?? this.draggingLimb,
      dragScreenPosition: clearDrag
          ? null
          : dragScreenPosition ?? this.dragScreenPosition,
      isCompleted: isCompleted ?? this.isCompleted,
      completionDialogShown:
          completionDialogShown ?? this.completionDialogShown,
      calibration: clearCalibration ? null : calibration ?? this.calibration,
      isCalibrating: isCalibrating ?? this.isCalibrating,
      calibrationPoints: calibrationPoints ?? this.calibrationPoints,
      debugOverlayEnabled: debugOverlayEnabled ?? this.debugOverlayEnabled,
      selectedLimb: selectedLimb ?? this.selectedLimb,
    );
  }
}

final simulationProvider =
    StateNotifierProvider<SimulationController, SimulationState>((ref) {
      return SimulationController();
    });

class SimulationController extends StateNotifier<SimulationState> {
  SimulationController() : super(const SimulationState());

  void selectRoute(RouteModel route) {
    final starts = route.holds
        .where((hold) => hold.type == HoldType.start)
        .toList();
    final leftHandHoldId = starts.isEmpty ? null : starts.first.id;
    final rightHandHoldId = starts.length > 1
        ? starts[1].id
        : starts.isEmpty
        ? null
        : starts.first.id;
    final startCenter = _averageHolds(starts);
    final footHolds = _initialFootHolds(route, startCenter);
    final leftFootHoldId = footHolds.isEmpty ? null : footHolds.first.id;
    final rightFootHoldId = footHolds.length > 1 ? footHolds[1].id : null;

    state = SimulationState(
      selectedRoute: route,
      leftHandHoldId: leftHandHoldId,
      rightHandHoldId: rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      bodyCenter: _calculateStoredBodyCenter(
        route,
        leftHandHoldId,
        rightHandHoldId,
        leftFootHoldId,
        rightFootHoldId,
      ),
      isCompleted: false,
      completionDialogShown: false,
      calibration: state.calibration,
      selectedLimb: SimulationLimb.leftHand,
    );
  }

  void selectLimb(SimulationLimb limb) {
    state = state.copyWith(selectedLimb: limb);
  }

  void moveSelectedLimbToHold(HoldPoint hold) {
    attachLimbToHold(state.selectedLimb, hold);
  }

  void attachLimbToHold(SimulationLimb limb, HoldPoint hold) {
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

    state = state.copyWith(
      leftHandHoldId: leftHandHoldId,
      rightHandHoldId: rightHandHoldId,
      leftFootHoldId: leftFootHoldId,
      rightFootHoldId: rightFootHoldId,
      bodyCenter: _calculateStoredBodyCenter(
        state.selectedRoute,
        leftHandHoldId,
        rightHandHoldId,
        leftFootHoldId,
        rightFootHoldId,
      ),
      isCompleted: _isCompleted(
        state.selectedRoute,
        leftHandHoldId,
        rightHandHoldId,
      ),
      completionDialogShown:
          _isCompleted(state.selectedRoute, leftHandHoldId, rightHandHoldId) &&
              state.isCompleted
          ? state.completionDialogShown
          : false,
      selectedLimb: limb,
      clearDrag: true,
    );
  }

  void beginDrag(SimulationLimb limb, Offset screenPosition) {
    state = state.copyWith(
      selectedLimb: limb,
      draggingLimb: limb,
      dragScreenPosition: screenPosition,
    );
  }

  void updateDrag(Offset screenPosition) {
    if (state.draggingLimb == null) return;
    state = state.copyWith(dragScreenPosition: screenPosition);
  }

  void cancelDrag() {
    state = state.copyWith(clearDrag: true);
  }

  void resetPose() {
    final route = state.selectedRoute;
    if (route == null) return;
    final debugOverlayEnabled = state.debugOverlayEnabled;
    selectRoute(route);
    state = state.copyWith(debugOverlayEnabled: debugOverlayEnabled);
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
    final candidates = route.holds
        .where((hold) => hold.foot && hold.type == HoldType.normal)
        .toList();
    if (candidates.isEmpty) {
      return route.holds
          .where((hold) => hold.foot && hold.type != HoldType.start)
          .toList();
    }
    if (startCenter == null) return candidates;

    candidates.sort((a, b) {
      final distanceA = (Offset(a.x, a.y) - startCenter).distance;
      final distanceB = (Offset(b.x, b.y) - startCenter).distance;
      return distanceA.compareTo(distanceB);
    });
    return candidates;
  }

  Offset? _averageHolds(List<HoldPoint> holds) {
    if (holds.isEmpty) return null;
    final x = holds.map((hold) => hold.x).reduce((a, b) => a + b);
    final y = holds.map((hold) => hold.y).reduce((a, b) => a + b);
    return Offset(x / holds.length, y / holds.length);
  }
}
