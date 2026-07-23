import 'dart:io';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/image_coordinate_mapper.dart';
import '../../models/hold.dart';
import '../../models/route_model.dart';
import '../../models/user_profile.dart';
import '../../viewmodels/editor_provider.dart';
import '../../viewmodels/user_profile_provider.dart';
import '../../widgets/route_stats.dart';
import 'body_info_sheet.dart';
import 'grip_stability_evaluator.dart';
import 'models/body_dimensions.dart';
import 'models/body_rig.dart';
import 'models/limb_orientation.dart';
import 'models/simulation_beta.dart';
import 'models/simulation_feasibility.dart';
import 'painters/body_rig_painter.dart';
import 'simulation_beta_provider.dart';
import 'simulation_body_solver.dart';
import 'simulation_display_settings.dart';
import 'simulation_display_settings_provider.dart';
import 'simulation_feasibility_provider.dart';
import 'simulation_motion_tuning.dart';
import 'simulation_motion_phase.dart';
import 'simulation_state.dart';
import 'simulation_tuning_provider.dart';

class SimulationScreen extends ConsumerWidget {
  const SimulationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final simulation = ref.watch(simulationProvider);
    final tuning = ref.watch(simulationTuningProvider);
    final displaySettings = ref.watch(simulationDisplaySettingsProvider);
    final route = simulation.selectedRoute;
    final stats = route == null ? null : RouteHoldStats.fromHolds(route.holds);

    ref.listen<SimulationState>(simulationProvider, (previous, next) {
      if (!next.isCompleted || next.completionDialogShown) return;
      Future<void>.delayed(
        Duration(milliseconds: tuning.stabilizationDurationMs),
        () {
          if (!context.mounted) return;
          final current = ref.read(simulationProvider);
          if (!current.isCompleted || current.completionDialogShown) return;
          ref.read(simulationProvider.notifier).markCompletionDialogShown();
          _showCompletionDialog(context, ref);
        },
      );
    });

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: const Text('시뮬레이션'),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          _BodySummaryCard(
            profile: profile,
            onEdit: () => showBodyInfoSheet(context, ref),
          ),
          const SizedBox(height: 12),
          if (!profile.hasBodyInfo)
            _MissingBodyInfoCard(onEdit: () => showBodyInfoSheet(context, ref))
          else ...[
            _RoutePickerCard(
              route: route,
              stats: stats,
              onPick: () => _showRoutePicker(context, ref),
            ),
            const SizedBox(height: 12),
            _CalibrationCard(profile: profile, simulation: simulation),
            const SizedBox(height: 12),
            _SupportStatusCard(simulation: simulation),
            const SizedBox(height: 8),
            const Text(
              '손과 발을 드래그해서 홀드에 붙여보세요.',
              style: TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            _SimulationCanvasCard(
              profile: profile,
              simulation: simulation,
              tuning: tuning,
              displaySettings: displaySettings,
            ),
            const SizedBox(height: 12),
            _LimbControls(selected: simulation.selectedLimb),
            if (kDebugMode && simulation.debugOverlayEnabled) ...[
              const SizedBox(height: 12),
              _SimulationTuningPanel(
                tuning: tuning,
                displaySettings: displaySettings,
                simulation: simulation,
              ),
            ],
            const SizedBox(height: 12),
            _MoveHistoryCard(simulation: simulation),
          ],
          const SizedBox(height: 14),
          const Text(
            '현재는 단순 시뮬레이션이며 실제 동작과 다를 수 있습니다.',
            style: TextStyle(
              color: Color(0xFF8A93A0),
              fontSize: 12,
              height: 1.35,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showRoutePicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => UncontrolledProviderScope(
        container: ProviderScope.containerOf(context),
        child: const _RoutePickerSheet(),
      ),
    );
  }

  void _showCompletionDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1E25),
            title: const Text('완등 성공!'),
            content: const Text('두 손이 TOP 홀드에 도착했습니다.'),
            actions: [
              TextButton(
                onPressed: () {
                  ref.read(simulationProvider.notifier).resetPose();
                  Navigator.of(context).pop();
                },
                child: const Text('다시 시뮬레이션'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('닫기'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BodySummaryCard extends StatelessWidget {
  const _BodySummaryCard({required this.profile, required this.onEdit});

  final UserProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final apeIndex = profile.apeIndex;

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '내 신체 정보',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(profile.hasBodyInfo ? '수정' : '입력'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricChip(label: '키', value: _cm(profile.heightCm)),
              _MetricChip(label: '팔', value: _cm(profile.armSpanCm)),
              _MetricChip(label: '다리', value: _cm(profile.legLengthCm)),
              _MetricChip(
                label: 'Ape Index',
                value: apeIndex == null
                    ? '미입력'
                    : '${apeIndex >= 0 ? '+' : ''}${apeIndex.toStringAsFixed(1)} cm',
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _cm(double? value) => value == null
      ? '미입력'
      : '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} cm';
}

class _MissingBodyInfoCard extends StatelessWidget {
  const _MissingBodyInfoCard({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '시뮬레이션을 위해 내정보 입력이 필요합니다.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '키, 팔 길이, 다리 길이를 입력하면 임시 도달 범위를 기준으로 손과 발 이동을 테스트할 수 있습니다.',
            style: TextStyle(color: Color(0xFFD5DAE3), height: 1.35),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.person_outline),
            label: const Text('마이페이지에서 입력하기'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE9EDF5),
              foregroundColor: const Color(0xFF111318),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePickerCard extends StatelessWidget {
  const _RoutePickerCard({
    required this.route,
    required this.stats,
    required this.onPick,
  });

  final RouteModel? route;
  final RouteHoldStats? stats;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final selectedRoute = route;
    final routeStats = stats;

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '도전루트 선택',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: Text(selectedRoute == null ? '선택' : '변경'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF252A32),
                  foregroundColor: const Color(0xFFE9EDF5),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (selectedRoute == null)
            const Text(
              '시뮬레이션할 도전루트를 선택해 주세요.',
              style: TextStyle(color: Color(0xFFD5DAE3)),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    selectedRoute.name.trim().isEmpty
                        ? '이름 없는 도전루트'
                        : selectedRoute.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _GradeBadge(grade: selectedRoute.grade),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetricChip(label: 'HOLD', value: '${routeStats?.total ?? 0}'),
                _MetricChip(label: 'START', value: '${routeStats?.start ?? 0}'),
                _MetricChip(label: 'TOP', value: '${routeStats?.top ?? 0}'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CalibrationCard extends ConsumerWidget {
  const _CalibrationCard({required this.profile, required this.simulation});

  final UserProfile profile;
  final SimulationState simulation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calibration = simulation.calibration;
    final pointCount = simulation.calibrationPoints.length;
    final status = calibration == null
        ? '사진 보정: 미설정'
        : '사진 보정 완료: ${calibration.boltHoleSpacingCm.toStringAsFixed(0)}cm = ${calibration.boltHolePixelDistance.toStringAsFixed(1)}px';
    final detail = calibration == null
        ? '현재는 사진 보정 전 임시 계산 중입니다.'
        : '1px = ${calibration.cmPerPixel.toStringAsFixed(3)}cm';
    final guide = simulation.isCalibrating
        ? (pointCount == 0 ? '첫 번째 볼트 구멍을 선택하세요.' : '두 번째 볼트 구멍을 선택하세요.')
        : null;

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '거리 보정',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (calibration != null)
                TextButton(
                  onPressed: () =>
                      ref.read(simulationProvider.notifier).clearCalibration(),
                  child: const Text('초기화'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '보정 기준: 볼트 간격 ${profile.boltHoleSpacingCm.toStringAsFixed(profile.boltHoleSpacingCm == profile.boltHoleSpacingCm.roundToDouble() ? 0 : 1)}cm',
            style: const TextStyle(
              color: Color(0xFFD5DAE3),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(status, style: const TextStyle(color: Color(0xFFD5DAE3))),
          const SizedBox(height: 4),
          Text(
            detail,
            style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
          ),
          if (guide != null) ...[
            const SizedBox(height: 8),
            Text(
              guide,
              style: const TextStyle(
                color: Colors.lightBlueAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: simulation.selectedRoute == null
                    ? null
                    : () => simulation.isCalibrating
                          ? ref
                                .read(simulationProvider.notifier)
                                .cancelCalibration()
                          : ref
                                .read(simulationProvider.notifier)
                                .startCalibration(),
                icon: Icon(
                  simulation.isCalibrating ? Icons.close : Icons.straighten,
                  size: 18,
                ),
                label: Text(simulation.isCalibrating ? '보정 취소' : '사진 보정'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE9EDF5),
                  foregroundColor: const Color(0xFF111318),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SupportStatusCard extends StatelessWidget {
  const _SupportStatusCard({required this.simulation});

  final SimulationState simulation;

  @override
  Widget build(BuildContext context) {
    final supportCount = simulation.supportPointCount;
    final isStable = simulation.canStartSimulation;
    final statusLabel = switch (supportCount) {
      >= 4 => '4-point start',
      3 => '3-point start',
      _ => 'Setting start pose',
    };
    final color = switch (simulation.supportPointCount) {
      >= 4 => Colors.greenAccent,
      3 => Colors.lightBlueAccent,
      2 => Colors.orangeAccent,
      _ => Colors.redAccent,
    };

    return _DarkCard(
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Text(
            statusLabel,
            style: const TextStyle(
              color: Color(0xFFD5DAE3),
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${simulation.supportLabel} · 손 ${simulation.connectedHandCount} / 발 ${simulation.connectedFootCount}',
              style: const TextStyle(
                color: Color(0xFFD5DAE3),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            isStable ? '이동 가능' : '자세를 유지하기 어렵습니다.',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SimulationCanvasCard extends ConsumerWidget {
  const _SimulationCanvasCard({
    required this.profile,
    required this.simulation,
    required this.tuning,
    required this.displaySettings,
  });

  final UserProfile profile;
  final SimulationState simulation;
  final SimulationMotionTuning tuning;
  final SimulationDisplaySettings displaySettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = simulation.selectedRoute;

    return AspectRatio(
      aspectRatio: 0.75,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF0B0D10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF303744)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: route == null
              ? const Center(
                  child: Text(
                    '도전루트를 선택하면 벽 사진과 홀드가 표시됩니다.',
                    style: TextStyle(color: Color(0xFFD5DAE3)),
                  ),
                )
              : _SimulationMappedCanvas(
                  profile: profile,
                  simulation: simulation,
                  route: route,
                  tuning: tuning,
                  displaySettings: displaySettings,
                ),
        ),
      ),
    );
  }
}

class _SimulationMappedCanvas extends ConsumerWidget {
  const _SimulationMappedCanvas({
    required this.profile,
    required this.simulation,
    required this.route,
    required this.tuning,
    required this.displaySettings,
  });

  final UserProfile profile;
  final SimulationState simulation;
  final RouteModel route;
  final SimulationMotionTuning tuning;
  final SimulationDisplaySettings displaySettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = route.imagePath.trim();
    final file = path.isEmpty ? null : File(path);

    if (file != null && file.existsSync()) {
      return ImageCoordinateBuilder(
        imageProvider: FileImage(file),
        builder: (context, mapper) => _buildStack(context, ref, mapper),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final mapper = ImageCoordinateMapper(
          containerSize: size,
          imageSize: size,
          imageRect: Offset.zero & size,
        );
        return _buildStack(context, ref, mapper);
      },
    );
  }

  Widget _buildStack(
    BuildContext context,
    WidgetRef ref,
    ImageCoordinateMapper mapper,
  ) {
    final reachChecker = ref.watch(reachCheckerProvider);
    final pose = _buildPose(
      route,
      simulation,
      mapper,
      profile,
      tuning,
      displaySettings,
    );
    final reach = _reachCircle(
      profile,
      simulation,
      simulation.selectedLimb,
      pose,
    );
    final previewFeasibility =
        simulation.draggingLimb == null || simulation.dragScreenPosition == null
        ? null
        : _feasibilityForTarget(
            reachChecker: reachChecker,
            profile: profile,
            simulation: simulation,
            limb: simulation.draggingLimb!,
            target: simulation.dragScreenPosition!,
            targetHold: _nearestHold(
              route.holds,
              simulation.dragScreenPosition!,
              mapper,
              fallbackMaxDistance: displaySettings.holdMarkerSize + 20,
            ),
            pose: pose,
            mapper: mapper,
            lightweight: true,
          );

    return Builder(
      builder: (stackContext) {
        return Stack(
          fit: StackFit.expand,
          children: [
            _RouteBackground(imagePath: route.imagePath),
            if (simulation.isCalibrating)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapDown: (details) {
                    if (!mapper.containsScreenPoint(details.localPosition)) {
                      _showMessage(context, '사진 위의 볼트 구멍을 선택해 주세요.');
                      return;
                    }
                    ref
                        .read(simulationProvider.notifier)
                        .addCalibrationPoint(
                          details.localPosition,
                          boltHoleSpacingCm: profile.boltHoleSpacingCm,
                        );
                  },
                ),
              ),
            CustomPaint(
              painter: _ReachPainter(
                center: reach.center,
                radius: reach.radius,
              ),
            ),
            if (simulation.debugOverlayEnabled)
              CustomPaint(
                painter: _SimulationDebugPainter(
                  imageRect: mapper.imageRect,
                  bodyCenter: pose.bodyCenter,
                  shoulderCenter: pose.shoulder,
                  pelvisCenter: pose.hip,
                  centerOfGravity: pose.rig.centerOfMass,
                  supportPolygon: pose.rig.supportPolygon,
                  balanceScore: pose.rig.balanceScore,
                  reachRadius: reach.radius,
                  supportPointCount: simulation.supportPointCount,
                ),
              ),
            if (simulation.isCalibrating ||
                simulation.calibrationPoints.isNotEmpty)
              CustomPaint(
                painter: _CalibrationPointPainter(
                  points: simulation.calibrationPoints,
                ),
              ),
            _AnimatedBodyRig(
              rig: pose.rig,
              highlightedLimb: simulation.selectedLimb,
              debugEnabled: simulation.debugOverlayEnabled,
              realtimePreview: simulation.draggingLimb != null,
              tuning: tuning,
              displaySettings: displaySettings,
            ),
            ...route.holds.asMap().entries.map((entry) {
              final hold = entry.value;
              final screenPosition = mapper.storedToScreen(
                Offset(hold.x, hold.y),
              );
              final compatible = _canLimbUseHold(simulation.selectedLimb, hold);
              final reachable = _isReachable(
                profile,
                simulation.selectedLimb,
                pose,
                screenPosition,
              );

              return _SimulationHoldMarker(
                hold: hold,
                index: entry.key,
                screenPosition: screenPosition,
                reachable: compatible && reachable,
                dimmed: !compatible,
                displaySettings: displaySettings,
                boundsSize: _holdBoundsScreenSize(hold, mapper),
                debugLabel: simulation.debugOverlayEnabled
                    ? _debugLabel(hold, screenPosition)
                    : null,
                onTap: () => _tryMoveToHold(
                  context,
                  ref,
                  profile,
                  hold,
                  pose,
                  mapper,
                  reachChecker,
                ),
              );
            }),
            if (!simulation.isCalibrating)
              ...SimulationLimb.values.map(
                (limb) => _LimbDragHandle(
                  limb: limb,
                  position: _pointForLimb(pose, limb),
                  selected: simulation.selectedLimb == limb,
                  dragging: simulation.draggingLimb == limb,
                  displaySettings: displaySettings,
                  onPanStart: (details) {
                    if (!simulation.canMoveLimb(limb)) {
                      _showMessage(context, '지지점이 부족하여 이 손/발을 이동할 수 없습니다.');
                      return;
                    }
                    final local = _globalToLocal(
                      stackContext,
                      details.globalPosition,
                    );
                    ref
                        .read(simulationProvider.notifier)
                        .beginDrag(limb, local);
                  },
                  onPanUpdate: (details) {
                    final local = _globalToLocal(
                      stackContext,
                      details.globalPosition,
                    );
                    ref.read(simulationProvider.notifier).updateDrag(local);
                  },
                  onPanEnd: () => _finishDrag(
                    context,
                    ref,
                    profile,
                    limb,
                    pose,
                    mapper,
                    reachChecker,
                  ),
                ),
              ),
            if (simulation.draggingLimb != null &&
                simulation.dragScreenPosition != null)
              _DragPreviewMarker(
                position: simulation.dragScreenPosition!,
                result: previewFeasibility,
              ),
            if (previewFeasibility != null)
              _FeasibilityPreviewLabel(
                position: simulation.dragScreenPosition!,
                result: previewFeasibility,
              ),
            if (simulation.isCalibrating)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    if (!mapper.containsScreenPoint(details.localPosition)) {
                      _showMessage(context, '사진 위의 볼트 구멍을 선택해 주세요.');
                      return;
                    }
                    ref
                        .read(simulationProvider.notifier)
                        .addCalibrationPoint(
                          details.localPosition,
                          boltHoleSpacingCm: profile.boltHoleSpacingCm,
                        );
                  },
                ),
              ),
            if (simulation.isCompleted)
              const Positioned(left: 10, top: 10, child: _CompletionBadge()),
            Positioned(
              top: 10,
              right: 10,
              child: _SimulationToolbar(
                simulation: simulation,
                onUndo: () => ref.read(simulationProvider.notifier).undoMove(),
                onRedo: () => ref.read(simulationProvider.notifier).redoMove(),
                onReset: () =>
                    ref.read(simulationProvider.notifier).resetPose(),
                onSaveBeta: simulation.moveHistory.isEmpty
                    ? null
                    : () => _showSaveBetaSheet(context, ref, profile),
                onShowBetas: () => _showSavedBetasSheet(context, ref),
              ),
            ),
            if (kDebugMode && simulation.debugOverlayEnabled)
              Positioned(
                left: 10,
                bottom: 10,
                child: _DebugMetricsOverlay(
                  pose: pose,
                  simulation: simulation,
                  selectedReach: reach,
                  selectedDistance:
                      (_pointForLimb(pose, simulation.selectedLimb) -
                              _rootForLimb(pose.rig, simulation.selectedLimb))
                          .distance,
                  feasibility: previewFeasibility,
                ),
              ),
          ],
        );
      },
    );
  }

  _ReachCircle _reachCircle(
    UserProfile profile,
    SimulationState simulation,
    SimulationLimb limb,
    _Pose pose,
  ) {
    // TODO: 실제 벽 스케일, 카메라 왜곡, 벽 기울기를 반영한 cm <-> px 변환으로 교체한다.
    final center = _rootForLimb(pose.rig, limb);
    final radius = math.max(
      42.0,
      _reachForLimb(pose.physicalDimensions, limb) *
          displaySettings.physicalReachScale,
    );
    return _ReachCircle(center: center, radius: radius);
  }

  Future<void> _tryMoveToHold(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
    HoldPoint hold,
    _Pose pose,
    ImageCoordinateMapper mapper,
    ReachChecker reachChecker,
  ) async {
    final limb = simulation.selectedLimb;

    if (!simulation.canMoveLimb(limb)) {
      _showMessage(context, '지지점이 부족하여 이 손/발을 이동할 수 없습니다.');
      return;
    }

    if (!_canLimbUseHold(limb, hold)) {
      _showMessage(
        context,
        _isHandLimb(limb) ? '손으로 사용할 수 없는 홀드입니다.' : '발로 사용할 수 없는 홀드입니다.',
      );
      return;
    }
    if (!_canMatchLimb(limb, hold)) {
      _showMessage(context, '이 홀드는 양손 매치가 허용되지 않습니다.');
      return;
    }

    final target = mapper.storedToScreen(Offset(hold.x, hold.y));
    final feasibility = _feasibilityForTarget(
      reachChecker: reachChecker,
      profile: profile,
      simulation: simulation,
      limb: limb,
      target: target,
      targetHold: hold,
      pose: pose,
      mapper: mapper,
    );
    final reachable = feasibility.isAllowed;
    _logSimulationEvent('hold_move_attempt', {
      'route': route.name,
      'limb': limb.name,
      'targetHold': hold.id,
      'allowed': reachable,
      'reachStatus': feasibility.status.name,
      'reachRatio': feasibility.ratio,
      'support': simulation.supportPointCount,
      'stability': pose.rig.balanceStatus.name,
      'cmPerPixel': simulation.calibration?.cmPerPixel,
      'completed': simulation.isCompleted,
      'hasBodyInfo': profile.hasBodyInfo,
    });
    if (!feasibility.isAllowed) {
      _showMessage(context, feasibility.message);
      return;
    }
    final grip = _evaluateGripStability(
      limb: limb,
      hold: hold,
      pose: pose,
      reach: feasibility,
    );
    if (!grip.isStable) {
      _showMessage(context, grip.message);
      return;
    }

    ref.read(simulationProvider.notifier).attachLimbToHold(limb, hold);
    _showReachResult(context, feasibility);
    if (grip.status == GripStabilityStatus.marginal) {
      _showMessage(context, grip.message);
    }
  }

  void _finishDrag(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
    SimulationLimb limb,
    _Pose pose,
    ImageCoordinateMapper mapper,
    ReachChecker reachChecker,
  ) {
    final dragPosition = ref.read(simulationProvider).dragScreenPosition;
    if (dragPosition == null) {
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }
    if (!simulation.canMoveLimb(limb)) {
      _showMessage(context, '지지점이 부족하여 이 손/발을 이동할 수 없습니다.');
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    final nearest = _nearestHold(
      route.holds,
      dragPosition,
      mapper,
      fallbackMaxDistance: displaySettings.holdMarkerSize + 20,
    );
    if (nearest == null) {
      final feasibility = _feasibilityForTarget(
        reachChecker: reachChecker,
        profile: profile,
        simulation: simulation,
        limb: limb,
        target: dragPosition,
        targetHold: null,
        pose: pose,
        mapper: mapper,
      );
      if (!_isHandLimb(limb) && feasibility.isAllowed) {
        _logSimulationEvent('foot_free_move', {
          'route': route.name,
          'limb': limb.name,
          'reachStatus': feasibility.status.name,
          'reachRatio': feasibility.ratio,
          'support': simulation.supportPointCount,
          'stability': pose.rig.balanceStatus.name,
          'cmPerPixel': simulation.calibration?.cmPerPixel,
          'completed': simulation.isCompleted,
          'hasBodyInfo': profile.hasBodyInfo,
        });
        ref
            .read(simulationProvider.notifier)
            .setFootFreePosition(limb, dragPosition);
        _showReachResult(context, feasibility);
        return;
      }
      _showMessage(
        context,
        !feasibility.isAllowed
            ? feasibility.message
            : '가까운 홀드가 없어 원래 위치로 돌아갑니다.',
      );
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    if (!_canLimbUseHold(limb, nearest)) {
      _showMessage(
        context,
        _isHandLimb(limb) ? '손으로 사용할 수 없는 홀드입니다.' : '발로 사용할 수 없는 홀드입니다.',
      );
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    if (!_canMatchLimb(limb, nearest)) {
      _showMessage(context, '이 홀드는 양손 매치가 허용되지 않습니다.');
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    final target = mapper.storedToScreen(Offset(nearest.x, nearest.y));
    final feasibility = _feasibilityForTarget(
      reachChecker: reachChecker,
      profile: profile,
      simulation: simulation,
      limb: limb,
      target: target,
      targetHold: nearest,
      pose: pose,
      mapper: mapper,
    );
    final reachable = feasibility.isAllowed;
    _logSimulationEvent('drag_hold_move_attempt', {
      'route': route.name,
      'limb': limb.name,
      'targetHold': nearest.id,
      'allowed': reachable,
      'reachStatus': feasibility.status.name,
      'reachRatio': feasibility.ratio,
      'support': simulation.supportPointCount,
      'stability': pose.rig.balanceStatus.name,
      'cmPerPixel': simulation.calibration?.cmPerPixel,
      'completed': simulation.isCompleted,
      'hasBodyInfo': profile.hasBodyInfo,
    });
    if (!feasibility.isAllowed) {
      _showMessage(context, feasibility.message);
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }
    final grip = _evaluateGripStability(
      limb: limb,
      hold: nearest,
      pose: pose,
      reach: feasibility,
    );
    _logSimulationEvent('grip_stability', {
      'route': route.name,
      'limb': limb.name,
      'targetHold': nearest.id,
      'gripStatus': grip.status.name,
      'gripScore': grip.score,
      'support': pose.rig.supportPolygon.length,
      'stability': pose.rig.balanceStatus.name,
    });
    if (!grip.isStable) {
      _showMessage(context, grip.message);
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    ref.read(simulationProvider.notifier).attachLimbToHold(limb, nearest);
    _showReachResult(context, feasibility);
    if (grip.status == GripStabilityStatus.marginal) {
      _showMessage(context, grip.message);
    }
  }

  GripStabilityResult _evaluateGripStability({
    required SimulationLimb limb,
    required HoldPoint hold,
    required _Pose pose,
    required ReachCheckResult reach,
  }) {
    return const GripStabilityEvaluator().evaluate(
      GripStabilityEvaluatorInput(
        pose: pose.rig,
        movingLimb: _rigLimbForSimulation(limb),
        targetHold: hold,
        wallAngle: 0,
        bodyProfile: pose.renderDimensions,
        centerOfMass: pose.rig.centerOfMass,
        supportLimbs: pose.rig.supportPolygon,
        reachCheckResult: reach,
      ),
    );
  }

  HoldPoint? _nearestHold(
    List<HoldPoint> holds,
    Offset dragPosition,
    ImageCoordinateMapper mapper, {
    required double fallbackMaxDistance,
  }) {
    HoldPoint? nearest;
    var nearestDistance = double.infinity;
    for (final hold in holds) {
      final position = mapper.storedToScreen(Offset(hold.x, hold.y));
      final distance =
          (position - dragPosition).distance -
          _holdSnapRadius(hold, mapper, fallbackMaxDistance);
      if (distance < nearestDistance) {
        nearest = hold;
        nearestDistance = distance;
      }
    }
    if (nearestDistance > 0) return null;
    return nearest;
  }

  bool _isReachable(
    UserProfile profile,
    SimulationLimb limb,
    _Pose pose,
    Offset target,
  ) {
    final isHand = _isHandLimb(limb);
    final root = _rootForLimb(pose.rig, limb);
    final ratio =
        (target - root).distance / _reachForLimb(pose.physicalDimensions, limb);
    return ratio <= (isHand ? 1.15 : 1.10);
  }

  ReachCheckResult _feasibilityForTarget({
    required ReachChecker reachChecker,
    required UserProfile profile,
    required SimulationState simulation,
    required SimulationLimb limb,
    required Offset target,
    required HoldPoint? targetHold,
    required _Pose pose,
    required ImageCoordinateMapper mapper,
    bool lightweight = false,
  }) {
    return reachChecker.check(
      limb: limb,
      target: target,
      rig: pose.rig,
      dimensions: pose.physicalDimensions,
    );
  }

  bool _canLimbUseHold(SimulationLimb limb, HoldPoint hold) {
    return _isHandLimb(limb) ? hold.hand : hold.foot;
  }

  bool _canMatchLimb(SimulationLimb limb, HoldPoint hold) {
    if (_isHandLimb(limb)) {
      if (hold.type == HoldType.top) return true;
      final otherHandHoldId = limb == SimulationLimb.leftHand
          ? simulation.rightHandHoldId
          : simulation.leftHandHoldId;
      if (otherHandHoldId != hold.id) return true;
      return hold.allowHandMatch;
    }

    final otherFootHoldId = limb == SimulationLimb.leftFoot
        ? simulation.rightFootHoldId
        : simulation.leftFootHoldId;
    if (otherFootHoldId != hold.id) return true;
    return hold.allowFootMatch;
  }

  bool _isHandLimb(SimulationLimb limb) {
    return limb == SimulationLimb.leftHand || limb == SimulationLimb.rightHand;
  }

  Offset _globalToLocal(BuildContext context, Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox;
    return box.globalToLocal(globalPosition);
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showReachResult(BuildContext context, ReachCheckResult result) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${result.message} · ${(result.ratio * 100).round()}%'),
      ),
    );
  }

  void _showSaveBetaSheet(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UncontrolledProviderScope(
        container: ProviderScope.containerOf(context),
        child: _SaveBetaSheet(
          route: route,
          simulation: ref.read(simulationProvider),
          profile: profile,
        ),
      ),
    );
  }

  void _showSavedBetasSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UncontrolledProviderScope(
        container: ProviderScope.containerOf(context),
        child: _SavedBetasSheet(route: route),
      ),
    );
  }

  void _logSimulationEvent(String event, Map<String, Object?> data) {
    if (!kDebugMode) return;
    developer.log(
      jsonEncode({'event': event, ...data}),
      name: 'BoulderAI.Simulation',
    );
  }

  String _debugLabel(HoldPoint hold, Offset screenPosition) {
    return 'n ${hold.x.toStringAsFixed(2)}, ${hold.y.toStringAsFixed(2)}\n'
        's ${screenPosition.dx.toStringAsFixed(0)}, ${screenPosition.dy.toStringAsFixed(0)}';
  }
}

Size _holdBoundsScreenSize(HoldPoint hold, ImageCoordinateMapper mapper) {
  if (ImageCoordinateMapper.isNormalized(Offset(hold.x, hold.y))) {
    return Size(
      (hold.effectiveNormalizedWidth * mapper.imageRect.width).clamp(8, 220),
      (hold.effectiveNormalizedHeight * mapper.imageRect.height).clamp(8, 220),
    );
  }
  final fallback = HoldPoint.normalizeSize(hold.size);
  return Size(fallback, fallback);
}

double _holdSnapRadius(
  HoldPoint hold,
  ImageCoordinateMapper mapper,
  double fallbackMaxDistance,
) {
  final bounds = _holdBoundsScreenSize(hold, mapper);
  final halfDiagonal =
      math.sqrt(bounds.width * bounds.width + bounds.height * bounds.height) /
      2;
  return math.max(fallbackMaxDistance, halfDiagonal + 10);
}

class _RouteBackground extends StatelessWidget {
  const _RouteBackground({required this.imagePath});

  final String imagePath;

  @override
  Widget build(BuildContext context) {
    final path = imagePath.trim();
    if (path.isNotEmpty && File(path).existsSync()) {
      return Image.file(File(path), fit: BoxFit.contain);
    }

    return const ColoredBox(
      color: Color(0xFF0B0D10),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF4B5563),
          size: 44,
        ),
      ),
    );
  }
}

class _SimulationHoldMarker extends StatelessWidget {
  const _SimulationHoldMarker({
    required this.hold,
    required this.index,
    required this.screenPosition,
    required this.reachable,
    required this.dimmed,
    required this.displaySettings,
    required this.boundsSize,
    required this.onTap,
    this.debugLabel,
  });

  final HoldPoint hold;
  final int index;
  final Offset screenPosition;
  final bool reachable;
  final bool dimmed;
  final SimulationDisplaySettings displaySettings;
  final Size boundsSize;
  final VoidCallback onTap;
  final String? debugLabel;

  @override
  Widget build(BuildContext context) {
    final borderColor = switch (hold.type) {
      HoldType.start => Colors.greenAccent,
      HoldType.top => Colors.redAccent,
      HoldType.normal =>
        hold.color == HoldColor.black ? Colors.white : const Color(0xFFE9EDF5),
    };
    final label = switch (hold.type) {
      HoldType.start => 'S',
      HoldType.top => 'T',
      HoldType.normal => '${index + 1}',
    };
    final textColor = hold.color == HoldColor.white
        ? Colors.black87
        : Colors.white;

    final markerSize = displaySettings.holdMarkerSize;
    final labelVisible =
        displaySettings.holdNumberVisible || hold.type != HoldType.normal;

    final showBounds =
        boundsSize.width > markerSize || boundsSize.height > markerSize;
    final visualWidth = math.max(markerSize, boundsSize.width);
    final visualHeight =
        math.max(markerSize, boundsSize.height) + (debugLabel == null ? 0 : 28);

    return Positioned(
      left: screenPosition.dx - visualWidth / 2,
      top: screenPosition.dy - visualHeight / 2,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: visualWidth,
          height: visualHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (showBounds)
                Transform.rotate(
                  angle: hold.rotationDegree * math.pi / 180,
                  child: Container(
                    width: boundsSize.width,
                    height: boundsSize.height,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.38),
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              Container(
                width: markerSize,
                height: markerSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hold.markerColor.withValues(
                    alpha: dimmed ? 0.32 : 0.78,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: !reachable && !dimmed
                        ? Colors.redAccent
                        : hold.color == HoldColor.white
                        ? Colors.blueGrey.shade600
                        : borderColor,
                    width: !reachable && !dimmed ? 2.4 : 1.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 9,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (labelVisible)
                      Text(
                        label,
                        style: TextStyle(
                          color: textColor,
                          fontSize: displaySettings.holdNumberSize,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    if (!reachable && !dimmed)
                      const Positioned(
                        right: -2,
                        top: -2,
                        child: Icon(
                          Icons.priority_high,
                          size: 8,
                          color: Colors.redAccent,
                        ),
                      ),
                  ],
                ),
              ),
              if (debugLabel != null)
                Positioned(
                  top: visualHeight / 2 + markerSize / 2 - 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    color: Colors.black.withValues(alpha: 0.62),
                    child: Text(
                      debugLabel!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LimbDragHandle extends StatelessWidget {
  const _LimbDragHandle({
    required this.limb,
    required this.position,
    required this.selected,
    required this.dragging,
    required this.displaySettings,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
  });

  final SimulationLimb limb;
  final Offset position;
  final bool selected;
  final bool dragging;
  final SimulationDisplaySettings displaySettings;
  final GestureDragStartCallback onPanStart;
  final GestureDragUpdateCallback onPanUpdate;
  final VoidCallback onPanEnd;

  @override
  Widget build(BuildContext context) {
    final color = _isHand ? Colors.lightBlueAccent : Colors.amberAccent;
    final size = displaySettings.limbControlSize + (dragging ? 4 : 0);
    final labelSize = (displaySettings.handFootMarkerSize * 0.78).clamp(
      7.0,
      12.0,
    );

    return Positioned(
      left: position.dx - size / 2,
      top: position.dy - size / 2,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: onPanStart,
        onPanUpdate: onPanUpdate,
        onPanEnd: (_) => onPanEnd(),
        onPanCancel: onPanEnd,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: dragging ? 0.34 : 0.18),
            shape: BoxShape.circle,
            border: Border.all(
              color: selected || dragging ? color : Colors.white70,
              width: selected || dragging ? 2.2 : 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: dragging ? 14 : 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Text(
            _limbShortLabel(limb),
            style: TextStyle(
              color: color,
              fontSize: labelSize,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  bool get _isHand =>
      limb == SimulationLimb.leftHand || limb == SimulationLimb.rightHand;
}

class _DragPreviewMarker extends StatelessWidget {
  const _DragPreviewMarker({required this.position, required this.result});

  final Offset position;
  final ReachCheckResult? result;

  @override
  Widget build(BuildContext context) {
    final color = _feasibilityColor(result);
    return Positioned(
      left: position.dx - 16,
      top: position.dy - 16,
      child: IgnorePointer(
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.20),
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 3),
          ),
        ),
      ),
    );
  }
}

class _FeasibilityPreviewLabel extends StatelessWidget {
  const _FeasibilityPreviewLabel({
    required this.position,
    required this.result,
  });

  final Offset position;
  final ReachCheckResult result;

  @override
  Widget build(BuildContext context) {
    final color = _feasibilityColor(result);
    return Positioned(
      left: position.dx + 18,
      top: position.dy - 18,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xDD111318),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.86)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_feasibilityIcon(result), size: 13, color: color),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    result.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE9EDF5),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBodyRig extends StatefulWidget {
  const _AnimatedBodyRig({
    required this.rig,
    required this.highlightedLimb,
    required this.debugEnabled,
    required this.realtimePreview,
    required this.tuning,
    required this.displaySettings,
  });

  final BodyRig rig;
  final SimulationLimb highlightedLimb;
  final bool debugEnabled;
  final bool realtimePreview;
  final SimulationMotionTuning tuning;
  final SimulationDisplaySettings displaySettings;

  @override
  State<_AnimatedBodyRig> createState() => _AnimatedBodyRigState();
}

class _AnimatedBodyRigState extends State<_AnimatedBodyRig>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late BodyRig _fromRig;
  late BodyRig _toRig;

  @override
  void initState() {
    super.initState();
    _fromRig = widget.rig;
    _toRig = widget.rig;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds:
            widget.tuning.limbMoveDurationMs +
            widget.tuning.stabilizationDurationMs,
      ),
    )..value = 1;
  }

  @override
  void didUpdateWidget(covariant _AnimatedBodyRig oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sameRig(_toRig, widget.rig)) return;
    _controller.duration = Duration(
      milliseconds: widget.realtimePreview
          ? 90
          : widget.tuning.limbMoveDurationMs +
                widget.tuning.stabilizationDurationMs,
    );
    _fromRig = BodyRig.lerp(
      _fromRig,
      _toRig,
      Curves.easeInOutCubic.transform(_controller.value),
    );
    _toRig = widget.rig;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: BodyRigPainter(
            rig: _stagedRig(_controller.value),
            highlightedLimb: widget.highlightedLimb,
            debugEnabled: widget.debugEnabled,
            settings: widget.displaySettings,
          ),
        );
      },
    );
  }

  BodyRig _stagedRig(double rawT) {
    final activeT = _phaseT(rawT, 0.12, 0.72, Curves.easeInOut);
    final stabilizeT = _phaseT(rawT, 0.62, 1.0, Curves.easeInOut);
    final torsoT = rawT < 0.15
        ? 0.0
        : (activeT * 0.72 + stabilizeT * 0.28).clamp(0.0, 1.0).toDouble();
    final jointT = math.max(activeT, torsoT * 0.75);
    final base = BodyRig.lerp(_fromRig, _toRig, torsoT);

    Offset point(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;

    return switch (widget.highlightedLimb) {
      SimulationLimb.leftHand => base.copyWith(
        leftElbow: point(_fromRig.leftElbow, _toRig.leftElbow, jointT),
        leftHand: point(_fromRig.leftHand, _toRig.leftHand, activeT),
      ),
      SimulationLimb.rightHand => base.copyWith(
        rightElbow: point(_fromRig.rightElbow, _toRig.rightElbow, jointT),
        rightHand: point(_fromRig.rightHand, _toRig.rightHand, activeT),
      ),
      SimulationLimb.leftFoot => base.copyWith(
        leftKnee: point(_fromRig.leftKnee, _toRig.leftKnee, jointT),
        leftFoot: point(_fromRig.leftFoot, _toRig.leftFoot, activeT),
      ),
      SimulationLimb.rightFoot => base.copyWith(
        rightKnee: point(_fromRig.rightKnee, _toRig.rightKnee, jointT),
        rightFoot: point(_fromRig.rightFoot, _toRig.rightFoot, activeT),
      ),
    };
  }

  double _phaseT(double t, double start, double end, Curve curve) {
    if (t <= start) return 0;
    if (t >= end) return 1;
    return curve.transform((t - start) / (end - start));
  }

  bool _sameRig(BodyRig a, BodyRig b) {
    return a.leftHand == b.leftHand &&
        a.rightHand == b.rightHand &&
        a.leftFoot == b.leftFoot &&
        a.rightFoot == b.rightFoot &&
        a.shoulderCenter == b.shoulderCenter &&
        a.pelvisCenter == b.pelvisCenter &&
        a.centerOfMass == b.centerOfMass &&
        a.balanceScore == b.balanceScore &&
        a.smearStability == b.smearStability;
  }
}

class _SimulationToolbar extends StatelessWidget {
  const _SimulationToolbar({
    required this.simulation,
    required this.onUndo,
    required this.onRedo,
    required this.onReset,
    required this.onSaveBeta,
    required this.onShowBetas,
  });

  final SimulationState simulation;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onReset;
  final VoidCallback? onSaveBeta;
  final VoidCallback onShowBetas;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xDD151920),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x553A414C)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolbarIconButton(
              tooltip: 'Undo move',
              icon: Icons.undo,
              onPressed: simulation.canUndoMove ? onUndo : null,
            ),
            _ToolbarIconButton(
              tooltip: 'Redo move',
              icon: Icons.redo,
              onPressed: simulation.canRedoMove ? onRedo : null,
            ),
            _ToolbarIconButton(
              tooltip: 'Reset pose',
              icon: Icons.restart_alt,
              onPressed: simulation.selectedRoute == null ? null : onReset,
            ),
            _ToolbarIconButton(
              tooltip: '베타 저장',
              icon: Icons.bookmark_add_outlined,
              onPressed: onSaveBeta,
            ),
            _ToolbarIconButton(
              tooltip: '저장된 베타',
              icon: Icons.folder_open_outlined,
              onPressed: simulation.selectedRoute == null ? null : onShowBetas,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '${simulation.moveCount}회',
                style: const TextStyle(
                  color: Color(0xFFE9EDF5),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            _DebugToggle(enabled: simulation.debugOverlayEnabled),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        color: const Color(0xFFE9EDF5),
        disabledColor: const Color(0xFF5B6470),
      ),
    );
  }
}

class _DebugMetricsOverlay extends StatelessWidget {
  const _DebugMetricsOverlay({
    required this.pose,
    required this.simulation,
    required this.selectedReach,
    required this.selectedDistance,
    required this.feasibility,
  });

  final _Pose pose;
  final SimulationState simulation;
  final _ReachCircle selectedReach;
  final double selectedDistance;
  final ReachCheckResult? feasibility;

  @override
  Widget build(BuildContext context) {
    final rig = pose.rig;
    final textStyle = const TextStyle(
      color: Color(0xFFE9EDF5),
      fontSize: 10,
      height: 1.25,
      fontWeight: FontWeight.w700,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xDD111318),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x663A414C)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: DefaultTextStyle(
          style: textStyle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const _FrameTimingText(),
              Text('body ${_offsetLabel(pose.bodyCenter)}'),
              Text('shoulder ${_offsetLabel(rig.shoulderCenter)}'),
              Text('pelvis ${_offsetLabel(rig.pelvisCenter)}'),
              Text('COM ${_offsetLabel(rig.centerOfMass)}'),
              Text('support ${simulation.supportPointCount}'),
              Text('polygon ${rig.supportPolygon.length} pts'),
              Text('balance ${rig.balanceScore.toStringAsFixed(0)} / 100'),
              Text('smear ${rig.smearStability.toStringAsFixed(0)} / 100'),
              Text('stability ${rig.balanceStatus.name}'),
              Text('limb ${simulation.selectedLimb.name}'),
              Text(
                'distance ${selectedDistance.toStringAsFixed(1)} / '
                '${selectedReach.radius.toStringAsFixed(1)}',
              ),
              Text(
                'torso ${(rig.torsoAngle * 180 / math.pi).toStringAsFixed(1)}',
              ),
              Text(
                'pelvis ${(rig.pelvisAngle * 180 / math.pi).toStringAsFixed(1)}',
              ),
              Text(
                'arm ${_segmentLabel(rig.rightShoulder, rig.rightElbow, pose.renderDimensions.upperArmLength)} '
                '${_segmentLabel(rig.rightElbow, rig.rightHand, pose.renderDimensions.forearmLength)}',
              ),
              Text(
                'leg ${_segmentLabel(rig.rightHip, rig.rightKnee, pose.renderDimensions.thighLength)} '
                '${_segmentLabel(rig.rightKnee, rig.rightFoot, pose.renderDimensions.shinLength)}',
              ),
              Text(
                'torso ${_segmentLabel(rig.shoulderCenter, rig.pelvisCenter, pose.renderDimensions.torsoLength)}',
              ),
              if (feasibility != null) ...[
                Text(
                  'reach ${feasibility!.status.name} '
                  '${feasibility!.ratio.toStringAsFixed(2)}',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _offsetLabel(Offset value) {
    return '${value.dx.toStringAsFixed(0)},${value.dy.toStringAsFixed(0)}';
  }

  static String _segmentLabel(Offset a, Offset b, double reference) {
    return '${(a - b).distance.toStringAsFixed(0)}/${reference.toStringAsFixed(0)}';
  }
}

class _FrameTimingText extends StatefulWidget {
  const _FrameTimingText();

  @override
  State<_FrameTimingText> createState() => _FrameTimingTextState();
}

class _FrameTimingTextState extends State<_FrameTimingText> {
  double? _frameMs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (timings.isEmpty || !mounted) return;
    final averageMicros =
        timings
            .map((timing) => timing.totalSpan.inMicroseconds)
            .reduce((a, b) => a + b) /
        timings.length;
    setState(() => _frameMs = averageMicros / 1000);
  }

  @override
  Widget build(BuildContext context) {
    final frameMs = _frameMs;
    if (frameMs == null) return const Text('fps --');
    final fps = 1000 / frameMs;
    return Text(
      'fps ${fps.toStringAsFixed(0)}  frame ${frameMs.toStringAsFixed(1)}ms',
    );
  }
}

class _SimulationTuningPanel extends ConsumerWidget {
  const _SimulationTuningPanel({
    required this.tuning,
    required this.displaySettings,
    required this.simulation,
  });

  final SimulationMotionTuning tuning;
  final SimulationDisplaySettings displaySettings;
  final SimulationState simulation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(simulationTuningProvider.notifier);
    final displayController = ref.read(
      simulationDisplaySettingsProvider.notifier,
    );

    return _DarkCard(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          iconColor: const Color(0xFFE9EDF5),
          collapsedIconColor: const Color(0xFF9AA3AF),
          title: const Text(
            'Simulation tuning',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: const Text(
            'Debug only',
            style: TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
          ),
          children: [
            _TuningSlider(
              label: 'Hand shoulder follow',
              value: tuning.handShoulderFollow,
              min: 0,
              max: 0.6,
              onChanged: (value) =>
                  controller.update(tuning.copyWith(handShoulderFollow: value)),
            ),
            _TuningSlider(
              label: 'Hand pelvis follow',
              value: tuning.handPelvisFollow,
              min: 0,
              max: 0.3,
              onChanged: (value) =>
                  controller.update(tuning.copyWith(handPelvisFollow: value)),
            ),
            _TuningSlider(
              label: 'Foot pelvis follow',
              value: tuning.footPelvisFollow,
              min: 0,
              max: 0.55,
              onChanged: (value) =>
                  controller.update(tuning.copyWith(footPelvisFollow: value)),
            ),
            _TuningSlider(
              label: 'Foot shoulder follow',
              value: tuning.footShoulderFollow,
              min: 0,
              max: 0.25,
              onChanged: (value) =>
                  controller.update(tuning.copyWith(footShoulderFollow: value)),
            ),
            _TuningSlider(
              label: 'Torso rotation',
              value: tuning.torsoRotationStrength,
              min: 0,
              max: 0.45,
              onChanged: (value) => controller.update(
                tuning.copyWith(torsoRotationStrength: value),
              ),
            ),
            _TuningSlider(
              label: 'Pelvis rotation',
              value: tuning.pelvisRotationStrength,
              min: 0,
              max: 0.45,
              onChanged: (value) => controller.update(
                tuning.copyWith(pelvisRotationStrength: value),
              ),
            ),
            _TuningSlider(
              label: 'Gravity sag',
              value: tuning.gravitySag,
              min: 0,
              max: 0.25,
              onChanged: (value) =>
                  controller.update(tuning.copyWith(gravitySag: value)),
            ),
            _TuningSlider(
              label: 'Max body translation',
              value: tuning.maxBodyTranslationRatio,
              min: 0.04,
              max: 0.32,
              onChanged: (value) => controller.update(
                tuning.copyWith(maxBodyTranslationRatio: value),
              ),
            ),
            _TuningSlider(
              label: 'Max torso rotation',
              value: tuning.maxTorsoRotationDegree,
              min: 10,
              max: 50,
              divisions: 40,
              suffix: 'deg',
              onChanged: (value) => controller.update(
                tuning.copyWith(maxTorsoRotationDegree: value),
              ),
            ),
            _TuningSlider(
              label: 'Limb move duration',
              value: tuning.limbMoveDurationMs.toDouble(),
              min: 120,
              max: 520,
              divisions: 40,
              suffix: 'ms',
              onChanged: (value) => controller.update(
                tuning.copyWith(limbMoveDurationMs: value.round()),
              ),
            ),
            _TuningSlider(
              label: 'Stabilization duration',
              value: tuning.stabilizationDurationMs.toDouble(),
              min: 120,
              max: 650,
              divisions: 53,
              suffix: 'ms',
              onChanged: (value) => controller.update(
                tuning.copyWith(stabilizationDurationMs: value.round()),
              ),
            ),
            _TuningSlider(
              label: 'Balance tolerance',
              value: tuning.balanceTolerancePx,
              min: 8,
              max: 80,
              divisions: 72,
              suffix: 'px',
              onChanged: (value) =>
                  controller.update(tuning.copyWith(balanceTolerancePx: value)),
            ),
            const Divider(color: Color(0xFF303744), height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Display settings',
                style: TextStyle(
                  color: Color(0xFFD5DAE3),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            _TuningSlider(
              label: 'Limb control size',
              value: displaySettings.limbControlSize,
              min: 24,
              max: 40,
              divisions: 16,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(limbControlSize: value),
              ),
            ),
            _TuningSlider(
              label: 'Hand/foot marker',
              value: displaySettings.handFootMarkerSize,
              min: 6,
              max: 16,
              divisions: 10,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(handFootMarkerSize: value),
              ),
            ),
            _TuningSlider(
              label: 'Joint marker',
              value: displaySettings.jointMarkerSize,
              min: 3,
              max: 10,
              divisions: 7,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(jointMarkerSize: value),
              ),
            ),
            _TuningSlider(
              label: 'Limb stroke',
              value: displaySettings.limbStrokeWidth,
              min: 1.5,
              max: 5,
              divisions: 35,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(limbStrokeWidth: value),
              ),
            ),
            _TuningSlider(
              label: 'Body render scale',
              value: displaySettings.bodyRenderScale,
              min: 0.7,
              max: 1.3,
              divisions: 60,
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(bodyRenderScale: value),
              ),
            ),
            _TuningSlider(
              label: 'Physical reach scale',
              value: displaySettings.physicalReachScale,
              min: 0.85,
              max: 1.15,
              divisions: 30,
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(physicalReachScale: value),
              ),
            ),
            _TuningSlider(
              label: 'Hold marker size',
              value: displaySettings.holdMarkerSize,
              min: 16,
              max: 34,
              divisions: 18,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(holdMarkerSize: value),
              ),
            ),
            _TuningSlider(
              label: 'Hold number size',
              value: displaySettings.holdNumberSize,
              min: 8,
              max: 14,
              divisions: 6,
              suffix: 'px',
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(holdNumberSize: value),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Hold numbers',
                style: TextStyle(color: Color(0xFFD5DAE3)),
              ),
              value: displaySettings.holdNumberVisible,
              onChanged: (value) => displayController.update(
                displaySettings.copyWith(holdNumberVisible: value),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: controller.save,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.restoreDefaults,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Defaults'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.logCurrent,
                  icon: const Icon(Icons.content_copy, size: 18),
                  label: const Text('Log values'),
                ),
                FilledButton.tonalIcon(
                  onPressed: displayController.save,
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Save display'),
                ),
                OutlinedButton.icon(
                  onPressed: displayController.restoreDefaults,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Display defaults'),
                ),
                OutlinedButton.icon(
                  onPressed: displayController.logCurrent,
                  icon: const Icon(Icons.content_copy, size: 18),
                  label: const Text('Log display'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Test poses',
                style: TextStyle(
                  color: Color(0xFFD5DAE3),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: simulation.selectedRoute == null
                      ? null
                      : () => ref.read(simulationProvider.notifier).resetPose(),
                  child: const Text('Base'),
                ),
                OutlinedButton(
                  onPressed: simulation.selectedRoute == null
                      ? null
                      : () => _applyTestPose(
                          ref,
                          simulation,
                          _DebugTestPose.rightHandReach,
                        ),
                  child: const Text('Right hand reach'),
                ),
                OutlinedButton(
                  onPressed: simulation.selectedRoute == null
                      ? null
                      : () => _applyTestPose(
                          ref,
                          simulation,
                          _DebugTestPose.leftFootFlag,
                        ),
                  child: const Text('Left foot flag'),
                ),
                OutlinedButton(
                  onPressed: simulation.selectedRoute == null
                      ? null
                      : () => _applyTestPose(
                          ref,
                          simulation,
                          _DebugTestPose.bothHandsTop,
                        ),
                  child: const Text('Both hands TOP'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TuningSlider extends StatelessWidget {
  const _TuningSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.suffix = '',
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final displayValue = suffix == 'ms' || suffix == 'deg' || suffix == 'px'
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFD5DAE3),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              suffix.isEmpty ? displayValue : '$displayValue $suffix',
              style: const TextStyle(
                color: Color(0xFF9AA3AF),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

SimulationBetaModel _createBetaFromSession({
  required RouteModel route,
  required SimulationState simulation,
  required UserProfile profile,
  required String name,
  required String description,
}) {
  final now = DateTime.now();
  final calibration = simulation.calibration;
  final moves = simulation.moveHistory;

  return SimulationBetaModel(
    id: 'beta-${now.microsecondsSinceEpoch}',
    routeId: route.id,
    name: name,
    description: description,
    moves: List.unmodifiable(moves),
    totalMoveCount: moves.length,
    isCompleted: simulation.isCompleted,
    startStateSnapshot: moves.isEmpty ? null : moves.first.poseBefore,
    endStateSnapshot: moves.isEmpty ? null : moves.last.poseAfter,
    bodyProfileSnapshot: BetaBodyProfileSnapshot.fromProfile(profile),
    calibrationSnapshot: calibration == null
        ? null
        : SimulationCalibrationSnapshot.fromCalibration(calibration),
    createdAt: now,
    updatedAt: now,
  );
}

class _SaveBetaSheet extends ConsumerStatefulWidget {
  const _SaveBetaSheet({
    required this.route,
    required this.simulation,
    required this.profile,
  });

  final RouteModel route;
  final SimulationState simulation;
  final UserProfile profile;

  @override
  ConsumerState<_SaveBetaSheet> createState() => _SaveBetaSheetState();
}

class _SaveBetaSheetState extends ConsumerState<_SaveBetaSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.simulation.isCompleted
          ? '완등 베타 ${widget.simulation.moveCount}회'
          : '진행 중 베타 ${widget.simulation.moveCount}회',
    );
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final completedText = widget.simulation.isCompleted ? '완등' : '진행 중';
    final calibrationText = widget.simulation.calibration == null
        ? '사진 보정 없음'
        : '사진 보정 완료 (${widget.simulation.calibration!.cmPerPixel.toStringAsFixed(3)} cm/px)';
    final bodyText =
        '키 ${_cmText(widget.profile.heightCm)} / 팔 ${_cmText(widget.profile.armSpanCm)} / 다리 ${_cmText(widget.profile.legLengthCm)}';
    return _BottomSheetFrame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '베타 저장',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.route.name} · ${widget.route.grade} · ${widget.simulation.moveCount}회 이동 · $completedText',
            style: const TextStyle(color: Color(0xFFD5DAE3)),
          ),
          const SizedBox(height: 14),
          Text(
            bodyText,
            style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            calibrationText,
            style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: '베타 이름'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descriptionController,
            maxLines: 3,
            decoration: const InputDecoration(labelText: '설명'),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(_saving ? '저장 중...' : '저장'),
              ),
              TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                child: const Text('닫기'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    final beta = _createBetaFromSession(
      route: widget.route,
      simulation: widget.simulation,
      profile: widget.profile,
      name: name,
      description: _descriptionController.text.trim(),
    );
    await ref
        .read(simulationBetasProvider(widget.route.id).notifier)
        .saveBeta(beta);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('베타를 저장했습니다.')));
    Navigator.of(context).pop();
  }
}

class _SavedBetasSheet extends ConsumerWidget {
  const _SavedBetasSheet({required this.route});

  final RouteModel route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final betas = ref.watch(simulationBetasProvider(route.id));
    return _BottomSheetFrame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '저장된 베타',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          betas.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text(
              '베타를 불러오지 못했습니다.\n$error',
              style: const TextStyle(color: Color(0xFFD5DAE3)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    '아직 저장된 베타가 없습니다.',
                    style: TextStyle(color: Color(0xFFD5DAE3)),
                  ),
                );
              }
              return Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return _BetaListTile(route: route, beta: items[index]);
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BetaListTile extends ConsumerStatefulWidget {
  const _BetaListTile({required this.route, required this.beta});

  final RouteModel route;
  final SimulationBetaModel beta;

  @override
  ConsumerState<_BetaListTile> createState() => _BetaListTileState();
}

class _BetaListTileState extends ConsumerState<_BetaListTile> {
  @override
  Widget build(BuildContext context) {
    final beta = widget.beta;
    final body = beta.bodyProfileSnapshot;
    final bodyLabel = body == null
        ? '신체 정보 없음'
        : '키 ${_cmText(body.heightCm)} / 팔 ${_cmText(body.armSpanCm)} / 다리 ${_cmText(body.legLengthCm)}';
    final calibrationLabel = beta.calibrationSnapshot == null
        ? '사진 보정 없음'
        : '사진 보정 완료';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    beta.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  beta.isCompleted ? '완등' : '진행 중',
                  style: TextStyle(
                    color: beta.isCompleted
                        ? Colors.greenAccent
                        : Colors.orangeAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${beta.totalMoveCount}회 이동 · ${_dateLabel(beta.updatedAt)}',
              style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              '$bodyLabel · $calibrationLabel',
              style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
            ),
            if (beta.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                beta.description,
                style: const TextStyle(color: Color(0xFFD5DAE3)),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                IconButton.filledTonal(
                  tooltip: '베타 수정',
                  onPressed: _edit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
                IconButton.filledTonal(
                  tooltip: '베타 삭제',
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1E25),
        title: const Text('베타 삭제'),
        content: const Text('이 베타 기록을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref
        .read(simulationBetasProvider(widget.route.id).notifier)
        .deleteBeta(widget.beta.id);
  }

  Future<void> _edit() async {
    final nameController = TextEditingController(text: widget.beta.name);
    final descriptionController = TextEditingController(
      text: widget.beta.description,
    );
    final updated = await showDialog<SimulationBetaModel>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1E25),
        title: const Text('베타 수정'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: '베타 이름'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: '설명'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              Navigator.of(context).pop(
                widget.beta.copyWith(
                  name: name,
                  description: descriptionController.text.trim(),
                  updatedAt: DateTime.now(),
                ),
              );
            },
            child: const Text('저장'),
          ),
        ],
      ),
    );
    nameController.dispose();
    descriptionController.dispose();
    if (updated == null) return;

    await ref
        .read(simulationBetasProvider(widget.route.id).notifier)
        .updateBeta(updated);
  }
}

class _BottomSheetFrame extends StatelessWidget {
  const _BottomSheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF151920),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            16,
            18,
            18 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: child,
        ),
      ),
    );
  }
}

String _dateLabel(DateTime value) {
  return '${value.year}.${value.month.toString().padLeft(2, '0')}.${value.day.toString().padLeft(2, '0')}';
}

String _cmText(double? value) {
  if (value == null) return '-';
  final decimals = value == value.roundToDouble() ? 0 : 1;
  return '${value.toStringAsFixed(decimals)}cm';
}

enum _DebugTestPose { rightHandReach, leftFootFlag, bothHandsTop }

void _applyTestPose(
  WidgetRef ref,
  SimulationState simulation,
  _DebugTestPose pose,
) {
  final route = simulation.selectedRoute;
  if (route == null) return;
  final controller = ref.read(simulationProvider.notifier);
  final normalHolds =
      route.holds.where((hold) => hold.type == HoldType.normal).toList()
        ..sort((a, b) => a.y.compareTo(b.y));

  switch (pose) {
    case _DebugTestPose.rightHandReach:
      if (normalHolds.isEmpty) return;
      final target = normalHolds.reduce((a, b) => a.x > b.x ? a : b);
      controller.attachLimbToHold(SimulationLimb.rightHand, target);
    case _DebugTestPose.leftFootFlag:
      controller.setFootFreePosition(
        SimulationLimb.leftFoot,
        const Offset(42, 420),
      );
    case _DebugTestPose.bothHandsTop:
      final tops = route.holds
          .where((hold) => hold.type == HoldType.top)
          .toList();
      if (tops.isEmpty) return;
      controller.attachLimbToHold(SimulationLimb.leftHand, tops.first);
      controller.attachLimbToHold(
        SimulationLimb.rightHand,
        tops.length > 1 ? tops[1] : tops.first,
      );
  }
}

class _LimbControls extends ConsumerWidget {
  const _LimbControls({required this.selected});

  final SimulationLimb selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simulation = ref.watch(simulationProvider);
    final selectedFootState = switch (selected) {
      SimulationLimb.leftFoot => simulation.leftFootContactState,
      SimulationLimb.rightFoot => simulation.rightFootContactState,
      SimulationLimb.leftHand ||
      SimulationLimb.rightHand => FootContactState.released,
    };
    final hasSelectedFootPlacement = switch (selected) {
      SimulationLimb.leftFoot || SimulationLimb.rightFoot =>
        selectedFootState != FootContactState.released,
      SimulationLimb.leftHand || SimulationLimb.rightHand => false,
    };

    return _DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '손/발 이동 테스트',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              _LimbButton(
                label: '왼손',
                limb: SimulationLimb.leftHand,
                selected: selected,
              ),
              _LimbButton(
                label: '오른손',
                limb: SimulationLimb.rightHand,
                selected: selected,
              ),
              _LimbButton(
                label: '왼발',
                limb: SimulationLimb.leftFoot,
                selected: selected,
              ),
              _LimbButton(
                label: '오른발',
                limb: SimulationLimb.rightFoot,
                selected: selected,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _OrientationChips(
            selected: simulation.orientationFor(selected),
            onChanged: (orientation) => ref
                .read(simulationProvider.notifier)
                .setLimbOrientation(selected, orientation),
          ),
          if ((selected == SimulationLimb.leftFoot ||
                  selected == SimulationLimb.rightFoot) &&
              hasSelectedFootPlacement) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton.filledTonal(
                tooltip: '발 접촉 해제',
                onPressed: () => ref
                    .read(simulationProvider.notifier)
                    .clearFootPlacement(selected),
                icon: const Icon(Icons.do_not_disturb_on_outlined, size: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoveHistoryCard extends StatelessWidget {
  const _MoveHistoryCard({required this.simulation});

  final SimulationState simulation;

  @override
  Widget build(BuildContext context) {
    final history = simulation.moveHistory;

    return _DarkCard(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          initiallyExpanded: false,
          iconColor: const Color(0xFFE9EDF5),
          collapsedIconColor: const Color(0xFF9AA3AF),
          title: Text(
            'Move log (${history.length})',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: simulation.isCompleted
              ? Text(
                  'Completed in ${simulation.moveCount} moves.',
                  style: const TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : null,
          children: [
            if (history.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'No moves yet.',
                    style: TextStyle(color: Color(0xFF9AA3AF)),
                  ),
                ),
              )
            else
              ...history.reversed.map((move) => _MoveHistoryRow(move: move)),
          ],
        ),
      ),
    );
  }
}

class _MoveHistoryRow extends StatelessWidget {
  const _MoveHistoryRow({required this.move});

  final SimulationMove move;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${move.id}.',
              style: const TextStyle(
                color: Color(0xFF9AA3AF),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${_limbLabel(move.movedLimb)} ${_targetLabel(move)}',
              style: const TextStyle(
                color: Color(0xFFD5DAE3),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LimbButton extends ConsumerWidget {
  const _LimbButton({
    required this.label,
    required this.limb,
    required this.selected,
  });

  final String label;
  final SimulationLimb limb;
  final SimulationLimb selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelected = limb == selected;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => ref.read(simulationProvider.notifier).selectLimb(limb),
      selectedColor: const Color(0xFFE9EDF5),
      backgroundColor: const Color(0xFF252A32),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
    );
  }
}

class _OrientationChips extends StatelessWidget {
  const _OrientationChips({required this.selected, required this.onChanged});

  final LimbOrientation selected;
  final ValueChanged<LimbOrientation> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: [
        _OrientationChip(
          label: 'N',
          value: LimbOrientation.neutral,
          selected: selected,
          onChanged: onChanged,
        ),
        _OrientationChip(
          label: 'In',
          value: LimbOrientation.inside,
          selected: selected,
          onChanged: onChanged,
        ),
        _OrientationChip(
          label: 'Out',
          value: LimbOrientation.outside,
          selected: selected,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _OrientationChip extends StatelessWidget {
  const _OrientationChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final LimbOrientation value;
  final LimbOrientation selected;
  final ValueChanged<LimbOrientation> onChanged;

  @override
  Widget build(BuildContext context) {
    final isSelected = value == selected;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onChanged(value),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selectedColor: const Color(0xFFE9EDF5),
      backgroundColor: const Color(0xFF252A32),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
    );
  }
}

class _RoutePickerSheet extends ConsumerWidget {
  const _RoutePickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routesAsync = ref.watch(routesProvider);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF151920),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4B5563),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                '도전루트 선택',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              routesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stackTrace) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '도전루트를 불러오지 못했습니다.\n$error',
                    style: const TextStyle(color: Color(0xFFD5DAE3)),
                  ),
                ),
                data: (routes) {
                  if (routes.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          '저장된 도전루트가 없습니다.',
                          style: TextStyle(color: Color(0xFFD5DAE3)),
                        ),
                      ),
                    );
                  }

                  return Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: routes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final route = routes[index];
                        return ListTile(
                          onTap: () {
                            ref
                                .read(simulationProvider.notifier)
                                .selectRoute(route);
                            if (kDebugMode) {
                              developer.log(
                                jsonEncode({
                                  'event': 'route_selected',
                                  'route': route.name,
                                  'holdCount': route.holds.length,
                                }),
                                name: 'BoulderAI.Simulation',
                              );
                            }
                            Navigator.of(context).pop();
                          },
                          tileColor: const Color(0xFF1A1E25),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          title: Text(
                            route.name.trim().isEmpty
                                ? '이름 없는 도전루트'
                                : route.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            '${route.grade.trim().isEmpty ? '난이도 미정' : route.grade} · HOLD ${route.holds.length}',
                            style: const TextStyle(color: Color(0xFF9AA3AF)),
                          ),
                          trailing: Icon(
                            Icons.chevron_right,
                            color: route.routeColor.materialColor,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReachPainter extends CustomPainter {
  const _ReachPainter({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.11)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, radius, fill);
    canvas.drawCircle(center, radius, stroke);
  }

  @override
  bool shouldRepaint(covariant _ReachPainter oldDelegate) {
    return center != oldDelegate.center || radius != oldDelegate.radius;
  }
}

class _SimulationDebugPainter extends CustomPainter {
  const _SimulationDebugPainter({
    required this.imageRect,
    required this.bodyCenter,
    required this.shoulderCenter,
    required this.pelvisCenter,
    required this.centerOfGravity,
    required this.supportPolygon,
    required this.balanceScore,
    required this.reachRadius,
    required this.supportPointCount,
  });

  final Rect imageRect;
  final Offset bodyCenter;
  final Offset shoulderCenter;
  final Offset pelvisCenter;
  final Offset centerOfGravity;
  final List<Offset> supportPolygon;
  final double balanceScore;
  final double reachRadius;
  final int supportPointCount;

  @override
  void paint(Canvas canvas, Size size) {
    final rectPaint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final centerPaint = Paint()
      ..color = Colors.pinkAccent
      ..style = PaintingStyle.fill;
    final shoulderPaint = Paint()
      ..color = Colors.lightBlueAccent
      ..style = PaintingStyle.fill;
    final pelvisPaint = Paint()
      ..color = Colors.amberAccent
      ..style = PaintingStyle.fill;
    final cogPaint = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.fill;
    final polygonPaint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.74)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final reachPaint = Paint()
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawRect(imageRect, rectPaint);
    canvas.drawCircle(bodyCenter, 6, centerPaint);
    canvas.drawCircle(shoulderCenter, 5, shoulderPaint);
    canvas.drawCircle(pelvisCenter, 5, pelvisPaint);
    canvas.drawCircle(centerOfGravity, 7, cogPaint);
    canvas.drawCircle(centerOfGravity, reachRadius, reachPaint);
    if (supportPolygon.length >= 3) {
      final path = Path()
        ..moveTo(supportPolygon.first.dx, supportPolygon.first.dy);
      for (final point in supportPolygon.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, polygonPaint);
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text:
            'COG ${centerOfGravity.dx.toStringAsFixed(0)},${centerOfGravity.dy.toStringAsFixed(0)}  '
            'balance ${balanceScore.toStringAsFixed(0)}  '
            'support $supportPointCount  '
            'poly ${supportPolygon.length}  '
            'reach ${reachRadius.toStringAsFixed(0)}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, imageRect.topLeft + const Offset(8, 8));
  }

  @override
  bool shouldRepaint(covariant _SimulationDebugPainter oldDelegate) {
    return imageRect != oldDelegate.imageRect ||
        bodyCenter != oldDelegate.bodyCenter ||
        shoulderCenter != oldDelegate.shoulderCenter ||
        pelvisCenter != oldDelegate.pelvisCenter ||
        centerOfGravity != oldDelegate.centerOfGravity ||
        !_sameOffsetList(supportPolygon, oldDelegate.supportPolygon) ||
        balanceScore != oldDelegate.balanceScore ||
        reachRadius != oldDelegate.reachRadius ||
        supportPointCount != oldDelegate.supportPointCount;
  }
}

bool _sameOffsetList(List<Offset> a, List<Offset> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _CalibrationPointPainter extends CustomPainter {
  const _CalibrationPointPainter({required this.points});

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final pointPaint = Paint()
      ..color = Colors.lightBlueAccent
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final linePaint = Paint()
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    if (points.length >= 2) {
      canvas.drawLine(points[0], points[1], linePaint);
    }

    for (final point in points) {
      canvas.drawCircle(point, 7, pointPaint);
      canvas.drawCircle(point, 7, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CalibrationPointPainter oldDelegate) {
    return points != oldDelegate.points;
  }
}

class _DebugToggle extends ConsumerWidget {
  const _DebugToggle({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Tooltip(
      message: '좌표 디버그',
      child: FilterChip(
        selected: enabled,
        onSelected: (_) =>
            ref.read(simulationProvider.notifier).toggleDebugOverlay(),
        label: const Text('DEBUG'),
        avatar: const Icon(Icons.bug_report_outlined, size: 16),
        selectedColor: const Color(0xFFE9EDF5),
        backgroundColor: const Color(0xDD252A32),
        labelStyle: TextStyle(
          color: enabled ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
        shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
      ),
    );
  }
}

// ignore: unused_element
class _ResetPoseButton extends StatelessWidget {
  const _ResetPoseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '초기화',
      child: IconButton.filledTonal(
        onPressed: onPressed,
        icon: const Icon(Icons.restart_alt, size: 18),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xDD252A32),
          foregroundColor: const Color(0xFFE9EDF5),
        ),
      ),
    );
  }
}

class _CompletionBadge extends StatelessWidget {
  const _CompletionBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.greenAccent.shade400.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Text(
          '완등 완료',
          style: TextStyle(
            color: Color(0xFF111318),
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _DarkCard extends StatelessWidget {
  const _DarkCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF303744)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF252A32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF3A414C)),
      ),
      child: Text(
        '$label $value',
        style: const TextStyle(
          color: Color(0xFFD5DAE3),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _GradeBadge extends StatelessWidget {
  const _GradeBadge({required this.grade});

  final String grade;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        grade.trim().isEmpty ? '난이도 미정' : grade,
        style: const TextStyle(
          color: Color(0xFF111318),
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _ReachCircle {
  const _ReachCircle({required this.center, required this.radius});

  final Offset center;
  final double radius;
}

class _Pose {
  const _Pose({
    required this.bodyCenter,
    required this.shoulder,
    required this.hip,
    required this.leftHand,
    required this.rightHand,
    required this.leftFoot,
    required this.rightFoot,
    required this.rig,
    required this.physicalDimensions,
    required this.renderDimensions,
    required this.motionPhase,
  });

  final Offset bodyCenter;
  final Offset shoulder;
  final Offset hip;
  final Offset leftHand;
  final Offset rightHand;
  final Offset leftFoot;
  final Offset rightFoot;
  final BodyRig rig;
  final BodyDimensions physicalDimensions;
  final BodyDimensions renderDimensions;
  final MotionPhase motionPhase;
}

_Pose _buildPose(
  RouteModel route,
  SimulationState simulation,
  ImageCoordinateMapper mapper,
  UserProfile profile,
  SimulationMotionTuning tuning,
  SimulationDisplaySettings displaySettings,
) {
  Offset? byId(int? id) {
    if (id == null) return null;
    for (final hold in route.holds) {
      if (hold.id == id) {
        return mapper.storedToScreen(Offset(hold.x, hold.y));
      }
    }
    return null;
  }

  final actualLeftHand = byId(simulation.leftHandHoldId);
  final actualRightHand = byId(simulation.rightHandHoldId);
  final physicalDimensions = BodyDimensions.fromProfile(
    profile,
    cmPerPixel: simulation.calibration?.cmPerPixel,
    fallbackImageExtent: math.min(
      mapper.imageRect.width,
      mapper.imageRect.height,
    ),
  );
  final renderDimensions = physicalDimensions.scaledForRender(
    displaySettings.bodyRenderScale,
  );
  final actualLeftFoot =
      simulation.leftFootContactState == FootContactState.hold
      ? byId(simulation.leftFootHoldId)
      : simulation.leftFootContactState == FootContactState.free
      ? simulation.leftFootFreePosition
      : null;
  final actualRightFoot =
      simulation.rightFootContactState == FootContactState.hold
      ? byId(simulation.rightFootHoldId)
      : simulation.rightFootContactState == FootContactState.free
      ? simulation.rightFootFreePosition
      : null;

  final actualHandPoints = [actualLeftHand, actualRightHand].nonNulls.toList();
  final actualFootPoints = [actualLeftFoot, actualRightFoot].nonNulls.toList();
  final actualBodyCenter = _calculateBodyCenter(
    mapper: mapper,
    handPoints: actualHandPoints,
    footPoints: actualFootPoints,
  );

  final dragLimb = simulation.draggingLimb;
  final dragPosition = simulation.dragScreenPosition;
  final dragProgress = _dragProgress(
    simulation.dragStartScreenPosition,
    dragPosition,
    renderDimensions,
    dragLimb,
  );
  final motionPhase = dragLimb == null
      ? MotionPhase.idle
      : motionPhaseForProgress(dragProgress);
  final phaseWeights = motionPhaseWeightsForProgress(dragProgress);
  final previewBodyCenter = dragLimb == null || dragPosition == null
      ? actualBodyCenter
      : _calculatePreviewBodyCenter(
          oldBodyCenter: actualBodyCenter,
          supportPoints: _supportPointsExcluding(
            leftHand: actualLeftHand,
            rightHand: actualRightHand,
            leftFoot: actualLeftFoot,
            rightFoot: actualRightFoot,
            excludedLimb: dragLimb,
          ),
          dragPosition: dragPosition,
          imageRect: mapper.imageRect,
        );

  final leftHand = dragLimb == SimulationLimb.leftHand
      ? dragPosition
      : actualLeftHand;
  final rightHand = dragLimb == SimulationLimb.rightHand
      ? dragPosition
      : actualRightHand;
  final leftFoot = dragLimb == SimulationLimb.leftFoot
      ? dragPosition
      : actualLeftFoot;
  final rightFoot = dragLimb == SimulationLimb.rightFoot
      ? dragPosition
      : actualRightFoot;
  final supportPoints = dragLimb == null
      ? _connectedSupportPoints(
          leftHand: leftHand,
          rightHand: rightHand,
          leftFoot: leftFoot,
          rightFoot: rightFoot,
        )
      : _supportPointsExcluding(
          leftHand: actualLeftHand,
          rightHand: actualRightHand,
          leftFoot: actualLeftFoot,
          rightFoot: actualRightFoot,
          excludedLimb: dragLimb,
        );

  final shoulder = previewBodyCenter - const Offset(0, 28);
  final hip = previewBodyCenter + const Offset(0, 34);
  final targetLeftHand = leftHand ?? shoulder + const Offset(-45, -8);
  final targetRightHand = rightHand ?? shoulder + const Offset(45, -8);
  final targetLeftFoot =
      leftFoot ??
      _hangingFootPosition(
        pelvisCenter: hip,
        dimensions: renderDimensions,
        imageRect: mapper.imageRect,
        isLeft: true,
      );
  final targetRightFoot =
      rightFoot ??
      _hangingFootPosition(
        pelvisCenter: hip,
        dimensions: renderDimensions,
        imageRect: mapper.imageRect,
        isLeft: false,
      );
  final leftFootOrientation =
      simulation.leftFootContactState == FootContactState.released &&
          dragLimb != SimulationLimb.leftFoot
      ? LimbOrientation.neutral
      : simulation.leftFootOrientation;
  final rightFootOrientation =
      simulation.rightFootContactState == FootContactState.released &&
          dragLimb != SimulationLimb.rightFoot
      ? LimbOrientation.neutral
      : simulation.rightFootOrientation;
  final actualShoulder = actualBodyCenter - const Offset(0, 28);
  final actualHip = actualBodyCenter + const Offset(0, 34);
  final anchorRig = dragLimb == null
      ? null
      : const BodyRigSolver().solve(
          input: BodyRigInput(
            leftHand: actualLeftHand ?? actualShoulder + const Offset(-45, -8),
            rightHand: actualRightHand ?? actualShoulder + const Offset(45, -8),
            leftFoot:
                actualLeftFoot ??
                _hangingFootPosition(
                  pelvisCenter: actualHip,
                  dimensions: renderDimensions,
                  imageRect: mapper.imageRect,
                  isLeft: true,
                ),
            rightFoot:
                actualRightFoot ??
                _hangingFootPosition(
                  pelvisCenter: actualHip,
                  dimensions: renderDimensions,
                  imageRect: mapper.imageRect,
                  isLeft: false,
                ),
            connectedSupportPoints: _connectedSupportPoints(
              leftHand: actualLeftHand,
              rightHand: actualRightHand,
              leftFoot: actualLeftFoot,
              rightFoot: actualRightFoot,
            ),
            imageRect: mapper.imageRect,
            leftHandOrientation: simulation.leftHandOrientation,
            rightHandOrientation: simulation.rightHandOrientation,
            leftFootOrientation: leftFootOrientation,
            rightFootOrientation: rightFootOrientation,
            tuning: tuning,
          ),
          dimensions: renderDimensions,
        );
  final rig = const BodyRigSolver().solve(
    input: BodyRigInput(
      leftHand: targetLeftHand,
      rightHand: targetRightHand,
      leftFoot: targetLeftFoot,
      rightFoot: targetRightFoot,
      connectedSupportPoints: supportPoints,
      anchorLeftHand: actualLeftHand,
      anchorRightHand: actualRightHand,
      anchorLeftFoot: actualLeftFoot,
      anchorRightFoot: actualRightFoot,
      anchorLeftFootWeight:
          simulation.leftFootContactState == FootContactState.free ? 1.1 : 1.4,
      anchorRightFootWeight:
          simulation.rightFootContactState == FootContactState.free ? 1.1 : 1.4,
      anchorShoulderCenter: anchorRig?.shoulderCenter,
      anchorPelvisCenter: anchorRig?.pelvisCenter,
      dragProgress: dragProgress,
      motionPhase: motionPhase,
      imageRect: mapper.imageRect,
      activeLimb: simulation.draggingLimb == null
          ? null
          : _rigLimbForSimulation(simulation.draggingLimb!),
      leftHandOrientation: simulation.leftHandOrientation,
      rightHandOrientation: simulation.rightHandOrientation,
      leftFootOrientation: leftFootOrientation,
      rightFootOrientation: rightFootOrientation,
      tuning: tuning,
    ),
    dimensions: renderDimensions,
  );

  return _Pose(
    bodyCenter: Offset.lerp(rig.shoulderCenter, rig.pelvisCenter, 0.5)!,
    shoulder: rig.shoulderCenter,
    hip: rig.pelvisCenter,
    leftHand: dragLimb != null && phaseWeights.contact < 1
        ? rig.leftHand
        : targetLeftHand,
    rightHand: dragLimb != null && phaseWeights.contact < 1
        ? rig.rightHand
        : targetRightHand,
    leftFoot: dragLimb != null && phaseWeights.contact < 1
        ? rig.leftFoot
        : targetLeftFoot,
    rightFoot: dragLimb != null && phaseWeights.contact < 1
        ? rig.rightFoot
        : targetRightFoot,
    rig: rig,
    physicalDimensions: physicalDimensions,
    renderDimensions: renderDimensions,
    motionPhase: motionPhase,
  );
}

Offset _calculateBodyCenter({
  required ImageCoordinateMapper mapper,
  required List<Offset> handPoints,
  required List<Offset> footPoints,
}) {
  final connectedCount = handPoints.length + footPoints.length;
  final sag = switch (connectedCount) {
    0 => 0.0,
    1 => 74.0,
    2 => 44.0,
    3 => 22.0,
    _ => 12.0,
  };

  if (handPoints.isNotEmpty && footPoints.isNotEmpty) {
    final hand = _average(handPoints);
    final foot = _average(footPoints);
    return _clampToImageRect(
      Offset(
        hand.dx * 0.45 + foot.dx * 0.55,
        hand.dy * 0.45 + foot.dy * 0.55 + sag,
      ),
      mapper.imageRect,
    );
  }

  if (handPoints.isNotEmpty) {
    return _clampToImageRect(
      _average(handPoints) + Offset(0, 88 + sag),
      mapper.imageRect,
    );
  }

  if (footPoints.isNotEmpty) {
    return _clampToImageRect(
      _average(footPoints) + Offset(0, -88 + sag),
      mapper.imageRect,
    );
  }

  return _clampToImageRect(
    Offset(mapper.imageRect.center.dx, mapper.imageRect.bottom - 120),
    mapper.imageRect,
  );
}

Offset _clampToImageRect(Offset point, Rect rect) {
  final safeRect = rect.deflate(32);
  if (safeRect.isEmpty) return point;
  return Offset(
    point.dx.clamp(safeRect.left, safeRect.right),
    point.dy.clamp(safeRect.top, safeRect.bottom),
  );
}

Offset _hangingFootPosition({
  required Offset pelvisCenter,
  required BodyDimensions dimensions,
  required Rect imageRect,
  required bool isLeft,
}) {
  final side = isLeft ? -1.0 : 1.0;
  final horizontal = dimensions.hipWidth * 0.42 * side;
  final vertical = dimensions.legReach * 0.78;
  return _clampToImageRect(
    pelvisCenter + Offset(horizontal, vertical),
    imageRect,
  );
}

Offset _average(List<Offset> points) {
  final total = points.reduce((a, b) => a + b);
  return Offset(total.dx / points.length, total.dy / points.length);
}

Offset _pointForLimb(_Pose pose, SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => pose.leftHand,
    SimulationLimb.rightHand => pose.rightHand,
    SimulationLimb.leftFoot => pose.leftFoot,
    SimulationLimb.rightFoot => pose.rightFoot,
  };
}

List<Offset> _connectedSupportPoints({
  required Offset? leftHand,
  required Offset? rightHand,
  required Offset? leftFoot,
  required Offset? rightFoot,
}) {
  return [leftHand, rightHand, leftFoot, rightFoot].nonNulls.toList();
}

List<Offset> _supportPointsExcluding({
  required Offset? leftHand,
  required Offset? rightHand,
  required Offset? leftFoot,
  required Offset? rightFoot,
  required SimulationLimb excludedLimb,
}) {
  return [
    if (excludedLimb != SimulationLimb.leftHand) leftHand,
    if (excludedLimb != SimulationLimb.rightHand) rightHand,
    if (excludedLimb != SimulationLimb.leftFoot) leftFoot,
    if (excludedLimb != SimulationLimb.rightFoot) rightFoot,
  ].nonNulls.toList();
}

Offset _calculatePreviewBodyCenter({
  required Offset oldBodyCenter,
  required List<Offset> supportPoints,
  required Offset dragPosition,
  required Rect imageRect,
}) {
  final supportCenter = supportPoints.isEmpty
      ? oldBodyCenter
      : _average(supportPoints);
  final previewTarget = Offset.lerp(supportCenter, dragPosition, 0.22)!;
  final target = Offset.lerp(oldBodyCenter, previewTarget, 0.16)!;
  final maxShift = math.min(imageRect.width, imageRect.height) * 0.13;
  final delta = target - oldBodyCenter;
  final clamped = delta.distance <= 0.0001 || delta.distance <= maxShift
      ? target
      : oldBodyCenter + delta / delta.distance * maxShift;
  return _clampToImageRect(clamped, imageRect);
}

Offset _rootForLimb(BodyRig rig, SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => rig.leftShoulder,
    SimulationLimb.rightHand => rig.rightShoulder,
    SimulationLimb.leftFoot => rig.leftHip,
    SimulationLimb.rightFoot => rig.rightHip,
  };
}

double _reachForLimb(BodyDimensions dimensions, SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand || SimulationLimb.rightHand => dimensions.armReach,
    SimulationLimb.leftFoot || SimulationLimb.rightFoot => dimensions.legReach,
  };
}

double _dragProgress(
  Offset? start,
  Offset? current,
  BodyDimensions dimensions,
  SimulationLimb? limb,
) {
  if (start == null || current == null || limb == null) return 1;
  final reference = _reachForLimb(dimensions, limb) * 0.55;
  return ((current - start).distance / math.max(1, reference))
      .clamp(0.0, 1.0)
      .toDouble();
}

BodyRigLimb _rigLimbForSimulation(SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => BodyRigLimb.leftHand,
    SimulationLimb.rightHand => BodyRigLimb.rightHand,
    SimulationLimb.leftFoot => BodyRigLimb.leftFoot,
    SimulationLimb.rightFoot => BodyRigLimb.rightFoot,
  };
}

String _limbShortLabel(SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => 'LH',
    SimulationLimb.rightHand => 'RH',
    SimulationLimb.leftFoot => 'LF',
    SimulationLimb.rightFoot => 'RF',
  };
}

String _limbLabel(SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => 'Left hand',
    SimulationLimb.rightHand => 'Right hand',
    SimulationLimb.leftFoot => 'Left foot',
    SimulationLimb.rightFoot => 'Right foot',
  };
}

Color _feasibilityColor(ReachCheckResult? result) {
  return switch (result?.status) {
    ReachCheckStatus.comfortable => Colors.greenAccent,
    ReachCheckStatus.extended => Colors.yellowAccent,
    ReachCheckStatus.difficult => Colors.orangeAccent,
    ReachCheckStatus.blocked => Colors.redAccent,
    null => Colors.blueGrey,
  };
}

IconData _feasibilityIcon(ReachCheckResult result) {
  return switch (result.status) {
    ReachCheckStatus.comfortable => Icons.check_circle_outline,
    ReachCheckStatus.extended => Icons.info_outline,
    ReachCheckStatus.difficult => Icons.warning_amber_outlined,
    ReachCheckStatus.blocked => Icons.block,
  };
}

String _targetLabel(SimulationMove move) {
  if (move.toHoldId != null) return 'to hold ${move.toHoldId}';
  if (move.toFreePosition != null) return 'to free space';
  return 'to empty state';
}
