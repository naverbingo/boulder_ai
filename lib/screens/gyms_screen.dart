import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gym.dart';
import '../viewmodels/editor_provider.dart';
import '../viewmodels/user_profile_provider.dart';
import 'walls_screen.dart';

class GymsScreen extends ConsumerStatefulWidget {
  const GymsScreen({super.key});

  @override
  ConsumerState<GymsScreen> createState() => _GymsScreenState();
}

class _GymsScreenState extends ConsumerState<GymsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final gymsAsync = ref.watch(gymsProvider);
    final favoriteGymIds = ref.watch(userProfileProvider).favoriteGymIds;

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: const Text('암장'),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: gymsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('암장을 불러오지 못했습니다.\n$error')),
        data: (gyms) {
          final filteredGyms =
              gyms.where((gym) {
                final query = _query.trim().toLowerCase();
                return query.isEmpty ||
                    gym.name.toLowerCase().contains(query) ||
                    gym.address.toLowerCase().contains(query);
              }).toList()..sort((a, b) {
                final aFavorite = favoriteGymIds.contains(a.id);
                final bFavorite = favoriteGymIds.contains(b.id);
                if (aFavorite != bFavorite) return aFavorite ? -1 : 1;
                return a.name.compareTo(b.name);
              });

          if (filteredGyms.isEmpty) {
            return const Center(
              child: Text(
                '관리자 등록 암장이 없습니다.',
                style: TextStyle(color: Color(0xFFD5DAE3), fontSize: 18),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '암장 검색',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xFF9AA3AF),
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1A1E25),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: filteredGyms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final gym = filteredGyms[index];
                    return _GymCard(
                      gym: gym,
                      favorite: favoriteGymIds.contains(gym.id),
                      onFavoriteToggle: () => ref
                          .read(userProfileProvider.notifier)
                          .toggleFavoriteGym(gym.id),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WallsScreen(gym: gym),
                          ),
                        );
                      },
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
}

class _GymCard extends ConsumerWidget {
  const _GymCard({
    required this.gym,
    required this.favorite,
    required this.onFavoriteToggle,
    required this.onTap,
  });

  final GymModel gym;
  final bool favorite;
  final VoidCallback onFavoriteToggle;
  final VoidCallback onTap;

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
              const Icon(Icons.location_city, color: Color(0xFFE9EDF5)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gym.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    if (gym.address.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        gym.address,
                        style: const TextStyle(color: Color(0xFF9AA3AF)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    FutureBuilder(
                      future: Future.wait([
                        repository.countWallsForGym(gym.id),
                        repository.countRoutesForGym(gym.id),
                      ]),
                      builder: (context, snapshot) {
                        final counts = snapshot.data ?? const [0, 0];
                        return Text(
                          '벽/섹터 ${counts[0]} · 도전루트 ${counts[1]} · 수정 ${_formatDate(gym.updatedAt)}',
                          style: const TextStyle(
                            color: Color(0xFF9AA3AF),
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorite ? '즐겨찾기 해제' : '즐겨찾기',
                onPressed: onFavoriteToggle,
                icon: Icon(
                  favorite ? Icons.star : Icons.star_border,
                  color: favorite ? Colors.amberAccent : Color(0xFF9AA3AF),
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

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
