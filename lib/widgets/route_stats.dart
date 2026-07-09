import 'package:flutter/material.dart';

import '../models/hold.dart';

class RouteHoldStats {
  RouteHoldStats.fromHolds(List<HoldPoint> holds)
    : total = holds.length,
      start = holds.where((hold) => hold.type == HoldType.start).length,
      top = holds.where((hold) => hold.type == HoldType.top).length,
      hand = holds.where((hold) => hold.hand).length,
      foot = holds.where((hold) => hold.foot).length,
      match = holds.where((hold) => hold.match).length;

  final int total;
  final int start;
  final int top;
  final int hand;
  final int foot;
  final int match;

  bool get missingRecommendedMarks => start < 1 || top < 1;
}

class RouteStatsWrap extends StatelessWidget {
  const RouteStatsWrap({
    super.key,
    required this.stats,
    this.compact = false,
    this.showLabels = true,
  });

  final RouteHoldStats stats;
  final bool compact;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final items = [
      _StatItem('Holds', '홀드', stats.total),
      _StatItem('Start', 'START', stats.start),
      _StatItem('Top', 'TOP', stats.top),
      _StatItem('Hand', '손', stats.hand),
      _StatItem('Foot', '발', stats.foot),
      _StatItem('Match', '매치', stats.match),
    ];

    return Wrap(
      spacing: compact ? 6 : 8,
      runSpacing: compact ? 6 : 8,
      children: items.map((item) {
        return _StatChip(
          label: showLabels ? item.koreanLabel : item.shortLabel,
          value: item.value,
          compact: compact,
        );
      }).toList(),
    );
  }
}

class RouteSummaryPanel extends StatelessWidget {
  const RouteSummaryPanel({
    super.key,
    required this.name,
    required this.grade,
    required this.stats,
    this.color,
  });

  final String name;
  final String grade;
  final RouteHoldStats stats;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final routeName = name.trim().isEmpty ? '새 루트' : name.trim();
    final routeGrade = grade.trim().isEmpty ? '난이도 미정' : grade.trim();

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
            Row(
              children: [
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
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    routeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9EDF5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    routeGrade,
                    style: const TextStyle(
                      color: Color(0xFF111318),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            RouteStatsWrap(stats: stats, compact: true),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.compact,
  });

  final String label;
  final int value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF252A32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFF3A414C)),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          color: const Color(0xFFD5DAE3),
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatItem {
  const _StatItem(this.shortLabel, this.koreanLabel, this.value);

  final String shortLabel;
  final String koreanLabel;
  final int value;
}
