import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gym.dart';
import '../models/wall.dart';
import '../viewmodels/editor_provider.dart';
import '../widgets/fullscreen_image_viewer.dart';
import 'route_overlay_screen.dart';
import 'routes_list_screen.dart';

class WallsScreen extends ConsumerWidget {
  const WallsScreen({super.key, required this.gym});

  final GymModel gym;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallsAsync = ref.watch(wallsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: Text(gym.name),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: wallsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('벽/섹터를 불러오지 못했습니다.\n$error')),
        data: (walls) {
          final gymWalls = walls.where((wall) => wall.gymId == gym.id).toList();
          if (gymWalls.isEmpty) {
            return const Center(
              child: Text(
                '등록된 벽/섹터가 없습니다.',
                style: TextStyle(color: Color(0xFFD5DAE3), fontSize: 18),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: gymWalls.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final wall = gymWalls[index];
              return _WallCard(
                wall: wall,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RoutesListScreen(
                        initialGymId: gym.id,
                        initialWallId: wall.id,
                        title: wall.displayName,
                      ),
                    ),
                  );
                },
                onAddRoute: () => _addRouteForWall(context, ref, wall),
                onOverlay: () => _openOverlay(context, wall),
              );
            },
          );
        },
      ),
    );
  }

  void _addRouteForWall(BuildContext context, WidgetRef ref, WallModel wall) {
    ref.read(editorProvider.notifier).loadWallDraft(gym: gym, wall: wall);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openOverlay(BuildContext context, WallModel wall) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RouteOverlayScreen(wall: wall, gym: gym),
      ),
    );
  }
}

class _WallCard extends ConsumerWidget {
  const _WallCard({
    required this.wall,
    required this.onTap,
    required this.onAddRoute,
    required this.onOverlay,
  });

  final WallModel wall;
  final VoidCallback onTap;
  final VoidCallback onAddRoute;
  final VoidCallback onOverlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(routeRepositoryProvider);

    return Material(
      color: const Color(0xFF1A1E25),
      borderRadius: BorderRadius.circular(18),
      elevation: 4,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _WallThumbnail(
                imagePath: wall.imagePath,
                onTap: () => showFullscreenImageViewer(
                  context: context,
                  imagePath: wall.imagePath,
                  title: wall.displayName,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wall.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      wall.sectorName.isEmpty ? '섹터 미지정' : wall.sectorName,
                      style: const TextStyle(color: Color(0xFF9AA3AF)),
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<int>(
                      future: repository.countRoutesForWall(wall.id),
                      builder: (context, snapshot) {
                        return Text(
                          '도전루트 ${snapshot.data ?? 0} · 수정 ${_formatDate(wall.updatedAt)}',
                          style: const TextStyle(
                            color: Color(0xFF9AA3AF),
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: onAddRoute,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('이 벽에 도전루트 만들기'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFE9EDF5),
                          side: const BorderSide(color: Color(0xFF3A414C)),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: onOverlay,
                        icon: const Icon(Icons.layers_outlined, size: 16),
                        label: const Text('도전루트 겹쳐보기'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE9EDF5),
                          foregroundColor: const Color(0xFF111318),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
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

class _WallThumbnail extends StatelessWidget {
  const _WallThumbnail({required this.imagePath, required this.onTap});

  final String imagePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final file = File(imagePath);

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 104,
          height: 104,
          child: imagePath.trim().isNotEmpty && file.existsSync()
              ? Image.file(
                  file,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _WallImagePlaceholder(),
                )
              : const _WallImagePlaceholder(),
        ),
      ),
    );
  }
}

class _WallImagePlaceholder extends StatelessWidget {
  const _WallImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF252A32),
      child: Icon(
        Icons.photo_size_select_actual_outlined,
        color: Color(0xFF8A93A0),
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
