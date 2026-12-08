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
import '../../tutorial/routine_tutorial.dart';
import '../../workout_result/streak_provider.dart';
import '../../workout_result/workout_result_screen.dart';

/// 홈 (2026-12-06 시안 N2 카드형)
/// - 걸음수 탭·걸음 로직은 뺌 (사용자 결정 2026-12-06). StepProvider·걸음 위젯 파일은 남겨 둠
/// - 맨 위 주황 추천 패널은 디자인만: 첫 번째 루틴을 보여줌 (서버에서 추천·마지막 운동 날짜를 받지 않음)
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
      // 홈 처음 들어옴 → 따라하기 (서버 퀘스트 '첫 루틴 만들기'가 진행 중일 때만)
      final auth = context.read<AuthProvider>();
      RoutineTutorial.instance
          .maybeAutoStart(TutorialKind.routine, auth.user?.uuid ?? '');
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoutineProvider>();
    final routines = provider.routines;
    return ColoredBox(
      color: N2.bg,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const N2Header(leading: _StreakChip()),
            Expanded(
              child: provider.isLoading
                  ? const Center(child: CircularProgressIndicator(color: N2.ink))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                      children: [
                        if (routines.isNotEmpty) ...[
                          _RecommendPanel(routine: routines.first),
                          const SizedBox(height: 18),
                        ],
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
                                  child: _RoutineCard(
                                      routine: routines[i], highlighted: true))
                              : _RoutineCard(routine: routines[i]),
                      ],
                    ),
            ),
          ],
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

/// 맨 위 주황 패널 (디자인만, 첫 번째 루틴)
class _RecommendPanel extends StatelessWidget {
  final RoutineModel routine;
  const _RecommendPanel({required this.routine});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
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
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 100),
                  child: Text(routine.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: N2.ink)),
                ),
                const SizedBox(height: 4),
                Text('${routine.exercises.length}개 운동',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B3F12))),
                const SizedBox(height: 14),
                // 진행 칸 6개 (디자인만, 의미는 아직 미정)
                Row(
                  children: [
                    for (var i = 0; i < 6; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 8,
                          decoration: N2.box(radius: 4, shadow: const []),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                PressBounce(
                  style: PressStyles.wood,
                  child: N2Button(
                    label: '시작하기',
                    onPressed: () =>
                        context.push('/routine/${routine.id}', extra: routine),
                  ),
                ),
              ],
            ),
          ),
          // 손을 들고 응원하는 미어캣 (패널 위로 튀어나옴)
          Positioned(
            right: 10,
            top: -44,
            child: IgnorePointer(
              child: Image.asset('assets/images/n2/meerkat_cheer.png',
                  height: 118),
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

  /// 위 추천 패널과 같은 루틴 = 진한 갈색 카드
  final bool highlighted;
  const _RoutineCard({required this.routine, this.highlighted = false});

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
    final title = highlighted ? N2.cream : N2.ink;
    final sub = highlighted ? const Color(0xFFD9BD95) : N2.inkSub;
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
              gradient: highlighted ? N2.brownCardGradient : N2.creamGradient,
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
