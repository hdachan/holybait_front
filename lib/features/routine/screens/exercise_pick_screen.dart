import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/routine_provider.dart';
import '../../../data/models/exercise_model.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/focus_ui.dart';
import '../../tutorial/routine_tutorial.dart';
import '../../../core/widgets/max_width.dart';

/// 운동 추가 (2026-12-07 시안 N2 routine_add 02·03)
/// - onComplete 없음: 새 루틴/루틴 수정 화면용 (RoutineProvider.selectedExercises에 바로 넣음)
/// - onComplete 있음: 루틴 상세 편집에서 운동 추가 (고른 것을 돌려줌)
class ExercisePickScreen extends StatefulWidget {
  final void Function(List<ExerciseModel>)? onComplete;
  final Set<int> alreadyAdded;

  const ExercisePickScreen({
    super.key,
    this.onComplete,
    this.alreadyAdded = const {},
  });

  @override
  State<ExercisePickScreen> createState() => _ExercisePickScreenState();
}

/// 부위 (서버 ExerciseService.TARGETS). 시안의 '코어'는 DB에 없어서 뺌
const _bodyParts = ['하체', '가슴', '등', '어깨', '팔'];

class _ExercisePickScreenState extends State<ExercisePickScreen> {
  final _searchController = TextEditingController();
  String? _selectedTarget;
  static const _myExercises = '내 운동';
  final List<String> _targets = ['전체', ..._bodyParts, _myExercises];

  // '내 운동' 칩: 내가 추가한 운동만 보기 (전체 목록을 받아 앱에서 거름)
  bool get _myOnly => _selectedTarget == _myExercises;

  bool get _isStandaloneMode => widget.onComplete != null;
  final List<ExerciseModel> _localSelected = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoutineProvider>().loadExercises();
      if (!_isStandaloneMode) RoutineTutorial.instance.event('pick_opened');
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String keyword) {
    context.read<RoutineProvider>().loadExercises(
        keyword: keyword.isEmpty ? null : keyword);
  }

  void _filterTarget(String? target) {
    setState(() => _selectedTarget = target == '전체' ? null : target);
    final serverTarget =
        (target == '전체' || target == _myExercises) ? null : target;
    context.read<RoutineProvider>().loadExercises(target: serverTarget);
  }

  bool _isSelected(ExerciseModel ex) {
    if (_isStandaloneMode) {
      return _localSelected.any((e) => e.id == ex.id);
    }
    return context.read<RoutineProvider>().selectedExercises.any((e) => e.id == ex.id);
  }

  void _toggle(ExerciseModel ex) {
    if (_isStandaloneMode) {
      setState(() {
        if (_localSelected.any((e) => e.id == ex.id)) {
          _localSelected.removeWhere((e) => e.id == ex.id);
        } else {
          _localSelected.add(ex);
        }
      });
    } else {
      context.read<RoutineProvider>().toggleExercise(ex);
    }
  }

  int get _selectedCount => _isStandaloneMode
      ? _localSelected.length
      : context.read<RoutineProvider>().selectedExercises.length;

  void _complete() {
    if (_isStandaloneMode) {
      widget.onComplete!(_localSelected);
      Navigator.pop(context);
    } else {
      Navigator.pop(context);
      RoutineTutorial.instance.event('pick_closed');
    }
  }

  /// 집중모드 (2026-12-08, 시안 없음 → 집중모드 다른 화면에 맞춤): 같은 기능, 흰·파랑
  Widget _buildFocus(List<ExerciseModel> exercises) {
    return Scaffold(
      backgroundColor: F.bg,
      body: MaxColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FocusHeader(
            title: '운동 추가',
            onBack: () => Navigator.maybePop(context),
            actions: [
              FocusPill('+ 직접 추가', blue: true, onTap: () => _showCustomSheet(context)),
            ],
          ),
          Container(
            color: F.card,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  style: F.t(16),
                  cursorColor: F.blue,
                  decoration: F.input(hint: '운동 이름 검색').copyWith(
                      prefixIcon: const Icon(Icons.search_rounded, color: F.sub)),
                  onChanged: _search,
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final t in _targets)
                      Builder(builder: (_) {
                        final on = (t == '전체' && _selectedTarget == null) ||
                            t == _selectedTarget;
                        return GestureDetector(
                          onTap: () => _filterTarget(t),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: on ? F.ink : F.bg,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(t,
                                style: F.t(14,
                                    weight: on ? FontWeight.w700 : FontWeight.w500,
                                    color: on ? Colors.white : F.ink2)),
                          ),
                        );
                      }),
                  ]),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: F.line),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text('운동 목록 ${exercises.length}개',
                      style: F.t(14, weight: FontWeight.w600, color: F.sub)),
                ),
                if (_myOnly && exercises.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 30),
                    child: Text('아직 직접 추가한 운동이 없어요\n오른쪽 위 \'+ 직접 추가\'로 만들 수 있어요',
                        textAlign: TextAlign.center, style: F.t(14, color: F.sub)),
                  ),
                if (exercises.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: F.cardBox(),
                    child: Column(children: [
                      for (var i = 0; i < exercises.length; i++)
                        _focusRow(exercises[i], last: i == exercises.length - 1),
                    ]),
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
              label: '완료하기 ($_selectedCount)',
              onPressed: _selectedCount == 0 ? null : _complete,
            ),
          ),
        ),
      ),
    );
  }

  Widget _focusRow(ExerciseModel ex, {required bool last}) {
    final added = widget.alreadyAdded.contains(ex.id);
    final on = _isSelected(ex) && !added;
    return InkWell(
      onTap: added ? null : () => setState(() => _toggle(ex)),
      child: Opacity(
        opacity: added ? 0.5 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
              border: last ? null : const Border(bottom: BorderSide(color: F.line))),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ex.name, style: F.t(16, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(ex.isCustom ? '${ex.target} · 내 운동' : ex.target,
                      style: F.t(13, color: F.sub)),
                ],
              ),
            ),
            if (ex.isCustom)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: F.faint, size: 20),
                color: F.card,
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text('수정', style: F.t(15))),
                  PopupMenuItem(
                      value: 'delete', child: Text('삭제', style: F.t(15, color: F.red))),
                ],
                onSelected: (v) =>
                    v == 'edit' ? _showCustomSheet(context, editing: ex) : _confirmDelete(ex),
              ),
            if (added)
              Text('추가됨', style: F.t(13, color: F.sub))
            else
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? F.blue : Colors.transparent,
                  border: Border.all(color: on ? F.blue : F.radio, width: 2.5),
                ),
                child: on
                    ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                    : null,
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoutineProvider>();
    final exercises = _myOnly
        ? provider.exercises.where((e) => e.isCustom).toList()
        : provider.exercises;
    if (isFocusMode(context)) return _buildFocus(exercises);

    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 제목
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  N2BackButton(),
                  SizedBox(width: 12),
                  Text('운동 추가',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: N2.ink)),
                ],
              ),
            ),
            // 검색
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w500, color: N2.ink),
                cursorColor: N2.ink,
                decoration: n2InputDecoration(
                  hint: '운동 이름 검색',
                  prefix: const Icon(Icons.search_rounded, color: N2.line, size: 22),
                ),
                onChanged: _search,
              ),
            ),
            const SizedBox(height: 10),
            // 부위 칩
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: Row(
                children: [
                  for (final t in _targets)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: N2Chip(
                        label: t,
                        check: true,
                        selected: (t == '전체' && _selectedTarget == null) ||
                            t == _selectedTarget,
                        onTap: () => _filterTarget(t),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            // 목록 제목 + 직접 추가
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text.rich(TextSpan(children: [
                    const TextSpan(
                        text: '운동 목록 ',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: N2.ink)),
                    TextSpan(
                        text: '${exercises.length}개',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: N2.inkSub)),
                  ])),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showCustomSheet(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: Row(
                        children: [
                          Icon(Icons.add_rounded, size: 18, color: Color(0xFFB5701F)),
                          SizedBox(width: 2),
                          Text('직접 추가',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB5701F))),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_myOnly && exercises.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text('아직 직접 추가한 운동이 없어요\n오른쪽 위 \'+ 직접 추가\'로 만들 수 있어요',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: N2.inkSub, fontSize: 13)),
              ),

            // 운동 목록
            Expanded(
              child: TutorialTarget(
                id: 'pick_list',
                canNext: () => _selectedCount >= 2,
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  itemCount: exercises.length,
                  itemBuilder: (_, i) {
                    final ex = exercises[i];
                    return _ExerciseCard(
                      exercise: ex,
                      selected: _isSelected(ex),
                      alreadyAdded: widget.alreadyAdded.contains(ex.id),
                      onTap: () => setState(() => _toggle(ex)),
                      onMenu: (v) => v == 'edit'
                          ? _showCustomSheet(context, editing: ex)
                          : _confirmDelete(ex),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: N2.bg,
          border: Border(top: BorderSide(color: Color(0xFFE6D6BE))),
        ),
        child: MaxSafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TutorialTarget(
              id: 'pick_done',
              child: N2Button(
                label: '완료하기 ($_selectedCount)',
                height: 54,
                onPressed: _selectedCount == 0 ? null : _complete,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 내가 추가한 운동 삭제 확인 → 목록에서만 빠지고 예전 기록·루틴은 그대로
  Future<void> _confirmDelete(ExerciseModel ex) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: Text('\'${ex.name}\' 삭제',
            style: const TextStyle(
                color: N2.ink, fontSize: 18, fontWeight: FontWeight.w700)),
        content: const Text('운동 목록에서 사라져요.\n이미 남긴 운동 기록과 루틴에 들어 있는 운동은 그대로 남아요.',
            style: TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: N2.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final success =
        await context.read<RoutineProvider>().deleteCustomExercise(ex.id);
    if (!mounted) return;
    if (success) {
      setState(() => _localSelected.removeWhere((e) => e.id == ex.id));
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(success ? '삭제했어요' : '삭제에 실패했어요. 잠시 후 다시 시도해주세요.'),
        backgroundColor: success ? null : Colors.red,
        duration: const Duration(seconds: 2),
      ));
  }

  // 직접 추가 / 수정 겸용 (editing이 있으면 수정). 아래에서 올라오는 시트
  void _showCustomSheet(BuildContext context, {ExerciseModel? editing}) {
    final isEdit = editing != null;
    final nameController = TextEditingController(text: editing?.name ?? '');
    String selectedTarget = editing?.target ?? '하체';
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFDF4E4),
      barrierColor: const Color(0x732B1A10),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: N2.line),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setState) => Padding(
          // 키보드가 올라오면 시트도 같이 올라감
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCDB89A),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(isEdit ? '운동 수정' : '운동 직접 추가',
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: N2.ink)),
                  const SizedBox(height: 2),
                  Text(isEdit ? '이름을 바꾸면 예전 기록에도 새 이름으로 보여요' : '목록에 없는 운동을 만들어요',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w500, color: N2.inkSub)),
                  const SizedBox(height: 16),
                  const Text('운동 이름',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameController,
                    autofocus: !isEdit,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500, color: N2.ink),
                    cursorColor: N2.ink,
                    decoration: n2InputDecoration(hint: '예) 케틀벨 스윙'),
                  ),
                  const SizedBox(height: 16),
                  const Text('부위',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _bodyParts)
                        N2Chip(
                          label: t,
                          height: 36,
                          selected: selectedTarget == t,
                          onTap: () => setState(() => selectedTarget = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: N2Button(
                          label: '취소',
                          kind: N2ButtonKind.cream,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: N2Button(
                          label: isEdit ? '수정하기' : '추가하기',
                          kind: N2ButtonKind.orange,
                          onPressed: saving
                              ? null
                              : () async {
                                  final name = nameController.text.trim();
                                  if (name.isEmpty) return;
                                  final provider = context.read<RoutineProvider>();
                                  if (!isEdit) {
                                    await provider.addCustomExercise(name, selectedTarget);
                                    if (context.mounted) Navigator.pop(context);
                                    return;
                                  }
                                  setState(() => saving = true);
                                  final updated = await provider.updateCustomExercise(
                                      editing.id, name, selectedTarget);
                                  if (!context.mounted) return;
                                  if (updated == null) {
                                    setState(() => saving = false);
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                      content: Text('수정에 실패했어요. 잠시 후 다시 시도해주세요.'),
                                      backgroundColor: Colors.red,
                                      duration: Duration(seconds: 2),
                                    ));
                                    return;
                                  }
                                  // 이 화면에서 골라 둔 운동도 새 이름으로
                                  final idx =
                                      _localSelected.indexWhere((e) => e.id == updated.id);
                                  if (idx >= 0) _localSelected[idx] = updated;
                                  Navigator.pop(context);
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 운동 카드: 이름·부위 | (내 운동이면 ⋮) | ✓ 또는 +
class _ExerciseCard extends StatelessWidget {
  final ExerciseModel exercise;
  final bool selected;
  final bool alreadyAdded;
  final VoidCallback onTap;
  final ValueChanged<String> onMenu;
  const _ExerciseCard({
    required this.exercise,
    required this.selected,
    required this.alreadyAdded,
    required this.onTap,
    required this.onMenu,
  });

  static const _selectedGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFEBCB), Color(0xFFFBD9A6), Color(0xFFFBD9A6)],
    stops: [0, 0.55, 1],
  );

  @override
  Widget build(BuildContext context) {
    final ex = exercise;
    final on = selected && !alreadyAdded;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: alreadyAdded ? null : onTap,
        child: Opacity(
          opacity: alreadyAdded ? 0.55 : 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: N2.box(
              gradient: on ? _selectedGradient : N2.creamGradient,
              borderWidth: on ? 1.5 : 1,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ex.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700, color: N2.ink)),
                      const SizedBox(height: 1),
                      Text(ex.isCustom ? '${ex.target} · 내 운동' : ex.target,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
                    ],
                  ),
                ),
                // 내가 추가한 운동만 수정·삭제 메뉴
                if (ex.isCustom)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: N2.inkSub, size: 20),
                    color: N2.creamLight,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'edit',
                          child: Text('수정', style: TextStyle(color: N2.ink))),
                      PopupMenuItem(
                          value: 'delete',
                          child: Text('삭제', style: TextStyle(color: N2.red))),
                    ],
                    onSelected: onMenu,
                  ),
                if (alreadyAdded)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: N2.chip,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCDB89A)),
                    ),
                    child: const Text('추가됨',
                        style: TextStyle(fontSize: 12, color: N2.inkSub)),
                  )
                else
                  Container(
                    width: 32,
                    height: 32,
                    decoration: on
                        ? const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: N2.orangeGradient,
                            border: Border.fromBorderSide(BorderSide(color: N2.line)),
                          )
                        : const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFFFF8EC),
                            border: Border.fromBorderSide(BorderSide(color: N2.line)),
                          ),
                    child: Icon(on ? Icons.check_rounded : Icons.add_rounded,
                        size: 20, color: N2.ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
