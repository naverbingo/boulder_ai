import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/image_coordinate_mapper.dart';
import '../models/gym.dart';
import '../models/hold.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../viewmodels/editor_provider.dart';

enum OverlayCompareMode { all, highlight, startTop, footOnly, handOnly }

class RouteOverlayScreen extends ConsumerStatefulWidget {
  const RouteOverlayScreen({super.key, required this.wall, this.gym});

  final WallModel wall;
  final GymModel? gym;

  @override
  ConsumerState<RouteOverlayScreen> createState() => _RouteOverlayScreenState();
}

class _RouteOverlayScreenState extends ConsumerState<RouteOverlayScreen> {
  final Set<String> _selectedRouteIds = {};
  bool _initializedSelection = false;
  String? _highlightRouteId;
  String? _selectedGrade;
  HoldColor? _selectedColor;
  OverlayCompareMode _mode = OverlayCompareMode.all;

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(routesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.wall.displayName),
            if (widget.gym != null)
              Text(
                widget.gym!.name,
                style: const TextStyle(color: Color(0xFF9AA3AF), fontSize: 12),
              ),
          ],
        ),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: routesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            '도전루트를 불러오지 못했습니다.\n$error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFD5DAE3)),
          ),
        ),
        data: (routes) {
          final wallRoutes = routes
              .where((route) => route.wallId == widget.wall.id)
              .toList();

          if (wallRoutes.isEmpty) {
            return const Center(
              child: Text(
                '이 벽에 저장된 도전루트가 없습니다.',
                style: TextStyle(color: Color(0xFFD5DAE3), fontSize: 17),
              ),
            );
          }

          if (!_initializedSelection) {
            _selectedRouteIds.addAll(wallRoutes.map((route) => route.id));
            _highlightRouteId = wallRoutes.first.id;
            _initializedSelection = true;
          }

          final filteredRoutes = _filteredRoutes(wallRoutes);
          final visibleRoutes = filteredRoutes
              .where((route) => _selectedRouteIds.contains(route.id))
              .toList();

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final canvas = Expanded(
                flex: wide ? 3 : 1,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: _OverlayCanvas(
                    wall: widget.wall,
                    routes: visibleRoutes,
                    mode: _mode,
                    highlightRouteId: _highlightRouteId,
                  ),
                ),
              );
              final panel = SizedBox(
                width: wide ? 340 : double.infinity,
                height: wide ? null : constraints.maxHeight * 0.42,
                child: _RouteSelectionPanel(
                  routes: wallRoutes,
                  filteredRoutes: filteredRoutes,
                  selectedRouteIds: _selectedRouteIds,
                  highlightedRouteId: _highlightRouteId,
                  selectedGrade: _selectedGrade,
                  selectedColor: _selectedColor,
                  mode: _mode,
                  onModeChanged: (mode) => setState(() => _mode = mode),
                  onGradeChanged: (grade) =>
                      setState(() => _selectedGrade = grade),
                  onColorChanged: (color) =>
                      setState(() => _selectedColor = color),
                  onClearFilters: () => setState(() {
                    _selectedGrade = null;
                    _selectedColor = null;
                  }),
                  onToggleRoute: (route) => setState(() {
                    if (_selectedRouteIds.contains(route.id)) {
                      _selectedRouteIds.remove(route.id);
                    } else {
                      _selectedRouteIds.add(route.id);
                      _highlightRouteId ??= route.id;
                    }
                  }),
                  onHighlightRoute: (route) =>
                      setState(() => _highlightRouteId = route.id),
                  onSelectAll: () => setState(() {
                    _selectedRouteIds.addAll(
                      filteredRoutes.map((route) => route.id),
                    );
                    if (filteredRoutes.isNotEmpty) {
                      _highlightRouteId ??= filteredRoutes.first.id;
                    }
                  }),
                  onClearAll: () => setState(() {
                    _selectedRouteIds.removeAll(
                      filteredRoutes.map((route) => route.id),
                    );
                  }),
                  onEditHighlighted: () =>
                      _openHighlightedRoute(context, filteredRoutes),
                ),
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [canvas, panel],
                );
              }

              return Column(children: [canvas, panel]);
            },
          );
        },
      ),
    );
  }

  List<RouteModel> _filteredRoutes(List<RouteModel> routes) {
    return routes.where((route) {
      final matchesGrade =
          _selectedGrade == null || route.grade == _selectedGrade;
      final matchesColor =
          _selectedColor == null || route.routeColor == _selectedColor;
      return matchesGrade && matchesColor;
    }).toList();
  }

  void _openHighlightedRoute(
    BuildContext context,
    List<RouteModel> filteredRoutes,
  ) {
    final routeId = _highlightRouteId;
    if (routeId == null) return;

    RouteModel? route;
    for (final item in filteredRoutes) {
      if (item.id == routeId) {
        route = item;
        break;
      }
    }
    if (route == null) return;

    ref
        .read(editorProvider.notifier)
        .loadRoute(route, fallbackImagePath: widget.wall.imagePath);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class _OverlayCanvas extends StatelessWidget {
  const _OverlayCanvas({
    required this.wall,
    required this.routes,
    required this.mode,
    required this.highlightRouteId,
  });

  final WallModel wall;
  final List<RouteModel> routes;
  final OverlayCompareMode mode;
  final String? highlightRouteId;

  @override
  Widget build(BuildContext context) {
    final backgroundPath = _backgroundPath();
    final backgroundFile = File(backgroundPath);
    final hasBackground =
        backgroundPath.isNotEmpty && backgroundFile.existsSync();

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ColoredBox(
        color: const Color(0xFF0B0D10),
        child: hasBackground
            ? ImageCoordinateBuilder(
                imageProvider: FileImage(backgroundFile),
                builder: (context, mapper) => _OverlayStack(
                  backgroundFile: backgroundFile,
                  routes: routes,
                  mode: mode,
                  highlightRouteId: highlightRouteId,
                  mapper: mapper,
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  const _OverlayPlaceholder(),
                  _OverlayStackMarkers(
                    routes: routes,
                    mode: mode,
                    highlightRouteId: highlightRouteId,
                    mapper: ImageCoordinateMapper(
                      containerSize: Size.zero,
                      imageSize: Size.zero,
                      imageRect: Rect.zero,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _backgroundPath() {
    if (wall.imagePath.trim().isNotEmpty) return wall.imagePath;
    for (final route in routes) {
      if (route.imagePath.trim().isNotEmpty) return route.imagePath;
    }
    return '';
  }
}

class _OverlayStack extends StatelessWidget {
  const _OverlayStack({
    required this.backgroundFile,
    required this.routes,
    required this.mode,
    required this.highlightRouteId,
    required this.mapper,
  });

  final File backgroundFile;
  final List<RouteModel> routes;
  final OverlayCompareMode mode;
  final String? highlightRouteId;
  final ImageCoordinateMapper mapper;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          backgroundFile,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const _OverlayPlaceholder(),
        ),
        _OverlayStackMarkers(
          routes: routes,
          mode: mode,
          highlightRouteId: highlightRouteId,
          mapper: mapper,
        ),
      ],
    );
  }
}

class _OverlayStackMarkers extends StatelessWidget {
  const _OverlayStackMarkers({
    required this.routes,
    required this.mode,
    required this.highlightRouteId,
    required this.mapper,
  });

  final List<RouteModel> routes;
  final OverlayCompareMode mode;
  final String? highlightRouteId;
  final ImageCoordinateMapper mapper;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ...routes.asMap().entries.expand((entry) {
          final routeIndex = entry.key;
          final route = entry.value;
          final routeOpacity = _routeOpacity(route);

          return route.holds.where(_holdVisible).map((hold) {
            final offset = _markerOffset(routeIndex);
            return _OverlayHoldMarker(
              hold: hold,
              route: route,
              screenPosition:
                  mapper.storedToScreen(Offset(hold.x, hold.y)) + offset,
              opacity: routeOpacity,
              dimmed: routeOpacity < 0.55,
            );
          });
        }),
      ],
    );
  }

  bool _holdVisible(HoldPoint hold) {
    return switch (mode) {
      OverlayCompareMode.all => true,
      OverlayCompareMode.highlight => true,
      OverlayCompareMode.startTop =>
        hold.type == HoldType.start || hold.type == HoldType.top,
      OverlayCompareMode.footOnly => hold.foot,
      OverlayCompareMode.handOnly => hold.hand,
    };
  }

  double _routeOpacity(RouteModel route) {
    if (mode != OverlayCompareMode.highlight || highlightRouteId == null) {
      return 0.74;
    }
    return route.id == highlightRouteId ? 0.9 : 0.28;
  }

  Offset _markerOffset(int routeIndex) {
    const offsets = [
      Offset.zero,
      Offset(4, 0),
      Offset(-4, 0),
      Offset(0, 4),
      Offset(0, -4),
      Offset(3, 3),
      Offset(-3, -3),
    ];
    return offsets[routeIndex % offsets.length];
  }
}

class _OverlayHoldMarker extends StatelessWidget {
  const _OverlayHoldMarker({
    required this.hold,
    required this.route,
    required this.screenPosition,
    required this.opacity,
    required this.dimmed,
  });

  final HoldPoint hold;
  final RouteModel route;
  final Offset screenPosition;
  final double opacity;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final color = hold.color == HoldColor.unknown
        ? route.routeColor.materialColor
        : hold.color.materialColor;
    final borderColor = switch (hold.type) {
      HoldType.start => Colors.greenAccent.shade400,
      HoldType.top => Colors.redAccent.shade200,
      HoldType.normal => switch (hold.color) {
        HoldColor.white => Colors.blueGrey.shade700,
        HoldColor.black => Colors.white,
        _ => Colors.white.withValues(alpha: 0.9),
      },
    };
    final label = switch (hold.type) {
      HoldType.start => 'S',
      HoldType.top => 'T',
      HoldType.normal => '',
    };

    return Positioned(
      left: screenPosition.dx - hold.size / 2,
      top: screenPosition.dy - hold.size / 2,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: opacity,
        child: Container(
          width: hold.size,
          height: hold.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: dimmed ? 0.5 : 0.72),
            shape: BoxShape.circle,
            border: Border.all(
              color: borderColor,
              width: hold.type == HoldType.normal ? 2.4 : 3.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 9,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: label.isEmpty
              ? null
              : Text(
                  label,
                  style: TextStyle(
                    color: color == Colors.white ? Colors.black : Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
        ),
      ),
    );
  }
}

class _RouteSelectionPanel extends StatelessWidget {
  const _RouteSelectionPanel({
    required this.routes,
    required this.filteredRoutes,
    required this.selectedRouteIds,
    required this.highlightedRouteId,
    required this.selectedGrade,
    required this.selectedColor,
    required this.mode,
    required this.onModeChanged,
    required this.onGradeChanged,
    required this.onColorChanged,
    required this.onClearFilters,
    required this.onToggleRoute,
    required this.onHighlightRoute,
    required this.onSelectAll,
    required this.onClearAll,
    required this.onEditHighlighted,
  });

  final List<RouteModel> routes;
  final List<RouteModel> filteredRoutes;
  final Set<String> selectedRouteIds;
  final String? highlightedRouteId;
  final String? selectedGrade;
  final HoldColor? selectedColor;
  final OverlayCompareMode mode;
  final ValueChanged<OverlayCompareMode> onModeChanged;
  final ValueChanged<String?> onGradeChanged;
  final ValueChanged<HoldColor?> onColorChanged;
  final VoidCallback onClearFilters;
  final ValueChanged<RouteModel> onToggleRoute;
  final ValueChanged<RouteModel> onHighlightRoute;
  final VoidCallback onSelectAll;
  final VoidCallback onClearAll;
  final VoidCallback onEditHighlighted;

  @override
  Widget build(BuildContext context) {
    final grades = routes.map((route) => route.grade).toSet().toList()..sort();
    final colors = routes.map((route) => route.routeColor).toSet().toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final highlighted = _highlightedRoute();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xEE1A1E25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '도전루트 선택 ${selectedRouteIds.length}/${filteredRoutes.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              TextButton(onPressed: onSelectAll, child: const Text('전체 선택')),
              TextButton(onPressed: onClearAll, child: const Text('전체 해제')),
            ],
          ),
          const SizedBox(height: 10),
          _ModeChips(mode: mode, onChanged: onModeChanged),
          const SizedBox(height: 12),
          _FilterSection(
            grades: grades,
            colors: colors,
            selectedGrade: selectedGrade,
            selectedColor: selectedColor,
            onGradeChanged: onGradeChanged,
            onColorChanged: onColorChanged,
            onClear: onClearFilters,
          ),
          const SizedBox(height: 12),
          if (highlighted != null)
            FilledButton.icon(
              onPressed: onEditHighlighted,
              icon: const Icon(Icons.edit_outlined),
              label: Text('${highlighted.name} 편집하기'),
              style: FilledButton.styleFrom(
                backgroundColor: highlighted.routeColor.materialColor,
                foregroundColor: _foregroundFor(highlighted.routeColor),
                shape: const StadiumBorder(),
              ),
            ),
          const SizedBox(height: 12),
          Flexible(
            child: filteredRoutes.isEmpty
                ? const Center(
                    child: Text(
                      '필터 결과가 없습니다.',
                      style: TextStyle(color: Color(0xFFD5DAE3)),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filteredRoutes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final route = filteredRoutes[index];
                      return _RoutePanelTile(
                        route: route,
                        selected: selectedRouteIds.contains(route.id),
                        highlighted: route.id == highlightedRouteId,
                        onToggle: () => onToggleRoute(route),
                        onTap: () => onHighlightRoute(route),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  RouteModel? _highlightedRoute() {
    for (final route in filteredRoutes) {
      if (route.id == highlightedRouteId) return route;
    }
    return null;
  }
}

class _ModeChips extends StatelessWidget {
  const _ModeChips({required this.mode, required this.onChanged});

  final OverlayCompareMode mode;
  final ValueChanged<OverlayCompareMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in OverlayCompareMode.values)
          ChoiceChip(
            selected: mode == item,
            label: Text(_modeLabel(item)),
            onSelected: (_) => onChanged(item),
            backgroundColor: const Color(0xFF252A32),
            selectedColor: const Color(0xFFE9EDF5),
            labelStyle: TextStyle(
              color: mode == item
                  ? const Color(0xFF111318)
                  : const Color(0xFFD5DAE3),
              fontWeight: FontWeight.w700,
            ),
            shape: const StadiumBorder(
              side: BorderSide(color: Color(0xFF3A414C)),
            ),
          ),
      ],
    );
  }

  String _modeLabel(OverlayCompareMode mode) {
    return switch (mode) {
      OverlayCompareMode.all => '전체 보기',
      OverlayCompareMode.highlight => '선택 강조',
      OverlayCompareMode.startTop => 'START/TOP',
      OverlayCompareMode.footOnly => '발 홀드',
      OverlayCompareMode.handOnly => '손 홀드',
    };
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({
    required this.grades,
    required this.colors,
    required this.selectedGrade,
    required this.selectedColor,
    required this.onGradeChanged,
    required this.onColorChanged,
    required this.onClear,
  });

  final List<String> grades;
  final List<HoldColor> colors;
  final String? selectedGrade;
  final HoldColor? selectedColor;
  final ValueChanged<String?> onGradeChanged;
  final ValueChanged<HoldColor?> onColorChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '필터',
                style: TextStyle(
                  color: Color(0xFFD5DAE3),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(onPressed: onClear, child: const Text('초기화')),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final grade in grades)
              _MiniChip(
                label: grade,
                selected: selectedGrade == grade,
                onTap: () =>
                    onGradeChanged(selectedGrade == grade ? null : grade),
              ),
            for (final color in colors)
              _MiniChip(
                label: _holdColorLabel(color),
                selected: selectedColor == color,
                color: color.materialColor,
                onTap: () =>
                    onColorChanged(selectedColor == color ? null : color),
              ),
          ],
        ),
      ],
    );
  }
}

class _RoutePanelTile extends StatelessWidget {
  const _RoutePanelTile({
    required this.route,
    required this.selected,
    required this.highlighted,
    required this.onToggle,
    required this.onTap,
  });

  final RouteModel route;
  final bool selected;
  final bool highlighted;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final startCount = route.holds
        .where((hold) => hold.type == HoldType.start)
        .length;
    final topCount = route.holds
        .where((hold) => hold.type == HoldType.top)
        .length;
    final accent = route.routeColor.materialColor;

    return Material(
      color: highlighted ? const Color(0xFF252A32) : const Color(0xFF171B22),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Checkbox(
                value: selected,
                onChanged: (_) => onToggle(),
                activeColor: accent,
                checkColor: _foregroundFor(route.routeColor),
              ),
              _ColorDot(color: accent),
              const SizedBox(width: 10),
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
                    const SizedBox(height: 4),
                    Text(
                      '${route.grade} · 홀드 ${route.holds.length} · START $startCount / TOP $topCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF9AA3AF),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (highlighted)
                const Icon(Icons.adjust, color: Color(0xFFE9EDF5), size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      backgroundColor: selected
          ? const Color(0xFFE9EDF5)
          : const Color(0xFF252A32),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFF3A414C))),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (color != null) ...[
            _ColorDot(color: color!, size: 9),
            const SizedBox(width: 5),
          ],
          Text(label),
        ],
      ),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF111318) : const Color(0xFFD5DAE3),
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, this.size = 12});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.72)),
      ),
    );
  }
}

class _OverlayPlaceholder extends StatelessWidget {
  const _OverlayPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF151920),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF8A93A0),
          size: 46,
        ),
      ),
    );
  }
}

Color _foregroundFor(HoldColor color) {
  return switch (color) {
    HoldColor.yellow || HoldColor.white || HoldColor.green => Colors.black87,
    _ => Colors.white,
  };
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
