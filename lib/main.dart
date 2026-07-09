import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/simulation/body_info_sheet.dart';
import 'features/simulation/simulation_screen.dart';
import 'screens/gyms_screen.dart';
import 'screens/home_screen.dart';
import 'screens/routes_list_screen.dart';
import 'viewmodels/user_profile_provider.dart';

void main() {
  runApp(const ProviderScope(child: BoulderAIApp()));
}

class BoulderAIApp extends StatelessWidget {
  const BoulderAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Boulder AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.orangeAccent,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF111318),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1A1E25),
          labelStyle: const TextStyle(color: Color(0xFF9AA3AF)),
          hintStyle: const TextStyle(color: Color(0xFF8A93A0)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF303744)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE9EDF5)),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
        ),
        useMaterial3: true,
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _pages = [
    HomeScreen(),
    GymsScreen(),
    RoutesListScreen(title: '도전루트'),
    SimulationScreen(),
    _MyPageScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        backgroundColor: const Color(0xFF151920),
        indicatorColor: const Color(0xFFE9EDF5),
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_city_outlined),
            selectedIcon: Icon(Icons.location_city),
            label: '암장',
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag),
            label: '도전루트',
          ),
          NavigationDestination(
            icon: Icon(Icons.accessibility_new_outlined),
            selectedIcon: Icon(Icons.accessibility_new),
            label: '시뮬레이션',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '마이페이지',
          ),
        ],
      ),
    );
  }
}

class _MyPageScreen extends ConsumerWidget {
  const _MyPageScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final apeIndex = profile.apeIndex;

    return Scaffold(
      backgroundColor: const Color(0xFF111318),
      appBar: AppBar(
        title: const Text('마이페이지'),
        backgroundColor: const Color(0xFF111318),
        foregroundColor: const Color(0xFFE9EDF5),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _InfoSection(
            title: '내정보',
            lines: const ['프로필과 기본 정보를 표시할 예정입니다.'],
            trailing: FilledButton.icon(
              onPressed: () => showBodyInfoSheet(context, ref),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(profile.hasBodyInfo ? '신체 정보 수정' : '신체 정보 입력'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE9EDF5),
                foregroundColor: const Color(0xFF111318),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _InfoSection(
            title: '신체 정보',
            lines: [
              '키: ${_formatCm(profile.heightCm)}',
              '팔 길이/윙스팬: ${_formatCm(profile.armSpanCm)}',
              '다리 길이: ${_formatCm(profile.legLengthCm)}',
              'Ape Index: ${apeIndex == null ? '미입력' : '${apeIndex >= 0 ? '+' : ''}${apeIndex.toStringAsFixed(1)} cm'}',
              '볼트 구멍 간격: ${_formatCm(profile.boltHoleSpacingCm)}',
            ],
          ),
          const SizedBox(height: 12),
          const _InfoSection(title: '즐겨찾기 암장', lines: ['즐겨찾기한 암장을 모아볼 예정입니다.']),
          const SizedBox(height: 12),
          const _InfoSection(
            title: '내가 만든 도전루트',
            lines: ['내 도전루트 목록과 연결할 예정입니다.'],
          ),
          const SizedBox(height: 12),
          const _InfoSection(title: '클리어 기록', lines: ['완등 기록 기능을 준비 중입니다.']),
        ],
      ),
    );
  }

  String _formatCm(double? value) {
    if (value == null) return '미입력';
    if (value == value.roundToDouble()) return '${value.round()} cm';
    return '${value.toStringAsFixed(1)} cm';
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.lines, this.trailing});

  final String title;
  final List<String> lines;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1E25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF303744)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  line,
                  style: const TextStyle(
                    color: Color(0xFFD5DAE3),
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
