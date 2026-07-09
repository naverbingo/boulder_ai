import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dialogs/ai_analysis_sheet.dart';
import '../dialogs/hold_edit_dialog.dart';
import '../dialogs/save_route_dialog.dart';
import '../models/gym.dart';
import '../models/hold.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../viewmodels/editor_provider.dart';
import '../viewmodels/user_profile_provider.dart';
import '../widgets/editor_action_button.dart';
import '../widgets/editor_canvas.dart';
import '../widgets/empty_editor_state.dart';
import '../widgets/route_stats.dart';
import 'routes_list_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _requiresRouteImage() => false;

  bool _showWallPhotoActionInline() => false;

  bool _showLegacyNavigationButtons() => false;

  Future<void> _openRoutesList(BuildContext context) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RoutesListScreen()));
  }

  Future<void> _saveRoute(
    BuildContext context,
    WidgetRef ref,
    EditorState editorState,
    EditorController editor,
  ) async {
    if (_requiresRouteImage() && editorState.selectedImage == null) {
      _showMessage(context, '먼저 사진을 선택해주세요.');
      return;
    }

    final data = await showSaveRouteDialog(
      context,
      initialName: editorState.editingRouteName ?? '',
      initialGym: editorState.editingGym ?? '',
      initialGymId: editorState.editingGymId,
      initialWallId: editorState.editingWallId,
      initialSectorName: editorState.editingSectorName,
      initialGrade: editorState.editingGrade ?? '',
      initialDescription: editorState.editingDescription ?? '',
      initialRouteColor: editor.defaultRouteColor(),
      holds: editorState.holds,
      gyms: ref
          .read(gymsProvider)
          .maybeWhen(data: (gyms) => gyms, orElse: () => const []),
      walls: ref
          .read(wallsProvider)
          .maybeWhen(data: (walls) => walls, orElse: () => const []),
    );
    if (data == null || !context.mounted) return;

    final stats = RouteHoldStats.fromHolds(editorState.holds);
    if (stats.missingRecommendedMarks) {
      final shouldSave = await _confirmRecommendedMarksMissing(context, stats);
      if (shouldSave != true || !context.mounted) return;
    }

    final now = DateTime.now();
    final isEditing = editorState.isEditingRoute;
    final route = RouteModel(
      id: editorState.editingRouteId ?? now.microsecondsSinceEpoch.toString(),
      name: data.name,
      gym: data.gym,
      gymId: data.gymId,
      wallId: data.wallId,
      sectorName: data.sectorName,
      grade: data.grade,
      description: data.description,
      imagePath: editorState.selectedImage?.path ?? '',
      holds: editorState.holds,
      routeColor: data.routeColor,
      createdAt: editorState.editingCreatedAt ?? now,
      updatedAt: now,
    );

    final routeRepository = ref.read(routeRepositoryProvider);
    if (isEditing) {
      await routeRepository.updateRoute(route);
    } else {
      await routeRepository.saveRoute(route);
    }

    editor.markRouteSaved(route);
    ref.invalidate(routesProvider);
    if (!context.mounted) return;

    _showMessage(context, '도전루트가 저장되었습니다.');
  }

  Future<void> _useCurrentImageAsWallPhoto(
    BuildContext context,
    WidgetRef ref,
    EditorState editorState,
  ) async {
    final image = editorState.selectedImage;
    final wallId = editorState.editingWallId;
    if (image == null || wallId == null) return;

    final walls = ref
        .read(wallsProvider)
        .maybeWhen(data: (walls) => walls, orElse: () => const []);
    final matches = walls.where((wall) => wall.id == wallId);
    if (matches.isEmpty) {
      _showMessage(context, '연결된 벽/섹터를 찾을 수 없습니다.');
      return;
    }

    await ref
        .read(routeRepositoryProvider)
        .saveWall(
          matches.first.copyWith(
            imagePath: image.path,
            updatedAt: DateTime.now(),
          ),
        );
    ref.invalidate(wallsProvider);
    if (!context.mounted) return;

    _showMessage(context, '현재 사진을 벽 사진으로 저장했습니다.');
  }

  Future<bool?> _confirmRecommendedMarksMissing(
    BuildContext context,
    RouteHoldStats stats,
  ) {
    final missing = [
      if (stats.start < 1) 'START',
      if (stats.top < 1) 'TOP',
    ].join(', ');

    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('권장 표시가 없습니다'),
        content: Text('$missing 홀드가 없습니다. 그래도 저장할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 편집'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('그래도 저장'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAiAnalysis(
    BuildContext context,
    WidgetRef ref,
    EditorState editorState,
    EditorController editor,
  ) async {
    final now = DateTime.now();
    final route = RouteModel(
      id: editorState.editingRouteId ?? 'draft-${now.microsecondsSinceEpoch}',
      name: (editorState.editingRouteName?.trim().isNotEmpty ?? false)
          ? editorState.editingRouteName!
          : '새 도전루트',
      gym: editorState.editingGym ?? '',
      grade: (editorState.editingGrade?.trim().isNotEmpty ?? false)
          ? editorState.editingGrade!
          : '미정',
      description: editorState.editingDescription ?? '',
      imagePath: editorState.selectedImage?.path ?? '',
      holds: editorState.holds,
      routeColor: editor.defaultRouteColor(),
      createdAt: editorState.editingCreatedAt ?? now,
      updatedAt: now,
    );

    final service = ref.read(aiAnalysisServiceProvider);
    final data = await service.analyzeRoute(route);
    if (!context.mounted) return;

    await showAiAnalysisSheet(
      context: context,
      data: data,
      onReanalyze: () => service.analyzeRoute(route),
    );
  }

  Future<void> _handleHoldTap(
    BuildContext context,
    EditorState editorState,
    EditorController editor,
    HoldPoint hold,
  ) async {
    switch (editorState.editorMode) {
      case EditorMode.add:
        return;
      case EditorMode.edit:
        editor.selectHold(hold);
        await showHoldEditDialog(
          context: context,
          hold: hold,
          onTypeChanged: (type) => editor.updateHoldType(hold, type),
          onWillChange: editor.updateHold,
          onChanged: () => editor.updateHold(recordHistory: false),
          onDelete: () => editor.removeHold(hold),
        );
      case EditorMode.delete:
        editor.selectHold(hold);
        final shouldDelete = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('홀드 삭제'),
            content: const Text('선택한 홀드를 삭제할까요?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('삭제'),
              ),
            ],
          ),
        );

        if (shouldDelete == true) {
          editor.removeHold(hold);
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editorState = ref.watch(editorProvider);
    final editor = ref.read(editorProvider.notifier);
    final isEditing =
        editorState.selectedImage != null ||
        editorState.editingRouteId != null ||
        editorState.holds.isNotEmpty;

    if (!isEditing) {
      return _HomeStartScreen(
        onSelectImage: editor.selectImage,
        onTakePhoto: editor.takePhoto,
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: const Text('Boulder AI'),
        centerTitle: true,
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
        actions: [
          IconButton(
            onPressed: editor.clearHolds,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            if (editorState.selectedImage != null) ...[
              _EditorToolbar(
                canUndo: editorState.canUndo,
                canRedo: editorState.canRedo,
                onUndo: editor.undo,
                onRedo: editor.redo,
                onChangePhoto: editor.selectImage,
                onTakePhoto: editor.takePhoto,
                onUseWallPhoto: editorState.editingWallId == null
                    ? null
                    : () => _useCurrentImageAsWallPhoto(
                        context,
                        ref,
                        editorState,
                      ),
                onAnalyze: () =>
                    _openAiAnalysis(context, ref, editorState, editor),
              ),
              const SizedBox(height: 10),
            ],
            _ModeSelector(
              selectedType: editorState.currentType,
              onChanged: editor.changeMode,
            ),
            const SizedBox(height: 10),
            _EditorModeSelector(
              selectedMode: editorState.editorMode,
              onChanged: editor.setEditorMode,
            ),
            if (editorState.selectedImage == null) ...[
              const SizedBox(height: 10),
              _HistoryControls(
                canUndo: editorState.canUndo,
                canRedo: editorState.canRedo,
                onUndo: editor.undo,
                onRedo: editor.redo,
              ),
            ],
            if (editorState.selectedImage != null) ...[
              const SizedBox(height: 10),
              _RouteDetailsPanel(
                name: editorState.editingRouteName ?? '새 도전루트',
                grade: editorState.editingGrade ?? '',
                description: editorState.editingDescription ?? '',
                stats: RouteHoldStats.fromHolds(editorState.holds),
                holds: editorState.holds,
                color: editor.defaultRouteColor().materialColor,
              ),
            ],
            const SizedBox(height: 18),
            Expanded(
              child: Center(
                child: editorState.selectedImage == null
                    ? const EmptyEditorState()
                    : EditorCanvas(
                        image: FileImage(editorState.selectedImage!),
                        holds: editorState.holds,
                        selectedHoldId: editorState.selectedHoldId,
                        onAddHold: editorState.editorMode == EditorMode.add
                            ? (offset) {
                                final message = editor.addHold(
                                  offset.dx,
                                  offset.dy,
                                );
                                if (message != null) {
                                  _showMessage(context, message);
                                }
                              }
                            : null,
                        onEditHold: (hold) =>
                            _handleHoldTap(context, editorState, editor, hold),
                        onMoveHoldStart:
                            editorState.editorMode == EditorMode.edit
                            ? (_) => editor.beginHoldMove()
                            : null,
                        onMoveHold: editorState.editorMode == EditorMode.edit
                            ? (hold, delta) {
                                editor.moveHold(hold, delta.dx, delta.dy);
                              }
                            : null,
                        onRemoveHold: null,
                      ),
              ),
            ),
            const SizedBox(height: 10),
            if (editorState.selectedImage == null)
              Row(
                children: [
                  Expanded(
                    child: EditorActionButton(
                      icon: Icons.camera_alt,
                      label: '촬영',
                      onPressed: editor.takePhoto,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: EditorActionButton(
                      icon: Icons.photo,
                      label: '사진 선택',
                      outlined: true,
                      onPressed: editor.selectImage,
                    ),
                  ),
                ],
              ),
            if (_showWallPhotoActionInline() &&
                editorState.selectedImage != null &&
                editorState.editingWallId != null) ...[
              const SizedBox(height: 10),
              EditorActionButton(
                icon: Icons.wallpaper_outlined,
                label: '벽 사진으로 사용',
                outlined: true,
                onPressed: () =>
                    _useCurrentImageAsWallPhoto(context, ref, editorState),
              ),
            ],
            if (editorState.selectedImage == null) ...[
              const SizedBox(height: 10),
              EditorActionButton(
                icon: Icons.auto_awesome,
                label: '테스트 분석',
                onPressed: () =>
                    _openAiAnalysis(context, ref, editorState, editor),
              ),
            ],
            const SizedBox(height: 10),
            if (_showLegacyNavigationButtons())
              Row(
                children: [
                  Expanded(
                    child: EditorActionButton(
                      icon: Icons.save,
                      label: '도전루트 저장',
                      onPressed: () =>
                          _saveRoute(context, ref, editorState, editor),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: EditorActionButton(
                      icon: Icons.folder,
                      label: '도전루트',
                      outlined: true,
                      onPressed: () => _openRoutesList(context),
                    ),
                  ),
                ],
              ),
            if (!_showLegacyNavigationButtons())
              EditorActionButton(
                icon: Icons.save,
                label: '저장',
                onPressed: () => _saveRoute(context, ref, editorState, editor),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeStartScreen extends ConsumerWidget {
  const _HomeStartScreen({
    required this.onSelectImage,
    required this.onTakePhoto,
  });

  final VoidCallback onSelectImage;
  final VoidCallback onTakePhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routesAsync = ref.watch(routesProvider);
    final gyms = ref
        .watch(gymsProvider)
        .maybeWhen(data: (gyms) => gyms, orElse: () => const <GymModel>[]);
    final walls = ref
        .watch(wallsProvider)
        .maybeWhen(data: (walls) => walls, orElse: () => const <WallModel>[]);
    final favoriteGymIds = ref.watch(userProfileProvider).favoriteGymIds;
    final favoriteGyms = gyms
        .where((gym) => favoriteGymIds.contains(gym.id))
        .take(3)
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: const Text('Boulder AI'),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        children: [
          const Text(
            '도전루트 만들기',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '사진으로 루트를 분석하고 나만의 도전루트를 만들어보세요.',
            style: TextStyle(color: Color(0xFF9AA3AF), height: 1.35),
          ),
          const SizedBox(height: 18),
          _FavoriteGymsCard(
            gyms: favoriteGyms,
            onToggleFavorite: (gymId) =>
                ref.read(userProfileProvider.notifier).toggleFavoriteGym(gymId),
          ),
          const SizedBox(height: 12),
          const _HomeInfoCard(
            title: '사진으로 루트 분석',
            body: '현재는 테스트 분석으로 동작합니다. 실제 AI API 연동은 추후 연결 예정입니다.',
            icon: Icons.auto_awesome,
          ),
          const SizedBox(height: 12),
          _NewRouteCard(onSelectImage: onSelectImage, onTakePhoto: onTakePhoto),
          const SizedBox(height: 24),
          const Text(
            '최근 본 도전루트',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          routesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text(
              '최근 도전루트를 불러오지 못했습니다.\n$error',
              style: const TextStyle(color: Color(0xFFD5DAE3)),
            ),
            data: (routes) {
              final recent = [...routes]
                ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
              final items = recent.take(3).toList();
              if (items.isEmpty) {
                return const _RecentEmptyState();
              }
              return Column(
                children: items.map((route) {
                  final wall = _findWall(walls, route.wallId);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RecentRouteCard(
                      route: route,
                      wall: wall,
                      onTap: () {
                        ref
                            .read(editorProvider.notifier)
                            .loadRoute(
                              route,
                              fallbackImagePath: wall?.imagePath,
                            );
                      },
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  WallModel? _findWall(List<WallModel> walls, String? wallId) {
    for (final wall in walls) {
      if (wall.id == wallId) return wall;
    }
    return null;
  }
}

class _HomeInfoCard extends StatelessWidget {
  const _HomeInfoCard({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFE9EDF5)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: const TextStyle(
                      color: Color(0xFF9AA3AF),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteGymsCard extends StatelessWidget {
  const _FavoriteGymsCard({required this.gyms, required this.onToggleFavorite});

  final List<GymModel> gyms;
  final ValueChanged<String> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.star_border, color: Color(0xFFE9EDF5)),
                SizedBox(width: 10),
                Text(
                  '즐겨찾기 암장',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (gyms.isEmpty)
              const Text(
                '암장 탭에서 관리자 등록 암장을 즐겨찾기할 수 있어요.',
                style: TextStyle(
                  color: Color(0xFF9AA3AF),
                  fontSize: 12,
                  height: 1.35,
                ),
              )
            else
              ...gyms.map(
                (gym) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    gym.name,
                    style: const TextStyle(
                      color: Color(0xFFD5DAE3),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: gym.address.isEmpty
                      ? null
                      : Text(
                          gym.address,
                          style: const TextStyle(color: Color(0xFF9AA3AF)),
                        ),
                  trailing: IconButton(
                    tooltip: '즐겨찾기 해제',
                    onPressed: () => onToggleFavorite(gym.id),
                    icon: const Icon(Icons.star, color: Colors.amberAccent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NewRouteCard extends StatelessWidget {
  const _NewRouteCard({required this.onSelectImage, required this.onTakePhoto});

  final VoidCallback onSelectImage;
  final VoidCallback onTakePhoto;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.add_photo_alternate_outlined,
              color: Color(0xFFE9EDF5),
              size: 42,
            ),
            const SizedBox(height: 12),
            const Text(
              '도전루트 시작',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: EditorActionButton(
                    icon: Icons.photo,
                    label: '사진 선택',
                    onPressed: onSelectImage,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: EditorActionButton(
                    icon: Icons.camera_alt,
                    label: '촬영',
                    outlined: true,
                    onPressed: onTakePhoto,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentRouteCard extends StatelessWidget {
  const _RecentRouteCard({
    required this.route,
    required this.wall,
    required this.onTap,
  });

  final RouteModel route;
  final WallModel? wall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final imagePath = route.imagePath.trim().isNotEmpty
        ? route.imagePath
        : wall?.imagePath ?? '';
    final imageFile = File(imagePath);

    return Material(
      color: const Color(0xFF1A1E25),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: imagePath.isNotEmpty && imageFile.existsSync()
                      ? Image.file(
                          imageFile,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const _RecentRoutePlaceholder(),
                        )
                      : const _RecentRoutePlaceholder(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      route.grade,
                      style: const TextStyle(
                        color: Color(0xFFD5DAE3),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '수정 ${_formatDate(route.updatedAt)}',
                      style: const TextStyle(
                        color: Color(0xFF9AA3AF),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF9AA3AF)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentRoutePlaceholder extends StatelessWidget {
  const _RecentRoutePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF252A32),
      child: Icon(Icons.image_not_supported_outlined, color: Color(0xFF8A93A0)),
    );
  }
}

class _RecentEmptyState extends StatelessWidget {
  const _RecentEmptyState();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xFF1A1E25),
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Text(
          '아직 저장된 도전루트가 없습니다.',
          style: TextStyle(color: Color(0xFFD5DAE3)),
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onChangePhoto,
    required this.onTakePhoto,
    required this.onUseWallPhoto,
    required this.onAnalyze,
  });

  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onChangePhoto;
  final VoidCallback onTakePhoto;
  final VoidCallback? onUseWallPhoto;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xDD1A1E25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            _ToolbarIcon(
              icon: Icons.undo,
              tooltip: '실행취소',
              onPressed: canUndo ? onUndo : null,
            ),
            _ToolbarIcon(
              icon: Icons.redo,
              tooltip: '다시실행',
              onPressed: canRedo ? onRedo : null,
            ),
            const Spacer(),
            _ToolbarIcon(
              icon: Icons.route_outlined,
              tooltip: '동선 표시',
              onPressed: () {},
            ),
            PopupMenuButton<String>(
              tooltip: '사진 변경',
              icon: const Icon(Icons.photo_outlined, color: Color(0xFFE9EDF5)),
              color: const Color(0xFF252A32),
              onSelected: (value) {
                if (value == 'gallery') onChangePhoto();
                if (value == 'camera') onTakePhoto();
                if (value == 'wall') onUseWallPhoto?.call();
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'gallery', child: Text('사진 변경')),
                const PopupMenuItem(value: 'camera', child: Text('촬영')),
                if (onUseWallPhoto != null)
                  const PopupMenuItem(value: 'wall', child: Text('벽 사진으로 사용')),
              ],
            ),
            TextButton.icon(
              onPressed: onAnalyze,
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: const Text('테스트 분석'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFE9EDF5),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      color: const Color(0xFFE9EDF5),
      disabledColor: const Color(0xFF68707C),
    );
  }
}

class _RouteDetailsPanel extends StatelessWidget {
  const _RouteDetailsPanel({
    required this.name,
    required this.grade,
    required this.description,
    required this.stats,
    required this.holds,
    required this.color,
  });

  final String name;
  final String grade;
  final String description;
  final RouteHoldStats stats;
  final List<HoldPoint> holds;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final avgSize = holds.isEmpty
        ? 0.0
        : holds.map((hold) => hold.size).reduce((a, b) => a + b) / holds.length;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: false,
        collapsedBackgroundColor: const Color(0xFF1A1E25),
        backgroundColor: const Color(0xFF1A1E25),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF303744)),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF303744)),
        ),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name.trim().isEmpty ? '새 도전루트' : name.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              grade.trim().isEmpty ? '미정' : grade.trim(),
              style: const TextStyle(
                color: Color(0xFFD5DAE3),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        subtitle: Text(
          'HOLD ${stats.total} · START ${stats.start} · TOP ${stats.top}',
          style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
        ),
        children: [
          RouteStatsWrap(stats: stats, compact: true),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '평균 홀드 크기 ${avgSize == 0 ? '-' : avgSize.toStringAsFixed(1)}',
              style: const TextStyle(color: Color(0xFFD5DAE3), fontSize: 12),
            ),
          ),
          if (description.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                description.trim(),
                style: const TextStyle(color: Color(0xFF9AA3AF), height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryControls extends StatelessWidget {
  const _HistoryControls({
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
  });

  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: canUndo ? onUndo : null,
            icon: const Icon(Icons.undo),
            label: const Text('실행취소'),
            style: _historyButtonStyle(),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: canRedo ? onRedo : null,
            icon: const Icon(Icons.redo),
            label: const Text('다시실행'),
            style: _historyButtonStyle(),
          ),
        ),
      ],
    );
  }
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.selectedType, required this.onChanged});

  final HoldType selectedType;
  final ValueChanged<HoldType> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<HoldType>(
      style: _segmentedStyle(),
      segments: const [
        ButtonSegment(
          value: HoldType.start,
          tooltip: 'START',
          label: Text('S'),
        ),
        ButtonSegment(
          value: HoldType.normal,
          tooltip: 'NORMAL',
          label: Text('N'),
        ),
        ButtonSegment(value: HoldType.top, tooltip: 'TOP', label: Text('T')),
      ],
      selected: {selectedType},
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}

class _EditorModeSelector extends StatelessWidget {
  const _EditorModeSelector({
    required this.selectedMode,
    required this.onChanged,
  });

  final EditorMode selectedMode;
  final ValueChanged<EditorMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<EditorMode>(
      style: _segmentedStyle(),
      segments: const [
        ButtonSegment(
          value: EditorMode.add,
          icon: Icon(Icons.add_circle_outline),
          label: Text('추가'),
        ),
        ButtonSegment(
          value: EditorMode.edit,
          icon: Icon(Icons.edit_outlined),
          label: Text('편집'),
        ),
        ButtonSegment(
          value: EditorMode.delete,
          icon: Icon(Icons.delete_outline),
          label: Text('삭제'),
        ),
      ],
      selected: {selectedMode},
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}

ButtonStyle _historyButtonStyle() {
  return OutlinedButton.styleFrom(
    foregroundColor: const Color(0xFFE9EDF5),
    disabledForegroundColor: const Color(0xFF68707C),
    side: const BorderSide(color: Color(0xFF3A414C)),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(vertical: 12),
  );
}

ButtonStyle _segmentedStyle() {
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const Color(0xFFE9EDF5);
      }
      return const Color(0xFF252A32);
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const Color(0xFF111318);
      }
      return const Color(0xFFD5DAE3);
    }),
    side: const WidgetStatePropertyAll(BorderSide(color: Color(0xFF3A414C))),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}
