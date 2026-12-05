import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../home/screens/home_screen.dart';
import '../character/screens/character_screen.dart';
import '../settings/screens/settings_screen.dart';
import '../planet/screens/planet_screen.dart';
import '../routine/screens/workout_history_screen.dart';
import '../adventure/widgets/pending_battle_dialog.dart';
import 'provider/main_provider.dart';
import '../auth/provider/auth_provider.dart';
import '../../core/push/push_service.dart';
import '../../core/widgets/press_bounce.dart';
import '../../core/update/app_update.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const _screens = [
    HomeScreen(),
    PlanetScreen(),
    WorkoutHistoryScreen(isTab: true), // 2026-12-02 홈의 '전체 운동 기록 보기'를 탭으로
    CharacterScreen(),
    SettingsScreen(),
  ];

  @override
  void dispose() {
    AppUpdate.setHomeReady(false);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // 앱을 켰을 때(로그인 직후 포함) 끝까지 보지 않고 나간 배틀이 있으면 이어하기 팝업
    // 그다음 관리자 사이트 공지가 새로 있으면 팝업 1번 (2026-12-05)
    AppUpdate.setHomeReady(true);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await checkPendingBattleAndPrompt(context);
      if (mounted) await AppUpdate.showNoticeIfNew(context);
    });
    // 푸시 알림: 권한 요청 + 공지·이벤트 토픽 맞추기
    PushService.onLoggedIn(
        marketingAgreed: context.read<AuthProvider>().marketingAgreed);
  }

  @override
  Widget build(BuildContext context) {
    final main = context.watch<MainProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFF0e0a1a),
      // 안 보이는 탭도 살아 있으므로, 지금 보는 탭만 애니메이션을 켬 (배터리 절약)
      body: Stack(
        children: [
          IndexedStack(
            index: main.currentIndex,
            children: [
              for (var i = 0; i < _screens.length; i++)
                TickerMode(enabled: i == main.currentIndex, child: _screens[i]),
            ],
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        currentIndex: main.currentIndex,
        onTap: main.setIndex,
      ),
    );
  }
}

/// 하단 탭 (2026-12-01 새 아이콘): 네 칸 모두 아이콘 위·이름 아래. 고른 탭만 주황 정사각형 버튼
class _BottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _BottomBar({
    required this.currentIndex,
    required this.onTap,
  });

  static const _brown = Color(0xFF3B2414);

  static const _items = [
    _BarItem(icon: 'assets/images/nav/nav_home.png', label: '홈'),
    _BarItem(icon: 'assets/images/nav/nav_adventure.png', label: '모험'),
    // 기록 아이콘 그림이 아직 없어 기본 아이콘 (그림이 오면 icon 경로로 바꾸기)
    _BarItem(iconData: Icons.event_note_rounded, label: '기록'),
    _BarItem(icon: 'assets/images/nav/nav_character.png', label: '캐릭터'),
    _BarItem(icon: 'assets/images/nav/nav_settings.png', label: '설정'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        // 크림색 바 (2026-12-01)
        color: const Color(0xFFFFF3DF),
        border: Border(
          top: BorderSide(color: _brown.withOpacity(0.15), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final isSelected = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  behavior: HitTestBehavior.opaque,
                  child: Center(
                    child: isSelected
                        // 새로 고른 탭 버튼만 한 번 통 튐
                        ? PressPop(
                            key: ValueKey('tab$i'),
                            style: PressStyles.tab,
                            child: _SquareButton(item: item),
                          )
                        : _TabContent(item: item, selected: false),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// 아이콘(위) + 이름(아래)
class _TabContent extends StatelessWidget {
  final _BarItem item;
  final bool selected;
  const _TabContent({required this.item, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        item.icon != null
            ? Image.asset(item.icon!, width: 30, height: 30, fit: BoxFit.contain)
            : Icon(item.iconData, size: 30, color: _BottomBar._brown),
        const SizedBox(height: 2),
        Text(
          item.label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? _BottomBar._brown
                : _BottomBar._brown.withOpacity(0.55),
          ),
        ),
      ],
    );
  }
}

/// 고른 탭: 주황 정사각형 버튼 (진한 갈색 테두리, 위쪽이 밝은 주황)
class _SquareButton extends StatelessWidget {
  final _BarItem item;
  const _SquareButton({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        // 누르는 버튼 규칙 (2026-12-02 사용자 결정): 진한 갈색 1.75
        border: Border.all(color: _BottomBar._brown, width: 1.75), // 2026-12-02 검은색 (예전 진한 갈색 #3B2414)
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // 브랜드 색 #F4A259 (위쪽만 살짝 밝게)
          colors: [Color(0xFFF8BC85), Color(0xFFF4A259), Color(0xFFF4A259)],
          stops: [0, 0.5, 1],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), offset: Offset(0, 2), blurRadius: 3),
        ],
      ),
      child: _TabContent(item: item, selected: true),
    );
  }
}

class _BarItem {
  final String? icon;
  final IconData? iconData;
  final String label;
  const _BarItem({this.icon, this.iconData, required this.label});
}
