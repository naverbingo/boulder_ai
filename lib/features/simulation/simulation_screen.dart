import 'dart:io';
import 'dart:math' as math;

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
import 'simulation_state.dart';
import 'stick_figure_painter.dart';

class SimulationScreen extends ConsumerWidget {
  const SimulationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final simulation = ref.watch(simulationProvider);
    final route = simulation.selectedRoute;
    final stats = route == null ? null : RouteHoldStats.fromHolds(route.holds);

    ref.listen<SimulationState>(simulationProvider, (previous, next) {
      if (!next.isCompleted || next.completionDialogShown) return;
      ref.read(simulationProvider.notifier).markCompletionDialogShown();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        _showCompletionDialog(context, ref);
      });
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
            const SizedBox(height: 8),
            const Text(
              '손과 발을 드래그해서 홀드에 붙여보세요.',
              style: TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            _SimulationCanvasCard(profile: profile, simulation: simulation),
            const SizedBox(height: 12),
            _LimbControls(selected: simulation.selectedLimb),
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
      builder: (context) => AlertDialog(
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

class _SimulationCanvasCard extends ConsumerWidget {
  const _SimulationCanvasCard({
    required this.profile,
    required this.simulation,
  });

  final UserProfile profile;
  final SimulationState simulation;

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
  });

  final UserProfile profile;
  final SimulationState simulation;
  final RouteModel route;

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
    final pose = _buildPose(route, simulation, mapper);
    final reach = _reachCircle(
      profile,
      simulation,
      simulation.selectedLimb,
      pose,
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
                ),
              ),
            if (simulation.isCalibrating ||
                simulation.calibrationPoints.isNotEmpty)
              CustomPaint(
                painter: _CalibrationPointPainter(
                  points: simulation.calibrationPoints,
                ),
              ),
            CustomPaint(
              painter: StickFigurePainter(
                shoulder: pose.shoulder,
                hip: pose.hip,
                leftHand: pose.leftHand,
                rightHand: pose.rightHand,
                leftFoot: pose.leftFoot,
                rightFoot: pose.rightFoot,
                highlightedPoint: _pointForLimb(pose, simulation.selectedLimb),
              ),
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
                debugLabel: simulation.debugOverlayEnabled
                    ? _debugLabel(hold, screenPosition)
                    : null,
                onTap: () =>
                    _tryMoveToHold(context, ref, profile, hold, pose, mapper),
              );
            }),
            if (!simulation.isCalibrating)
              ...SimulationLimb.values.map(
                (limb) => _LimbDragHandle(
                  limb: limb,
                  position: _pointForLimb(pose, limb),
                  selected: simulation.selectedLimb == limb,
                  dragging: simulation.draggingLimb == limb,
                  onPanStart: (details) {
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
                  onPanEnd: () =>
                      _finishDrag(context, ref, profile, limb, pose, mapper),
                ),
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ResetPoseButton(
                    onPressed: () =>
                        ref.read(simulationProvider.notifier).resetPose(),
                  ),
                  const SizedBox(width: 8),
                  _DebugToggle(enabled: simulation.debugOverlayEnabled),
                ],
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
    const temporaryPxPerCm = 2.0;
    final isHand = _isHandLimb(limb);
    final reachCm = isHand
        ? (profile.armSpanCm ?? 0) / 2
        : profile.legLengthCm ?? 0;
    final cmPerPixel = simulation.calibration?.cmPerPixel;
    return _ReachCircle(
      center: isHand ? pose.shoulder : pose.hip,
      radius: math.max(
        42,
        cmPerPixel == null ? reachCm * temporaryPxPerCm : reachCm / cmPerPixel,
      ),
    );
  }

  Future<void> _tryMoveToHold(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
    HoldPoint hold,
    _Pose pose,
    ImageCoordinateMapper mapper,
  ) async {
    final limb = simulation.selectedLimb;

    if (!_canLimbUseHold(limb, hold)) {
      _showMessage(
        context,
        _isHandLimb(limb) ? '손으로 사용할 수 없는 홀드입니다.' : '발로 사용할 수 없는 홀드입니다.',
      );
      return;
    }

    final target = mapper.storedToScreen(Offset(hold.x, hold.y));
    if (!_isReachable(profile, limb, pose, target)) {
      _showMessage(context, '현재 신체 정보 기준으로는 닿기 어려울 수 있습니다.');
    }

    ref.read(simulationProvider.notifier).attachLimbToHold(limb, hold);
  }

  void _finishDrag(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
    SimulationLimb limb,
    _Pose pose,
    ImageCoordinateMapper mapper,
  ) {
    final dragPosition = ref.read(simulationProvider).dragScreenPosition;
    if (dragPosition == null) {
      ref.read(simulationProvider.notifier).cancelDrag();
      return;
    }

    const snapDistance = 42.0;
    final nearest = _nearestHold(
      route.holds,
      dragPosition,
      mapper,
      maxDistance: snapDistance,
    );
    if (nearest == null) {
      _showMessage(context, '가까운 홀드가 없어 원래 위치로 돌아갑니다.');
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

    final target = mapper.storedToScreen(Offset(nearest.x, nearest.y));
    if (!_isReachable(profile, limb, pose, target)) {
      _showMessage(context, '현재 신체 정보 기준으로는 닿기 어려울 수 있습니다.');
    }

    ref.read(simulationProvider.notifier).attachLimbToHold(limb, nearest);
  }

  HoldPoint? _nearestHold(
    List<HoldPoint> holds,
    Offset dragPosition,
    ImageCoordinateMapper mapper, {
    required double maxDistance,
  }) {
    HoldPoint? nearest;
    var nearestDistance = double.infinity;
    for (final hold in holds) {
      final position = mapper.storedToScreen(Offset(hold.x, hold.y));
      final distance = (position - dragPosition).distance;
      if (distance < nearestDistance) {
        nearest = hold;
        nearestDistance = distance;
      }
    }
    if (nearestDistance > maxDistance) return null;
    return nearest;
  }

  bool _isReachable(
    UserProfile profile,
    SimulationLimb limb,
    _Pose pose,
    Offset target,
  ) {
    final reach = _reachCircle(profile, simulation, limb, pose);
    return (target - reach.center).distance <= reach.radius;
  }

  bool _canLimbUseHold(SimulationLimb limb, HoldPoint hold) {
    return _isHandLimb(limb) ? hold.hand : hold.foot;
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

  String _debugLabel(HoldPoint hold, Offset screenPosition) {
    return 'n ${hold.x.toStringAsFixed(2)}, ${hold.y.toStringAsFixed(2)}\n'
        's ${screenPosition.dx.toStringAsFixed(0)}, ${screenPosition.dy.toStringAsFixed(0)}';
  }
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
    required this.onTap,
    this.debugLabel,
  });

  final HoldPoint hold;
  final int index;
  final Offset screenPosition;
  final bool reachable;
  final bool dimmed;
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

    return Positioned(
      left: screenPosition.dx - hold.size / 2,
      top: screenPosition.dy - hold.size / 2,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: hold.size + 4,
              height: hold.size + 4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hold.markerColor.withValues(alpha: dimmed ? 0.32 : 0.78),
                shape: BoxShape.circle,
                border: Border.all(
                  color: !reachable && !dimmed
                      ? Colors.redAccent
                      : hold.color == HoldColor.white
                      ? Colors.blueGrey.shade600
                      : borderColor,
                  width: !reachable && !dimmed ? 3.6 : 3,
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
                  Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (!reachable && !dimmed)
                    const Positioned(
                      right: -2,
                      top: -2,
                      child: Icon(
                        Icons.priority_high,
                        size: 10,
                        color: Colors.redAccent,
                      ),
                    ),
                ],
              ),
            ),
            if (debugLabel != null)
              Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
          ],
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
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
  });

  final SimulationLimb limb;
  final Offset position;
  final bool selected;
  final bool dragging;
  final GestureDragStartCallback onPanStart;
  final GestureDragUpdateCallback onPanUpdate;
  final VoidCallback onPanEnd;

  @override
  Widget build(BuildContext context) {
    final color = _isHand ? Colors.lightBlueAccent : Colors.amberAccent;

    return Positioned(
      left: position.dx - 18,
      top: position.dy - 18,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: onPanStart,
        onPanUpdate: onPanUpdate,
        onPanEnd: (_) => onPanEnd(),
        onPanCancel: onPanEnd,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          width: dragging ? 42 : 36,
          height: dragging ? 42 : 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: dragging ? 0.34 : 0.18),
            shape: BoxShape.circle,
            border: Border.all(
              color: selected || dragging ? color : Colors.white70,
              width: selected || dragging ? 3 : 2,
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
              fontSize: 11,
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

class _LimbControls extends ConsumerWidget {
  const _LimbControls({required this.selected});

  final SimulationLimb selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            spacing: 8,
            runSpacing: 8,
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
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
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
  });

  final Rect imageRect;
  final Offset bodyCenter;

  @override
  void paint(Canvas canvas, Size size) {
    final rectPaint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final centerPaint = Paint()
      ..color = Colors.pinkAccent
      ..style = PaintingStyle.fill;

    canvas.drawRect(imageRect, rectPaint);
    canvas.drawCircle(bodyCenter, 6, centerPaint);
  }

  @override
  bool shouldRepaint(covariant _SimulationDebugPainter oldDelegate) {
    return imageRect != oldDelegate.imageRect ||
        bodyCenter != oldDelegate.bodyCenter;
  }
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
  });

  final Offset bodyCenter;
  final Offset shoulder;
  final Offset hip;
  final Offset leftHand;
  final Offset rightHand;
  final Offset leftFoot;
  final Offset rightFoot;
}

_Pose _buildPose(
  RouteModel route,
  SimulationState simulation,
  ImageCoordinateMapper mapper,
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

  final leftHand = simulation.draggingLimb == SimulationLimb.leftHand
      ? simulation.dragScreenPosition
      : byId(simulation.leftHandHoldId);
  final rightHand = simulation.draggingLimb == SimulationLimb.rightHand
      ? simulation.dragScreenPosition
      : byId(simulation.rightHandHoldId);
  final leftFoot = simulation.draggingLimb == SimulationLimb.leftFoot
      ? simulation.dragScreenPosition
      : byId(simulation.leftFootHoldId);
  final rightFoot = simulation.draggingLimb == SimulationLimb.rightFoot
      ? simulation.dragScreenPosition
      : byId(simulation.rightFootHoldId);

  final handPoints = [leftHand, rightHand].nonNulls.toList();
  final footPoints = [leftFoot, rightFoot].nonNulls.toList();
  final bodyCenter = _calculateBodyCenter(
    mapper: mapper,
    handPoints: handPoints,
    footPoints: footPoints,
  );

  final shoulder = bodyCenter - const Offset(0, 28);
  final hip = bodyCenter + const Offset(0, 34);

  return _Pose(
    bodyCenter: bodyCenter,
    shoulder: shoulder,
    hip: hip,
    leftHand: leftHand ?? shoulder + const Offset(-45, -8),
    rightHand: rightHand ?? shoulder + const Offset(45, -8),
    leftFoot: leftFoot ?? hip + const Offset(-34, 62),
    rightFoot: rightFoot ?? hip + const Offset(34, 62),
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
    return Offset((hand.dx + foot.dx) / 2, (hand.dy + foot.dy) / 2 + sag);
  }

  if (handPoints.isNotEmpty) {
    return _average(handPoints) + Offset(0, 88 + sag);
  }

  if (footPoints.isNotEmpty) {
    return _average(footPoints) + Offset(0, -88 + sag);
  }

  return Offset(mapper.imageRect.center.dx, mapper.imageRect.bottom - 120);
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

String _limbShortLabel(SimulationLimb limb) {
  return switch (limb) {
    SimulationLimb.leftHand => 'LH',
    SimulationLimb.rightHand => 'RH',
    SimulationLimb.leftFoot => 'LF',
    SimulationLimb.rightFoot => 'RF',
  };
}
