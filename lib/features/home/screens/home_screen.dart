import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../routine/provider/routine_provider.dart';
import '../../routine/screens/routine_form_screen.dart';
import '../../currency/provider/currency_provider.dart';
import '../../../data/models/routine_model.dart';
import '../../auth/provider/auth_provider.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/max_width.dart';
import '../../tutorial/routine_tutorial.dart';
import '../../workout_result/streak_provider.dart';
import '../../workout_result/workout_result_screen.dart';
import '../../holly/screens/holly_screen.dart';
import '../../../core/view_mode/view_mode_provider.dart';
import '../widgets/focus_home.dart';

/// 홈 (2026-12-06 시안 N2 카드형)
/// - 걸음수 탭·걸음 로직은 뺌 (사용자 결정 2026-12-06). StepProvider·걸음 위젯 파일은 남겨 둠
/// - 맨 위 주황 패널 = '막히면 홀리에게' + 홀리와 대화하기 (2026-12-08 시안 focus_holly. 홀리는 아직 시안만)
/// - 진한 갈색 강조 카드는 뺌 (사용자 결정 2026-12-08)
/// - 집중모드면 FocusHome (흰·파랑, 홀리·코인 없음)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoutineProvider>().loadRoutines();
      context.read<CurrencyProvider>().load();
      context.read<StreakProvider>().load();
      // 홈 처음 들어옴 → 따라하기 (서버 퀘스트 '첫 루틴 만들기'가 진행 중일 때만). 집중모드는 끔
      if (context.read<ViewModeProvider>().isFocus) return;
      final auth = context.read<AuthProvider>();
      RoutineTutorial.instance
          .maybeAutoStart(TutorialKind.routine, auth.user?.uuid ?? '');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<ViewModeProvider>().isFocus) return const FocusHome();
    final provider = context.watch<RoutineProvider>();
    final routines = provider.routines;
    return ColoredBox(
      color: N2.bg,
      child: SafeArea(
        bottom: false,
        child: MaxWidth(
          child: Column(
          children: [
            const N2Header(leading: _StreakChip()),
            Expanded(
              child: provider.isLoading
                  ? const Center(child: CircularProgressIndicator(color: N2.ink))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                      children: [
                        const _HollyPanel(),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Text('내 루틴 ${routines.length}',
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: N2.ink)),
                            const Spacer(),
                            const _NewRoutineButton(),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (routines.isEmpty) _empty(),
                        for (var i = 0; i < routines.length; i++)
                          // 첫 카드 = 운동 기록하기 따라하기가 가리킴
                          i == 0
                              ? TutorialTarget(
                                  id: 'home_first_card',
                                  child: _RoutineCard(routine: routines[i]))
                              : _RoutineCard(routine: routines[i]),
                      ],
                    ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _empty() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      decoration: N2.box(shadow: N2.softShadow),
      child: const Column(
        children: [
          Text('루틴을 추가해주세요',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: N2.ink)),
          SizedBox(height: 6),
          Text('오른쪽 위 + 새 루틴으로 나만의 운동 루틴을 만들어보세요.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: N2.inkSub)),
        ],
      ),
    );
  }
}

/// 맨 위 주황 패널: '막히면 홀리에게' + [홀리와 대화하기] (미어캣이 패널 위로 튀어나옴)
class _HollyPanel extends StatelessWidget {
  const _HollyPanel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
            decoration: N2.box(
              gradient: N2.orangeGradient,
              radius: 22,
              shadow: const [
                BoxShadow(
                    color: Color(0x295A3A20), offset: Offset(0, 3), blurRadius: 8),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(right: 96),
                  // 폭이 좁으면(아주 작은 폰) 잘리지 않고 칸에 맞게 작아짐
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('막히면 홀리에게',
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: N2.ink)),
                  ),
                ),
                const SizedBox(height: 18),
                PressBounce(
                  style: PressStyles.wood,
                  child: N2Button(
                    label: '홀리와 대화하기',
                    kind: N2ButtonKind.dark,
                    height: 54,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HollyScreen()),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, size: 20, color: N2.cream),
                        SizedBox(width: 8),
                        Text('홀리와 대화하기',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700, color: N2.cream)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            top: -46,
            child: IgnorePointer(
              child: Image.asset('assets/images/n2/meerkat_cheer.png', height: 116),
            ),
          ),
        ],
      ),
    );
  }
}

/// 왼쪽 위 🔥 N일 = 연속 운동. 누르면 운동 결과(통계·리포트)
class _StreakChip extends StatelessWidget {
  const _StreakChip();

  @override
  Widget build(BuildContext context) {
    final days = context.watch<StreakProvider>().streakDays;
    return PressBounce(
      style: PressStyles.round,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WorkoutResultScreen()),
        ),
        child: Container(
          height: 32,
          padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
          decoration: N2.box(radius: 16, shadow: const []),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              N2.svg(N2.flameSvg, 24),
              const SizedBox(width: 4),
              Text('$days',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
              const SizedBox(width: 2),
              const Text('일',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w500, color: N2.inkSub)),
            ],
          ),
        ),
      ),
    );
  }
}

/// '+ 새 루틴' (따라하기 'home_fab'도 여기)
class _NewRoutineButton extends StatelessWidget {
  const _NewRoutineButton();

  @override
  Widget build(BuildContext context) {
    return TutorialTarget(
      id: 'home_fab',
      child: PressBounce(
        style: PressStyles.round,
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
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: N2.box(radius: 10, shadow: const []),
            child: const Text('+ 새 루틴',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: N2.ink)),
          ),
        ),
      ),
    );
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

  /// 길게 누르기 = 수정 / 삭제
  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: N2.creamLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Text(routine.name,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 16, color: N2.ink)),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: N2.ink),
              title: const Text('수정',
                  style: TextStyle(color: N2.ink, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(sheet);
                context.read<RoutineProvider>().setSelectedFromRoutine(routine);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => RoutineFormScreen(routine: routine)),
                );
                if (!context.mounted) return;
                context.read<RoutineProvider>().loadRoutines();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: N2.red),
              title: const Text('삭제',
                  style: TextStyle(color: N2.red, fontWeight: FontWeight.w600)),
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
    const title = N2.ink;
    const sub = N2.inkSub;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/routine/${routine.id}', extra: routine),
          onLongPress: () => _showMenu(context),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: N2.box(
              gradient: N2.creamGradient,
              shadow: N2.softShadow,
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
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: title)),
                      const SizedBox(height: 2),
                      Text(_exerciseText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: sub)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(Icons.chevron_right_rounded, color: title, size: 24),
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
        backgroundColor: N2.creamLight,
        title: const Text('루틴 삭제',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        content: const Text('삭제된 루틴은 복구할 수 없습니다.\n정말 삭제하시겠습니까?',
            style: TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<RoutineProvider>().deleteRoutine(routine.id);
            },
            child: const Text('삭제', style: TextStyle(color: N2.red)),
          ),
        ],
      ),
    );
  }
}
