import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/hold.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../viewmodels/editor_provider.dart';
import '../widgets/hold_marker.dart';
import '../widgets/route_stats.dart';

class RouteDetailScreen extends ConsumerWidget {
  const RouteDetailScreen({super.key, required this.route});

  final RouteModel route;

  void _openEditor(BuildContext context, WidgetRef ref, WallModel? wall) {
    ref
        .read(editorProvider.notifier)
        .loadRoute(route, fallbackImagePath: wall?.imagePath);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openCopyInEditor(BuildContext context, WidgetRef ref, WallModel? wall) {
    ref
        .read(editorProvider.notifier)
        .loadRouteCopy(route, fallbackImagePath: wall?.imagePath);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wall = ref
        .watch(wallsProvider)
        .maybeWhen(
          data: (walls) {
            for (final item in walls) {
              if (item.id == route.wallId) return item;
            }
            return null;
          },
          orElse: () => null,
        );

    return Scaffold(
      appBar: AppBar(title: Text(route.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _RouteImage(route: route, wall: wall),
          const SizedBox(height: 16),
          RouteSummaryPanel(
            name: route.name,
            grade: route.grade,
            stats: RouteHoldStats.fromHolds(route.holds),
            color: route.routeColor.materialColor,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () => _openEditor(context, ref, wall),
                    icon: const Icon(Icons.edit),
                    label: const Text('편집하기'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () => _openCopyInEditor(context, ref, wall),
                    icon: const Icon(Icons.copy),
                    label: const Text('복제하기'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _InfoRow(label: '도전루트명', value: route.name),
          _InfoRow(label: '난이도', value: route.grade),
          _InfoRow(label: '암장', value: route.gym.isEmpty ? '-' : route.gym),
          _InfoRow(
            label: '설명',
            value: route.description.isEmpty ? '-' : route.description,
          ),
          _InfoRow(label: '저장일', value: _formatDate(route.createdAt)),
          _InfoRow(label: '수정일', value: _formatDate(route.updatedAt)),
          _InfoRow(label: '홀드 개수', value: '${route.holds.length}개'),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }
}

class _RouteImage extends StatelessWidget {
  const _RouteImage({required this.route, required this.wall});

  final RouteModel route;
  final WallModel? wall;

  @override
  Widget build(BuildContext context) {
    final imagePath = route.imagePath.trim().isNotEmpty
        ? route.imagePath
        : wall?.imagePath ?? '';
    final imageFile = File(imagePath);

    return AspectRatio(
      aspectRatio: 3 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: const Color(0xFF0B0D10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imagePath.isNotEmpty && imageFile.existsSync())
                Image.file(
                  imageFile,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const _RouteImagePlaceholder(),
                )
              else
                const _RouteImagePlaceholder(),
              ...route.holds.asMap().entries.map((entry) {
                return HoldMarker(hold: entry.value, index: entry.key);
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteImagePlaceholder extends StatelessWidget {
  const _RouteImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF151920),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF8A93A0),
          size: 42,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
