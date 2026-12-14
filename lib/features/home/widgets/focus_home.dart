import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/view_mode/view_mode_provider.dart';
import '../../../core/widgets/focus_ui.dart';
import '../../../data/models/routine_model.dart';
import '../../routine/provider/routine_provider.dart';
import '../../routine/screens/routine_form_screen.dart';

/// 집중모드 홈 (시안 focus/01_home, 2026-12-08)
/// - 하단 바·홀리·코인·연속 운동 없음. 오른쪽 위 '● 집중모드' → 원래 모드로 돌아가기 팝업
/// - 루틴 목록은 기본 홈과 같은 기능 (누르면 상세, 길게 누르면 수정·삭제, + 새 루틴)
class FocusHome extends StatelessWidget {
  const FocusHome({super.key});

  Future<void> _askReturn(BuildContext context) async {
    final ok = await showFocusDialog(
      context,
      title: '원래 모드로 돌아갈까요?',
      message: '홀리와 코인, 하단 바가 다시 보여요.\n운동 기록은 그대로 남아 있어요.',
      cancel: '집중모드 유지',
      ok: '원래 모드로',
      icon: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(color: Color(0xFFFFF1E6), shape: BoxShape.circle),
        child: const Icon(Icons.local_fire_department_rounded,
            size: 30, color: Color(0xFFFF7A2F)),
      ),
    );
    if (ok == true && context.mounted) {
      context.read<ViewModeProvider>().setFocus(false);
    }
  }

  Future<void> _newRoutine(BuildContext context) async {
    context.read<RoutineProvider>().clearSelected();
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const RoutineFormScreen()));
    if (context.mounted) context.read<RoutineProvider>().loadRoutines();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoutineProvider>();
    final routines = provider.routines;
    return ColoredBox(
      color: F.bg,
      child: Column(
        children: [
          // 머리 칸: 홈 · ● 집중모드
          Container(
            color: F.card,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                child: Row(children: [
                  Text('홈', style: F.t(22, weight: FontWeight.w700)),
                  const Spacer(),
                  FocusPill(
                    '집중모드',
                    onTap: () => _askReturn(context),
                    leading: Container(
                        width: 7,
                        height: 7,
                        decoration:
                            const BoxDecoration(color: F.blue, shape: BoxShape.circle)),
                  ),
                ]),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator(color: F.blue))
                : ListView(
                    padding: EdgeInsets.fromLTRB(
                        12, 16, 12, 24 + MediaQuery.of(context).viewPadding.bottom),
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                        decoration: F.cardBox(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              Text('내 루틴 ', style: F.t(19, weight: FontWeight.w700)),
                              Text('${routines.length}',
                                  style: F.t(19, weight: FontWeight.w700, color: F.blue)),
                              const Spacer(),
                              FocusPill('+ 새 루틴',
                                  blue: true, onTap: () => _newRoutine(context)),
                            ]),
                            const SizedBox(height: 12),
                            const Divider(height: 1, color: F.line),
                            if (routines.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 32),
                                child: Column(children: [
                                  Text('루틴을 추가해주세요',
                                      style: F.t(16, weight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  Text('+ 새 루틴으로 나만의 운동 루틴을 만들어보세요.',
                                      style: F.t(13, color: F.sub)),
                                ]),
                              ),
                            for (var i = 0; i < routines.length; i++)
                              _FocusRoutineRow(
                                  routine: routines[i], last: i == routines.length - 1),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _FocusRoutineRow extends StatelessWidget {
  final RoutineModel routine;
  final bool last;
  const _FocusRoutineRow({required this.routine, required this.last});

  /// 기본 홈과 같은 규칙: 3개까지 다, 넘으면 앞 2개 + '외 N개'
  String _exerciseText() {
    final ex = [...routine.exercises]..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (ex.isEmpty) return '운동을 추가해 주세요';
    final names = ex.map((e) => e.exerciseName).toList();
    if (names.length <= 3) return names.join(' · ');
    return '${names.take(2).join(' · ')} 외 ${names.length - 2}개';
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: F.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Text(routine.name, style: F.t(17, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: F.ink),
              title: Text('수정', style: F.t(16, weight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(sheet);
                context.read<RoutineProvider>().setSelectedFromRoutine(routine);
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => RoutineFormScreen(routine: routine)));
                if (context.mounted) context.read<RoutineProvider>().loadRoutines();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: F.red),
              title: Text('삭제', style: F.t(16, weight: FontWeight.w600, color: F.red)),
              onTap: () async {
                Navigator.pop(sheet);
                final ok = await showFocusDialog(
                  context,
                  title: '루틴을 삭제할까요?',
                  message: '삭제된 루틴은 복구할 수 없어요.\n운동 기록은 그대로 남아 있어요.',
                  cancel: '취소',
                  ok: '삭제',
                );
                if (ok == true && context.mounted) {
                  context.read<RoutineProvider>().deleteRoutine(routine.id);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/routine/${routine.id}', extra: routine),
      onLongPress: () => _showMenu(context),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: F.line)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(routine.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.t(17, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_exerciseText(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.t(14, color: F.sub)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text('${routine.exercises.length}개', style: F.t(14, color: F.sub)),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, size: 22, color: F.faint),
        ]),
      ),
    );
  }
}
