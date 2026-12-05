import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../routine/provider/routine_provider.dart';
import '../../routine/screens/routine_form_screen.dart';
import '../../currency/provider/currency_provider.dart';
import '../../../data/models/routine_model.dart';
import '../../step/step_provider.dart';
import '../../step/widgets/step_voyage_widget.dart';
import '../../auth/provider/auth_provider.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../tutorial/routine_tutorial.dart';

// 밝은 배경용 색 (2026-12-01 홈 흰 배경): 진한 갈색 글자, 크림색 카드
const _ink = Color(0xFF3B2414);
const _cream = Color(0xFFFFF3DF);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    RoutineTutorial.instance.showRoutineTab.addListener(_toRoutineTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoutineProvider>().loadRoutines();
      // 걸음이 서버에 저장되면 누적 걸음(내 정보)을 다시 받아옴
      final step = context.read<StepProvider>();
      final auth = context.read<AuthProvider>();
      step.onStepLogSaved = auth.refreshUser;
      // 자정이 지나면 오늘 받은 코인(하루 20개 한도)을 새로 불러와 받기 버튼을 다시 살림
      step.onDayChanged = context.read<CurrencyProvider>().load;
      step.init(owner: auth.user?.uuid ?? '');
      context.read<CurrencyProvider>().load();
      // 루틴 탭 처음 들어옴 → 따라하기 (서버 퀘스트 '첫 루틴 만들기'가 진행 중일 때만)
      RoutineTutorial.instance
          .maybeAutoStart(TutorialKind.routine, auth.user?.uuid ?? '');
    });
  }

  void _toRoutineTab() => _tabController.animateTo(0);

  @override
  void dispose() {
    RoutineTutorial.instance.showRoutineTab.removeListener(_toRoutineTab);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: SvgPicture.asset(
          'assets/images/ui/logo.svg',
          height: 28,
          fit: BoxFit.contain,
        ),
        centerTitle: false,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFF4A259),
          indicatorWeight: 2,
          labelColor: const Color(0xFFF4A259),
          unselectedLabelColor: _ink.withOpacity(0.4),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          tabs: const [
            Tab(text: '루틴'),
            Tab(text: '걸음수'),
          ],
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 흰 배경 (2026-12-01). 예전 그림 assets/images/ui/home_background/home_bg.png 은 남겨 둠
          const ColoredBox(color: Colors.white),
          TabBarView(
            controller: _tabController,
            children: const [
              _RoutineTab(),
              _StepTab(),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 루틴 탭 ──
class _RoutineTab extends StatelessWidget {
  const _RoutineTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoutineProvider>();

    return provider.isLoading
        ? const Center(child: CircularProgressIndicator(color: _ink))
        : provider.routines.isEmpty
        ? _buildEmpty(context)
        : _buildList(context, provider.routines);
  }

  Widget _buildEmpty(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, 48, 16, 24 + MediaQuery.of(context).viewPadding.bottom),
      children: [
        Icon(Icons.fitness_center, size: 64, color: _ink.withOpacity(0.3)),
        const SizedBox(height: 16),
        const Text('루틴을 추가해주세요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _ink)),
        const SizedBox(height: 8),
        Text('나만의 완벽한 운동 루틴을 만들어보세요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _ink.withOpacity(0.5))),
        const SizedBox(height: 28),
        const _NewRoutineButton(),
      ],
    );
  }

  Widget _buildList(BuildContext context, List<RoutineModel> routines) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 24 + MediaQuery.of(context).viewPadding.bottom),
      children: [
        // 첫 카드 = 운동 기록하기 따라하기가 가리킴
        for (var i = 0; i < routines.length; i++)
          i == 0
              ? TutorialTarget(
                  id: 'home_first_card', child: _RoutineCard(routine: routines[i]))
              : _RoutineCard(routine: routines[i]),
        const SizedBox(height: 4),
        const _NewRoutineButton(),
      ],
    );
  }
}

/// 목록 맨 아래 '+ 새 루틴' (예전 오른쪽 아래 둥근 + 버튼 자리 이동, 따라하기 'home_fab'도 여기)
class _NewRoutineButton extends StatelessWidget {
  const _NewRoutineButton();

  @override
  Widget build(BuildContext context) {
    return TutorialTarget(
      id: 'home_fab',
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            context.read<RoutineProvider>().clearSelected();
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RoutineFormScreen()),
            );
            if (!context.mounted) return;
            context.read<RoutineProvider>().loadRoutines();
          },
          child: CustomPaint(
            painter: _DashedBorder(color: _ink.withOpacity(0.25), radius: 16),
            child: const SizedBox(
              height: 64,
              child: Center(
                child: Text('+ 새 루틴',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 점선 테두리
class _DashedBorder extends CustomPainter {
  final Color color;
  final double radius;
  _DashedBorder({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75;
    final rrect = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), Radius.circular(radius));
    for (final m in (Path()..addRRect(rrect)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, (d + 6).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) =>
      old.color != color || old.radius != radius;
}

// ── 걸음수 탭 ──
class _StepTab extends StatelessWidget {
  const _StepTab();

  @override
  Widget build(BuildContext context) {
    final step = context.watch<StepProvider>();
    final currency = context.watch<CurrencyProvider>();
    // 하루 상한(운동 + 걸음 합산)에 걸리면 받을 수 있는 코인은 남은 한도까지만
    final capped = currency.isCapped;
    final claimable = step.claimableCoins.clamp(0, currency.remainingToday);
    final canPress = claimable > 0 && !step.isLoading;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          // 걸음수 항해 (누적/오늘 걸음수 + 배 + 트랙)
          const StepVoyageWidget(),

          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _ink.withOpacity(0.12), width: 1.75),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('받을 수 있는 코인',
                        style: TextStyle(fontSize: 14, color: _ink.withOpacity(0.5))),
                    Row(children: [
                      const Text('👟', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 4),
                      Text('$claimable개',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF42A5F5))),
                    ]),
                  ],
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('오늘 신발코인',
                            style: TextStyle(fontSize: 12, color: _ink.withOpacity(0.4))),
                        Text('${currency.todayShoeCoin} / ${currency.dailyCap}개',
                            style: TextStyle(fontSize: 12, color: _ink.withOpacity(0.4))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: currency.dailyCap > 0
                            ? currency.todayShoeCoin / currency.dailyCap
                            : 0,
                        minHeight: 8,
                        backgroundColor: _ink.withOpacity(0.1),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFF42A5F5)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('운동 + 걸음수 합산',
                        style: TextStyle(fontSize: 11, color: _ink.withOpacity(0.3))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: PressBounce(style: PressStyles.reward, child: ElevatedButton(
              onPressed: canPress
                  ? () => _onClaim(context, step, currency)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF42A5F5),
                foregroundColor: Colors.white,
                disabledBackgroundColor: _ink.withOpacity(0.1),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: step.isLoading
                  ? const SizedBox(
                  width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(
                  capped
                      ? '오늘 최대치(${currency.dailyCap}개)를 모두 받았어요'
                      : claimable > 0
                          ? '👟 신발코인 $claimable개 받기'
                          : '1,000보 이상 걸으면 받을 수 있어요',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            )),
          ),
          if (step.error != null) ...[
            const SizedBox(height: 12),
            Text(step.error!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
          ],
          if (step.permissionDenied)
            TextButton(
              onPressed: step.requestPermissionAgain,
              child: const Text('권한 허용하기',
                  style: TextStyle(color: Color(0xFF42A5F5), fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Future<void> _onClaim(BuildContext context, StepProvider step, CurrencyProvider currency) async {
    final result = await step.claimReward();
    if (!context.mounted) return;
    if (result != null && result.success) {
      currency.load();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('👟 신발코인 ${result.grantedCoins}개를 받았어요!'),
        backgroundColor: const Color(0xFF42A5F5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: const Duration(seconds: 2),
      ));
    } else if (result != null) {
      // 서버가 거절 — 화면의 재화 정보가 늦게 갱신돼 상한을 모르고 누른 경우 등
      currency.load();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('오늘 받을 수 있는 신발코인(${result.dailyCap}개)을 모두 받았어요.'),
        backgroundColor: const Color(0xFF616161),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: const Duration(seconds: 2),
      ));
    }
  }
}

// ── 루틴 카드 ──
class _RoutineCard extends StatelessWidget {
  final RoutineModel routine;
  const _RoutineCard({required this.routine});

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    // 따라하기에서 방금 만든 루틴이면 튜토리얼이 가리킴
    return routine.id == RoutineTutorial.instance.routineId
        ? TutorialTarget(id: 'home_card', child: card)
        : card;
  }

  /// 루틴에 넣어 둔 운동 이름: 3개까지는 다, 넘으면 앞 2개 + '외 N개'
  String _exerciseText() {
    final ex = [...routine.exercises]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (ex.isEmpty) return '운동을 추가해 주세요';
    final names = ex.map((e) => e.exerciseName).toList();
    if (names.length <= 3) return names.join(' · ');
    return '${names.take(2).join(' · ')} 외 ${names.length - 2}개';
  }

  /// 길게 누르기 = 수정 / 삭제 (예전 ⋮ 메뉴)
  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFFF3DF),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(routine.name,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _ink)),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: _ink),
              title: const Text('수정', style: TextStyle(color: _ink, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(sheet);
                context.read<RoutineProvider>().setSelectedFromRoutine(routine);
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RoutineFormScreen(routine: routine)),
                );
                if (!context.mounted) return;
                context.read<RoutineProvider>().loadRoutines();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('삭제', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(sheet);
                _showDeleteDialog(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/routine/${routine.id}', extra: routine),
          onLongPress: () => _showMenu(context),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
            decoration: BoxDecoration(
              // 걸음 카드와 같은 파스텔 크림 + 옅은 테두리 (2026-12-02 사용자 요청)
              color: _cream,
              borderRadius: BorderRadius.circular(16),
              // 정보 카드 규칙 (2026-12-02 사용자 결정): 옅은 갈색 1.75
              border: Border.all(color: _ink.withOpacity(0.12), width: 1.75),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(routine.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16, color: _ink)),
                      const SizedBox(height: 3),
                      Text(_exerciseText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: _ink.withOpacity(0.6))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _ink.withOpacity(0.45), size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1225),
        title: const Text('루틴 삭제', style: TextStyle(color: Colors.white)),
        content: const Text('삭제된 루틴은 복구할 수 없습니다.\n정말 삭제하시겠습니까?',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<RoutineProvider>().deleteRoutine(routine.id);
            },
            child: const Text('삭제', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}