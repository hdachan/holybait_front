import 'package:flutter/material.dart';
import '../../../core/widgets/reorder_proxy.dart';
import 'package:provider/provider.dart';
import '../provider/routine_provider.dart';
import '../../quest/provider/quest_provider.dart';
import '../../../data/models/routine_model.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../core/widgets/focus_ui.dart';
import 'exercise_pick_screen.dart';
import '../../tutorial/routine_tutorial.dart';
import '../../../core/widgets/max_width.dart';

/// 새로운 루틴 / 루틴 수정 (2026-12-07 시안 N2 routine_add 01)
class RoutineFormScreen extends StatefulWidget {
  final RoutineModel? routine;

  const RoutineFormScreen({super.key, this.routine});

  @override
  State<RoutineFormScreen> createState() => _RoutineFormScreenState();
}

class _RoutineFormScreenState extends State<RoutineFormScreen> {
  final _nameController = TextEditingController();
  bool get isEditMode => widget.routine != null;

  @override
  void initState() {
    super.initState();
    if (isEditMode) {
      _nameController.text = widget.routine!.name;
    } else {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => RoutineTutorial.instance.event('form_opened'));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _openPick() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ExercisePickScreen()),
      );

  /// 루틴을 고른 뒤: 그 루틴 운동 중 넣을 것만 체크해서 뒤에 붙임 (사용자 요청 2026-12-28)
  Future<void> _pickFromRoutine(RoutineModel r) async {
    final provider = context.read<RoutineProvider>();
    final have = provider.selectedExercises.map((e) => e.id).toSet();
    final picked = await showModalBottomSheet<Set<int>>(
      context: context,
      backgroundColor: const Color(0xFFFDF4E4),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: N2.line),
      ),
      builder: (_) => _RoutinePickSheet(routine: r, have: have),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final added = provider.addFromRoutine(r, only: picked);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(added > 0 ? '\'${r.name}\'에서 운동 $added개를 넣었어요' : '이미 모두 들어 있는 운동이에요'),
        duration: const Duration(seconds: 2),
      ));
  }

  /// 다른 루틴에서 불러오기: 내 루틴 목록 → 루틴을 고르면 운동을 골라서 뒤에 붙임
  void _loadFromRoutine() {
    final provider = context.read<RoutineProvider>();
    final routines = provider.routines
        .where((r) => r.id != widget.routine?.id && r.exercises.isNotEmpty)
        .toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFDF4E4),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: N2.line),
      ),
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheet).size.height * 0.7),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 12),
                const Text('다른 루틴에서 불러오기',
                    style: TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w700, color: N2.ink)),
                const SizedBox(height: 2),
                const Text('고른 루틴의 운동을 아래에 이어서 넣어요',
                    style: TextStyle(fontSize: 13, color: N2.inkSub)),
                const SizedBox(height: 14),
                if (routines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('불러올 루틴이 없어요',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: N2.inkSub)),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: routines.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = routines[i];
                        final names = ([...r.exercises]
                              ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex)))
                            .map((e) => e.exerciseName)
                            .toList();
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            Navigator.pop(sheet);
                            _pickFromRoutine(r);
                          },
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                            decoration: N2.box(),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.name,
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: N2.ink)),
                                      const SizedBox(height: 2),
                                      Text(names.join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 12, color: N2.inkSub)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded,
                                    color: N2.line),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit(RoutineProvider provider) async {
    final name = _nameController.text.trim();
    bool success;
    if (isEditMode) {
      success = await provider.updateRoutine(widget.routine!.id, name);
    } else {
      success = await provider.createRoutine(name);
      if (success && provider.routines.isNotEmpty) {
        RoutineTutorial.instance.event('routine_created', id: provider.routines.first.id);
      }
      // '루틴 만들기' 같은 퀘스트가 끝났으면 바로 빨간 점
      if (success && mounted) context.read<QuestProvider>().refreshAllBadges();
    }
    if (success && mounted) Navigator.pop(context);
  }

  /// 집중모드 (2026-12-08, 시안 없음 → 집중모드 다른 화면에 맞춰 만듦): 같은 기능, 흰·파랑
  Widget _buildFocus(RoutineProvider provider) {
    final selected = provider.selectedExercises;
    final canSave = _nameController.text.trim().isNotEmpty && selected.isNotEmpty;
    Widget addButton() => FocusButton(
        label: '+ 운동 추가하기', soft: true, height: 52, onPressed: _openPick);
    return Scaffold(
      backgroundColor: F.bg,
      body: MaxColumn(
        children: [
          FocusHeader(
            title: isEditMode ? '루틴 수정' : '새로운 루틴',
            onBack: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: F.cardBox(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('루틴 이름', style: F.t(14, color: F.sub)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameController,
                        style: F.t(17, weight: FontWeight.w600),
                        cursorColor: F.blue,
                        decoration: F.input(hint: '예) 가슴 박살내기'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  decoration: F.cardBox(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Text('운동 ', style: F.t(17, weight: FontWeight.w700)),
                        Text('${selected.length}',
                            style: F.t(17, weight: FontWeight.w700, color: F.blue)),
                        const Spacer(),
                        FocusPill('다른 루틴에서 불러오기', onTap: _loadFromRoutine),
                      ]),
                      const SizedBox(height: 12),
                      if (selected.isEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 26),
                          child: Column(children: [
                            const Icon(Icons.fitness_center, size: 40, color: F.faint),
                            const SizedBox(height: 10),
                            Text('운동을 추가해주세요', style: F.t(16, weight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text('나만의 운동 루틴을 만들어보세요', style: F.t(14, color: F.sub)),
                          ]),
                        ),
                        addButton(),
                      ] else ...[
                        ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          proxyDecorator: reorderProxyDecorator,
                          buildDefaultDragHandles: false,
                          itemCount: selected.length,
                          onReorder: provider.reorderSelected,
                          itemBuilder: (_, i) {
                            final ex = selected[i];
                            return Container(
                              key: ValueKey(ex.id),
                              color: F.card,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(children: [
                                ReorderableDragStartListener(
                                  index: i,
                                  child: const Padding(
                                    padding: EdgeInsets.only(right: 10),
                                    child: Icon(Icons.drag_handle_rounded,
                                        size: 24, color: F.faint),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ex.name, style: F.t(16, weight: FontWeight.w700)),
                                      const SizedBox(height: 2),
                                      Text(ex.target, style: F.t(13, color: F.sub)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded,
                                      color: F.faint, size: 22),
                                  onPressed: () => provider.toggleExercise(ex),
                                ),
                              ]),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        addButton(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
            color: F.card, border: Border(top: BorderSide(color: F.line))),
        child: MaxSafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: FocusButton(
              label: isEditMode ? '업데이트하기' : '저장하기',
              onPressed: canSave ? () => _submit(provider) : null,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoutineProvider>();
    final selected = provider.selectedExercises;
    if (isFocusMode(context)) return _buildFocus(provider);

    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 제목
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  const N2BackButton(),
                  const SizedBox(width: 12),
                  Text(isEditMode ? '루틴 수정' : '새로운 루틴',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: N2.ink)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('루틴 이름',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
                  const SizedBox(height: 8),
                  TutorialTarget(
                    id: 'form_name',
                    canNext: () => _nameController.text.trim().isNotEmpty,
                    child: TextField(
                      controller: _nameController,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w500, color: N2.ink),
                      cursorColor: N2.ink,
                      decoration: n2InputDecoration(
                        hint: '예) 가슴 박살내기',
                        suffix: _nameController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 20, color: N2.inkSub),
                                onPressed: () {
                                  _nameController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text.rich(TextSpan(children: [
                        const TextSpan(
                            text: '운동 ',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: N2.ink)),
                        TextSpan(
                            text: '${selected.length}개',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: N2.inkSub)),
                      ])),
                      const Spacer(),
                      PressBounce(
                        style: PressStyles.round,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _loadFromRoutine,
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: N2.box(radius: 10),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.playlist_add_rounded,
                                    size: 16, color: N2.ink),
                                SizedBox(width: 4),
                                Text('다른 루틴에서 불러오기',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: N2.ink)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),

            // 고른 운동 (없으면 점선 칸 + 미어캣)
            Expanded(
              child: selected.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: _EmptyBox(onAdd: _openPick),
                    )
                  : ReorderableListView.builder(
                      proxyDecorator: reorderProxyDecorator, // 끌 때 카드 뒤 흰 바탕 없애기
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                      itemCount: selected.length,
                      onReorder: provider.reorderSelected,
                      footer: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: TutorialTarget(
                          id: 'form_pick',
                          child: _AddMoreButton(onTap: _openPick),
                        ),
                      ),
                      itemBuilder: (_, i) {
                        final ex = selected[i];
                        return Padding(
                          key: ValueKey(ex.id),
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(8, 10, 4, 10),
                            decoration: N2.box(),
                            child: Row(
                              children: [
                                const Icon(Icons.drag_indicator_rounded,
                                    color: Color(0xFFB9A58A)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ex.name,
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: N2.ink)),
                                      Text(ex.target,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: N2.inkSub)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded,
                                      color: N2.inkSub, size: 20),
                                  onPressed: () => provider.toggleExercise(ex),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),

      // 저장 버튼
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: N2.bg,
          border: Border(top: BorderSide(color: Color(0xFFE6D6BE))),
        ),
        child: MaxSafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TutorialTarget(
              id: 'form_save',
              child: N2Button(
                label: isEditMode ? '업데이트하기' : '저장하기',
                kind: N2ButtonKind.orange,
                height: 54,
                onPressed: _nameController.text.trim().isEmpty || selected.isEmpty
                    ? null
                    : () async {
                        final name = _nameController.text.trim();
                        bool success;
                        if (isEditMode) {
                          success =
                              await provider.updateRoutine(widget.routine!.id, name);
                        } else {
                          success = await provider.createRoutine(name);
                          if (success && provider.routines.isNotEmpty) {
                            RoutineTutorial.instance.event('routine_created',
                                id: provider.routines.first.id);
                          }
                          if (success && context.mounted) {
                            context.read<QuestProvider>().refreshAllBadges();
                          }
                        }
                        if (success && context.mounted) Navigator.pop(context);
                      },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 운동이 없을 때: 점선 칸 + 돋보기 미어캣 + 운동 추가하기
class _EmptyBox extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyBox({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(), // 바탕색 위에 점선
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFFAF3E8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 300),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 12),
                Image.asset('assets/images/n2/meerkat_magnifier.png', height: 150),
                const SizedBox(height: 12),
                const Text('운동을 추가해주세요',
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700, color: N2.ink)),
                const SizedBox(height: 6),
                const Text('나만의 운동 루틴을 만들어보세요',
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500, color: N2.inkSub)),
                const SizedBox(height: 22),
                TutorialTarget(
                  id: 'form_pick',
                  child: PressBounce(
                    style: PressStyles.reward,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onAdd,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        decoration: N2.box(gradient: N2.orangeGradient, radius: 14),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, size: 20, color: N2.ink),
                            SizedBox(width: 6),
                            Text('운동 추가하기',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: N2.ink)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 운동이 있을 때 목록 맨 아래: 점선 '+ 운동 추가하기'
class _AddMoreButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddMoreButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedRRectPainter(radius: 16),
        child: const SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 20, color: N2.inkSub),
              SizedBox(width: 4),
              Text('운동 추가하기',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: N2.inkSub)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 고른 루틴의 운동 중 넣을 것만 체크 (처음엔 아직 없는 운동 전부 체크, 이미 있는 운동은 회색)
class _RoutinePickSheet extends StatefulWidget {
  const _RoutinePickSheet({required this.routine, required this.have});
  final RoutineModel routine;
  final Set<int> have;

  @override
  State<_RoutinePickSheet> createState() => _RoutinePickSheetState();
}

class _RoutinePickSheetState extends State<_RoutinePickSheet> {
  late final List<RoutineExerciseModel> _list = [...widget.routine.exercises]
    ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  late final Set<int> _picked =
      _list.map((e) => e.exerciseId).where((id) => !widget.have.contains(id)).toSet();

  @override
  Widget build(BuildContext context) {
    final canPick = _list.where((e) => !widget.have.contains(e.exerciseId)).length;
    final allOn = canPick > 0 && _picked.length == canPick;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(widget.routine.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: N2.ink)),
                  ),
                  if (canPick > 0)
                    TextButton(
                      onPressed: () => setState(() {
                        if (allOn) {
                          _picked.clear();
                        } else {
                          _picked.addAll(_list.map((e) => e.exerciseId).where((id) => !widget.have.contains(id)));
                        }
                      }),
                      child: Text(allOn ? '모두 해제' : '모두 선택',
                          style: const TextStyle(color: N2.inkSub, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const Text('넣을 운동만 골라 주세요',
                  style: TextStyle(fontSize: 13, color: N2.inkSub)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final e = _list[i];
                    final had = widget.have.contains(e.exerciseId);
                    final on = _picked.contains(e.exerciseId);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: had
                          ? null
                          : () => setState(() => on ? _picked.remove(e.exerciseId) : _picked.add(e.exerciseId)),
                      child: Opacity(
                        opacity: had ? 0.45 : 1,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                          decoration: N2.box(),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.exerciseName,
                                        style: const TextStyle(
                                            fontSize: 15.5, fontWeight: FontWeight.w700, color: N2.ink)),
                                    const SizedBox(height: 2),
                                    Text(had ? '${e.target} · 이미 들어 있어요' : e.target,
                                        style: const TextStyle(fontSize: 12, color: N2.inkSub)),
                                  ],
                                ),
                              ),
                              Icon(
                                had || on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: had ? N2.inkSub : on ? N2.orange : N2.line,
                                size: 26,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              N2Button(
                label: _picked.isEmpty ? '고른 운동이 없어요' : '운동 ${_picked.length}개 넣기',
                kind: N2ButtonKind.orange,
                onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, Set<int>.from(_picked)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 44,
          height: 5,
          decoration: BoxDecoration(
            color: const Color(0xFFCDB89A),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// 점선 둥근 테두리 (시안 1.5px dashed #CDB89A)
class _DashedRRectPainter extends CustomPainter {
  final double radius;
  _DashedRRectPainter({this.radius = 20});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCDB89A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75), Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) => old.radius != radius;
}
