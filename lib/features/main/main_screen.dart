import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/guest/guest_gate.dart';
import '../../core/analytics/analytics.dart';
import 'package:provider/provider.dart';
import '../home/screens/home_screen.dart';
import '../character/screens/character_screen.dart';
import '../settings/screens/settings_screen.dart';
import '../planet/screens/planet_screen.dart';
import '../../core/view_mode/view_mode_provider.dart';
import '../adventure/widgets/pending_battle_dialog.dart';
import 'provider/main_provider.dart';
import '../auth/provider/auth_provider.dart';
import '../../core/push/push_service.dart';
import '../../core/widgets/press_bounce.dart';
import '../../core/update/app_update.dart';
import '../../core/widgets/n2.dart';
import '../quest/provider/quest_provider.dart';
import '../holly/provider/holly_provider.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const _screens = [
    HomeScreen(),
    PlanetScreen(),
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
      context.read<HollyProvider>().load(); // 드롭세트 숨김 등 (운동 기록 화면에서 씀)
      // 집중모드는 운동만 → 미수령 배틀 팝업 끔 (공지는 띄움, 사용자 결정 2026-12-08)
      if (!context.read<ViewModeProvider>().isFocus &&
          !context.read<AuthProvider>().isGuest) {
        await checkPendingBattleAndPrompt(context);
      }
      if (mounted) await AppUpdate.showNoticeIfNew(context);
    });
    // 푸시 알림: 권한 요청 + 공지·이벤트 토픽 맞추기
    PushService.onLoggedIn(
        marketingAgreed: context.read<AuthProvider>().marketingAgreed);
  }

  // 뒤로가기 (사용자 결정 2026-12-26, B안): 다른 탭이면 홈 탭으로,
  // 홈 탭이면 "한 번 더 누르면 종료돼요" → 2초 안에 또 누르면 앱 종료
  DateTime? _lastBack;

  void _onBack() {
    final main = context.read<MainProvider>();
    final focus = context.read<ViewModeProvider>().isFocus;
    if (!focus && main.currentIndex != 0) {
      main.setIndex(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null &&
        now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('뒤로 버튼을 한 번 더 누르면 종료돼요'),
        duration: Duration(seconds: 2),
      ));
  }

  static const _tabNames = [
    'tab_home',
    'tab_adventure',
    'tab_character',
    'tab_settings'
  ];

  // 하단 탭도 화면 하나로 셈 (이 화면이 맨 위에 있을 때만)
  void _trackTab(String name) {
    AnalyticsObserver.mainTabName = name;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent ?? false) Analytics.screen(name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final main = context.watch<MainProvider>();
    // 집중모드 = 홈(집중모드 홈)만, 하단 바 없음
    final focus = context.watch<ViewModeProvider>().isFocus;
    final index = focus ? 0 : main.currentIndex;
    _trackTab(focus ? 'focus_home' : _tabNames[index]);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: N2.bg,
        // 안 보이는 탭도 살아 있으므로, 지금 보는 탭만 애니메이션을 켬 (배터리 절약)
        body: Stack(
          children: [
            IndexedStack(
              index: index,
              children: [
                for (var i = 0; i < _screens.length; i++)
                  TickerMode(enabled: i == index, child: _screens[i]),
              ],
            ),
          ],
        ),
        bottomNavigationBar: focus
            ? null
            : _BottomBar(
                currentIndex: main.currentIndex,
                onTap: (i) {
                  // 게스트는 운동 기록만: 모험·캐릭터 탭은 구글 연결 안내 (2026-12-28)
                  if ((i == 1 || i == 2) && context.read<AuthProvider>().isGuest) {
                    showGuestBlockedDialog(context);
                    return;
                  }
                  main.setIndex(i);
                },
              ),
      ),
    );
  }
}

/// 하단 탭 (2026-12-06 시안 N2): 어두운 회갈색 바, 고른 칸만 밝고 아이콘이 위로 튀어나옴 + 이름
class _BottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _BottomBar({
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    _BarItem(icon: 'assets/images/n2/nav_home.png', label: '홈', size: 44),
    _BarItem(
        icon: 'assets/images/n2/nav_adventure_compass.png',
        label: '모험',
        size: 40),
    _BarItem(
        icon: 'assets/images/n2/nav_character_face.png',
        label: '캐릭터',
        size: 46),
    _BarItem(
        icon: 'assets/images/n2/nav_settings_gear.png', label: '설정', size: 42),
  ];

  @override
  Widget build(BuildContext context) {
    // 캐릭터 탭 빨간 점 = 받을 퀘스트 보상이 있음
    final questDot = context.watch<QuestProvider>().hasClaimable;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3E2F2B), Color(0xFF2F2321)],
        ),
        border: Border(top: BorderSide(color: N2.line, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 74,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: List.generate(_items.length, (i) {
              final selected = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  behavior: HitTestBehavior.opaque,
                  child: _Cell(
                    item: _items[i],
                    selected: selected,
                    first: i == 0,
                    dot: i == 2 && questDot, // 캐릭터 칸 (2026-12-08 AI 탭 빼서 4칸)
                    popKey: ValueKey('tab$i'),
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

class _Cell extends StatelessWidget {
  final _BarItem item;
  final bool selected;
  final bool first;
  final bool dot;
  final Key popKey;
  const _Cell({
    required this.item,
    required this.selected,
    required this.first,
    required this.dot,
    required this.popKey,
  });

  @override
  Widget build(BuildContext context) {
    final top = selected ? const Color(0xFFC4ACAA) : const Color(0xFF86716D);
    final base = selected ? const Color(0xFFA88F8E) : const Color(0xFF6E5B57);
    final icon = Image.asset(item.icon, width: item.size, fit: BoxFit.contain);
    final shadowed = icon;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, base, base],
          stops: const [0, 0.4, 1],
        ),
        border: first
            ? null
            : const Border(
                left: BorderSide(color: Color(0xFF4A3226), width: 1)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 칸 위쪽 밝은 줄: 아이콘보다 먼저 그려서 아이콘 뒤에 깔림
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 4,
            child: ColoredBox(
                color: Colors.white.withOpacity(selected ? 0.32 : 0.2)),
          ),
          if (selected)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 고른 칸: 아이콘이 위로 18 튀어나오고 1.2배
                Transform.translate(
                  offset: const Offset(0, -14),
                  child: PressPop(
                    key: popKey,
                    style: PressStyles.tab,
                    child: Transform.scale(scale: 1.2, child: shadowed),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -12),
                  child: _OutlinedLabel(item.label),
                ),
              ],
            )
          else
            shadowed,
          if (dot)
            Positioned(
              top: 6,
              right: 10,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.3, -0.3),
                    colors: [
                      Color(0xFFFF8A8E),
                      Color(0xFFE5484D),
                      Color(0xFFB8283A)
                    ],
                    stops: [0, 0.55, 1],
                  ),
                  border: Border.all(color: const Color(0xFFFFF6E8), width: 2),
                  boxShadow: const [BoxShadow(color: N2.line, spreadRadius: 1)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 흰 글씨 + 진한 갈색 테두리 (시안 text-shadow 8방향)
class _OutlinedLabel extends StatelessWidget {
  final String text;
  const _OutlinedLabel(this.text);
  static const double fontSize = 15;

  @override
  Widget build(BuildContext context) {
    final style =
        TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, height: 1.1);
    return Stack(
      children: [
        Text(text,
            style: style.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 3
                  ..strokeJoin = StrokeJoin.round
                  ..color = N2.ink)),
        Text(text, style: style.copyWith(color: Colors.white)),
      ],
    );
  }
}

class _BarItem {
  final String icon;
  final String label;
  final double size;
  const _BarItem({required this.icon, required this.label, required this.size});
}
