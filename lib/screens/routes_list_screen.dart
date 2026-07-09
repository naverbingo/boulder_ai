import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gym.dart';
import '../models/hold.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../viewmodels/editor_provider.dart';
import '../widgets/fullscreen_image_viewer.dart';
import 'route_detail_screen.dart';

class RoutesListScreen extends ConsumerStatefulWidget {
  const RoutesListScreen({
    super.key,
    this.initialGymId,
    this.initialWallId,
    this.title = '도전루트',
  });

  final String? initialGymId;
  final String? initialWallId;
  final String title;

  @override
  ConsumerState<RoutesListScreen> createState() => _RoutesListScreenState();
}

class _RoutesListScreenState extends ConsumerState<RoutesListScreen> {
  String _query = '';
  String? _selectedGymId;
  String? _selectedWallId;
  String? _selectedGrade;
  HoldColor? _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedGymId = widget.initialGymId;
    _selectedWallId = widget.initialWallId;
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openRouteInEditor(
    BuildContext context,
    RouteModel route,
    WallModel? wall,
  ) {
    ref
        .read(editorProvider.notifier)
        .loadRoute(route, fallbackImagePath: wall?.imagePath);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _copyRouteInEditor(
    BuildContext context,
    RouteModel route,
    WallModel? wall,
  ) {
    ref
        .read(editorProvider.notifier)
        .loadRouteCopy(route, fallbackImagePath: wall?.imagePath);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _addRouteForWall(BuildContext context, GymModel? gym, WallModel wall) {
    final targetGym =
        gym ??
        GymModel(
          id: wall.gymId,
          name: '',
          address: '',
          memo: '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
    ref.read(editorProvider.notifier).loadWallDraft(gym: targetGym, wall: wall);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _deleteRoute(BuildContext context, RouteModel route) async {
    await ref.read(routeRepositoryProvider).deleteRoute(route.id);
    ref.invalidate(routesProvider);
    if (!context.mounted) return;

    _showMessage(context, '도전루트가 삭제되었습니다.');
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _selectedGymId = null;
      _selectedWallId = null;
      _selectedGrade = null;
      _selectedColor = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(routesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: routesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('도전루트를 불러오지 못했습니다.\n$error')),
        data: (routes) {
          if (routes.isEmpty) {
            return const Center(
              child: Text(
                '저장된 도전루트가 없습니다.',
                style: TextStyle(color: Color(0xFFD5DAE3), fontSize: 18),
              ),
            );
          }

          final grades = routes.map((route) => route.grade).toSet().toList()
            ..sort();
          final gyms = ref
              .watch(gymsProvider)
              .maybeWhen(
                data: (gyms) => gyms,
                orElse: () => const <GymModel>[],
              );
          final walls = ref
              .watch(wallsProvider)
              .maybeWhen(
                data: (walls) => walls,
                orElse: () => const <WallModel>[],
              );
          final colors =
              routes.map((route) => route.routeColor).toSet().toList()
                ..sort((a, b) => a.name.compareTo(b.name));
          final filteredRoutes = _filteredRoutes(routes);
          final selectedWall = _findWall(walls, _selectedWallId);
          final selectedGym = selectedWall == null
              ? null
              : _findGym(gyms, selectedWall.gymId);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Column(
                  children: [
                    _RouteSearchField(
                      query: _query,
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: 10),
                    const _ChallengeRouteScopeChips(),
                    const SizedBox(height: 10),
                    _FilterChips(
                      grades: grades,
                      colors: colors,
                      gyms: gyms,
                      walls: walls,
                      selectedGymId: _selectedGymId,
                      selectedWallId: _selectedWallId,
                      selectedGrade: _selectedGrade,
                      selectedColor: _selectedColor,
                      hasQuery: _query.trim().isNotEmpty,
                      onClear: _clearFilters,
                      onGymSelected: (gymId) {
                        setState(() {
                          _selectedGymId = _selectedGymId == gymId
                              ? null
                              : gymId;
                          if (_selectedGymId == null) _selectedWallId = null;
                        });
                      },
                      onWallSelected: (wallId) {
                        setState(() {
                          _selectedWallId = _selectedWallId == wallId
                              ? null
                              : wallId;
                        });
                      },
                      onGradeSelected: (grade) {
                        setState(() {
                          _selectedGrade = _selectedGrade == grade
                              ? null
                              : grade;
                        });
                      },
                      onColorSelected: (color) {
                        setState(() {
                          _selectedColor = _selectedColor == color
                              ? null
                              : color;
                        });
                      },
                    ),
                    if (selectedWall != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _addRouteForWall(
                            context,
                            selectedGym,
                            selectedWall,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('이 벽에 도전루트 만들기'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE9EDF5),
                            foregroundColor: const Color(0xFF111318),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: filteredRoutes.isEmpty
                    ? const Center(
                        child: Text(
                          '검색 결과가 없습니다',
                          style: TextStyle(
                            color: Color(0xFFD5DAE3),
                            fontSize: 17,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: filteredRoutes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final route = filteredRoutes[index];
                          final wall = _findWall(walls, route.wallId);

                          return _RouteCard(
                            route: route,
                            gym: _findGym(gyms, route.gymId),
                            wall: wall,
                            onTap: () =>
                                _openRouteInEditor(context, route, wall),
                            onCopy: () =>
                                _copyRouteInEditor(context, route, wall),
                            onDetails: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      RouteDetailScreen(route: route),
                                ),
                              );
                            },
                            onDelete: () => _deleteRoute(context, route),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<RouteModel> _filteredRoutes(List<RouteModel> routes) {
    final normalizedQuery = _query.trim().toLowerCase();
    final filtered = routes.where((route) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          route.name.toLowerCase().contains(normalizedQuery) ||
          route.grade.toLowerCase().contains(normalizedQuery) ||
          route.description.toLowerCase().contains(normalizedQuery);
      final matchesGrade =
          _selectedGrade == null || route.grade == _selectedGrade;
      final matchesGym =
          _selectedGymId == null || route.gymId == _selectedGymId;
      final matchesWall =
          _selectedWallId == null || route.wallId == _selectedWallId;
      final matchesColor =
          _selectedColor == null || route.routeColor == _selectedColor;

      return matchesQuery &&
          matchesGrade &&
          matchesGym &&
          matchesWall &&
          matchesColor;
    }).toList();

    filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return filtered;
  }

  GymModel? _findGym(List<GymModel> gyms, String? id) {
    for (final gym in gyms) {
      if (gym.id == id) return gym;
    }
    return null;
  }

  WallModel? _findWall(List<WallModel> walls, String? id) {
    for (final wall in walls) {
      if (wall.id == id) return wall;
    }
    return null;
  }
}

class _RouteSearchField extends StatelessWidget {
  const _RouteSearchField({required this.query, required this.onChanged});

  final String query;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: TextEditingController(text: query)
        ..selection = TextSelection.collapsed(offset: query.length),
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: '도전루트명, 난이도, 설명 검색',
        hintStyle: const TextStyle(color: Color(0xFF8A93A0)),
        prefixIcon: const Icon(Icons.search, color: Color(0xFF9AA3AF)),
        filled: true,
        fillColor: const Color(0xFF1A1E25),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Color(0xFF303744)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Color(0xFF303744)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Color(0xFFE9EDF5)),
        ),
      ),
    );
  }
}

class _ChallengeRouteScopeChips extends StatelessWidget {
  const _ChallengeRouteScopeChips();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: const [
          _ScopeChip(label: '내가 만든 도전루트', selected: true),
          SizedBox(width: 8),
          _ScopeChip(label: '전체 도전루트', selected: false),
          SizedBox(width: 8),
          _ScopeChip(label: '클리어 여부 예정', selected: false),
        ],
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      backgroundColor: selected
          ? const Color(0xFFE9EDF5)
          : const Color(0xFF252A32),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
        fontWeight: FontWeight.w800,
        fontSize: 12,
      ),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.grades,
    required this.colors,
    required this.gyms,
    required this.walls,
    required this.selectedGymId,
    required this.selectedWallId,
    required this.selectedGrade,
    required this.selectedColor,
    required this.hasQuery,
    required this.onClear,
    required this.onGymSelected,
    required this.onWallSelected,
    required this.onGradeSelected,
    required this.onColorSelected,
  });

  final List<String> grades;
  final List<HoldColor> colors;
  final List<GymModel> gyms;
  final List<WallModel> walls;
  final String? selectedGymId;
  final String? selectedWallId;
  final String? selectedGrade;
  final HoldColor? selectedColor;
  final bool hasQuery;
  final VoidCallback onClear;
  final ValueChanged<String> onGymSelected;
  final ValueChanged<String> onWallSelected;
  final ValueChanged<String> onGradeSelected;
  final ValueChanged<HoldColor> onColorSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterChip(
            label: '전체',
            selected:
                selectedGrade == null && selectedColor == null && !hasQuery,
            onSelected: (_) => onClear(),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: '최근 수정순',
            selected: true,
            onSelected: (_) {},
            icon: Icons.update,
          ),
          const SizedBox(width: 8),
          for (final gym in gyms) ...[
            _FilterChip(
              label: gym.name,
              selected: selectedGymId == gym.id,
              onSelected: (_) => onGymSelected(gym.id),
              icon: Icons.location_city,
            ),
            const SizedBox(width: 8),
          ],
          for (final wall in walls.where(
            (wall) => selectedGymId == null || wall.gymId == selectedGymId,
          )) ...[
            _FilterChip(
              label: wall.displayName,
              selected: selectedWallId == wall.id,
              onSelected: (_) => onWallSelected(wall.id),
              icon: Icons.view_agenda_outlined,
            ),
            const SizedBox(width: 8),
          ],
          for (final grade in grades) ...[
            _FilterChip(
              label: grade,
              selected: selectedGrade == grade,
              onSelected: (_) => onGradeSelected(grade),
            ),
            const SizedBox(width: 8),
          ],
          for (final color in colors) ...[
            _FilterChip(
              label: _holdColorLabel(color),
              selected: selectedColor == color,
              onSelected: (_) => onColorSelected(color),
              color: color.materialColor,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.color,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14), const SizedBox(width: 4)],
          if (color != null) ...[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(label),
        ],
      ),
      onSelected: onSelected,
      backgroundColor: const Color(0xFF252A32),
      selectedColor: const Color(0xFFE9EDF5),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
        fontWeight: FontWeight.w700,
      ),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
    );
  }
}

enum _RouteMenuAction { details, copy, delete }

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.route,
    required this.gym,
    required this.wall,
    required this.onTap,
    required this.onCopy,
    required this.onDetails,
    required this.onDelete,
  });

  final RouteModel route;
  final GymModel? gym;
  final WallModel? wall;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onDetails;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final accent = route.routeColor.materialColor;
    final startCount = _holdCount(HoldType.start);
    final topCount = _holdCount(HoldType.top);

    return Material(
      color: const Color(0xFF1A1E25),
      borderRadius: BorderRadius.circular(18),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(18),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: _RouteThumbnail(
                  route: route,
                  wall: wall,
                  onTap: () => showFullscreenImageViewer(
                    context: context,
                    imagePath: _routeImagePath(),
                    title: route.name,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _locationLabel(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF9AA3AF),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              route.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          _ColorDot(color: accent),
                          const SizedBox(width: 4),
                          PopupMenuButton<_RouteMenuAction>(
                            tooltip: '더보기',
                            icon: const Icon(
                              Icons.more_horiz,
                              color: Color(0xFFD5DAE3),
                            ),
                            color: const Color(0xFF252A32),
                            onSelected: (action) {
                              switch (action) {
                                case _RouteMenuAction.details:
                                  onDetails();
                                  break;
                                case _RouteMenuAction.copy:
                                  onCopy();
                                  break;
                                case _RouteMenuAction.delete:
                                  onDelete();
                                  break;
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: _RouteMenuAction.details,
                                child: Text('상세 보기'),
                              ),
                              PopupMenuItem(
                                value: _RouteMenuAction.copy,
                                child: Text('복제'),
                              ),
                              PopupMenuItem(
                                value: _RouteMenuAction.delete,
                                child: Text('삭제'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _GradeBadge(route.grade),
                          _MetaText(
                            icon: Icons.terrain,
                            label: '${route.holds.length} HOLD',
                          ),
                          _MetaText(
                            icon: Icons.flag_outlined,
                            label: 'START $startCount / TOP $topCount',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _MetaText(
                        icon: Icons.update,
                        label: '수정 ${_formatDate(route.updatedAt)}',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _holdCount(HoldType type) {
    return route.holds.where((hold) => hold.type == type).length;
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String _locationLabel() {
    final gymName = gym?.name ?? (route.gym.isEmpty ? '암장 미지정' : route.gym);
    final wallName = wall?.displayName;
    final sector = route.sectorName;
    if (wallName != null && wallName.isNotEmpty) return '$gymName · $wallName';
    if (sector != null && sector.isNotEmpty) return '$gymName · $sector';
    return gymName;
  }

  String _routeImagePath() {
    return route.imagePath.trim().isNotEmpty
        ? route.imagePath
        : wall?.imagePath ?? '';
  }
}

class _RouteThumbnail extends StatelessWidget {
  const _RouteThumbnail({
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

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 118,
          height: 118,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imagePath.isNotEmpty && imageFile.existsSync())
                Image.file(
                  imageFile,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _ThumbnailPlaceholder(),
                )
              else
                const _ThumbnailPlaceholder(),
              Positioned(
                right: 7,
                top: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.52),
                    shape: BoxShape.circle,
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(5),
                    child: Icon(
                      Icons.zoom_out_map,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  margin: const EdgeInsets.all(6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${route.holds.length} HOLD',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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

class _ThumbnailPlaceholder extends StatelessWidget {
  const _ThumbnailPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF252A32),
      child: Icon(Icons.image_not_supported_outlined, color: Color(0xFF8A93A0)),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.72)),
      ),
    );
  }
}

class _GradeBadge extends StatelessWidget {
  const _GradeBadge(this.grade);

  final String grade;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        grade,
        style: const TextStyle(
          color: Color(0xFF111318),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MetaText extends StatelessWidget {
  const _MetaText({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF9AA3AF)),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
        ),
      ],
    );
  }
}

String _holdColorLabel(HoldColor color) {
  return switch (color) {
    HoldColor.yellow => '노랑',
    HoldColor.blue => '파랑',
    HoldColor.red => '빨강',
    HoldColor.green => '초록',
    HoldColor.purple => '보라',
    HoldColor.black => '검정',
    HoldColor.white => '흰색',
    HoldColor.orange => '주황',
    HoldColor.pink => '분홍',
    HoldColor.gray => '회색',
    HoldColor.unknown => '기본',
  };
}
