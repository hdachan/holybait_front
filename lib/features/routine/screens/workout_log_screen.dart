import 'dart:convert';
import '../../../core/analytics/analytics.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../data/models/routine_model.dart';
import '../../../data/models/workout_model.dart';
import '../../../data/repositories/routine_repository.dart';
import '../../currency/provider/currency_provider.dart';
import '../../quest/provider/quest_provider.dart';
import '../../workout_result/streak_provider.dart';
import '../save_fx/save_fx_controller.dart';
import '../../tutorial/routine_tutorial.dart';
import '../../holly/provider/holly_provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/focus_ui.dart';
import '../../../core/view_mode/view_mode_provider.dart';
import '../../../core/widgets/max_width.dart';

class WorkoutLogScreen extends StatefulWidget {
  final List<RoutineExerciseModel> exercises;

  /// 한 화면 기록 (홀리, 2026-12-28): 루틴 전체. 탭 묶음 = exercises 번호, 슈퍼세트는 2개 이상 (안쪽 탭)
  final List<List<int>>? groups;
  final int initialGroup;
  final String? routineName;

  const WorkoutLogScreen(
      {super.key,
      required this.exercises,
      this.groups,
      this.initialGroup = 0,
      this.routineName});

  factory WorkoutLogScreen.routine(
      {required String name,
      required List<List<RoutineExerciseModel>> groups,
      int initialGroup = 0}) {
    final flat = <RoutineExerciseModel>[];
    final idx = <List<int>>[];
    for (final g in groups) {
      idx.add([for (final e in g) flat.length + g.indexOf(e)]);
      flat.addAll(g);
    }
    return WorkoutLogScreen(
        exercises: flat,
        groups: idx,
        initialGroup: initialGroup,
        routineName: name);
  }

  factory WorkoutLogScreen.single(RoutineExerciseModel exercise) =>
      WorkoutLogScreen(exercises: [exercise]);

  factory WorkoutLogScreen.superset(List<RoutineExerciseModel> exercises) =>
      WorkoutLogScreen(exercises: exercises);

  bool get isAll => groups != null;
  bool get isSuperset => !isAll && exercises.length > 1;

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen>
    with TickerProviderStateMixin {
  final _repository = RoutineRepository();
  late TabController? _tabController;
  // 한 화면 기록: 바깥 탭(운동·슈퍼세트 묶음) + 슈퍼세트 안쪽 탭
  TabController? _groupController;
  List<TabController?> _innerControllers = [];

  late List<List<_SetGroup>> _allSets;
  late List<List<WorkoutSetModel>> _allRecentSets;
  late List<String?> _allRecentDates; // "최근 기록" 옆에 표시할 날짜

  bool _isSaving = false;
  bool _isLoaded = false;

  // 저장된 상태(불러온 직후·저장 직후)의 기록 모양. 지금 입력과 다르면 "저장 안 됨"
  String? _savedSignature;

  // 사용자가 직접 손대기 전 모양 (불러온 직후·저장 직후·자동으로 채운 세트 추가 후).
  // 이것과 같으면 나갈 때 팝업 없음 (사용자 결정 2026-12-08: 미리 채운 것만 있으면 안 물어봄)
  String? _openedSignature;

  // 최근 기록을 세트 묶음으로 (세트 추가 때 같은 번호 세트를 채움, 사용자 요청 2026-12-08)
  late List<List<_SetGroup>> _recentGroups;

  // 지난 기록 전체 (최근 → 예전, 오늘 제외). 최근 기록 카드를 옆으로 넘겨 봄 (사용자 결정 A 2026-12-26)
  late List<List<_PastRecord>> _history;
  late List<int> _historyPos; // 지금 보는 지난 기록 (0 = 가장 최근)

  late AnimationController _coinAnim;
  late Animation<double> _coinFade;
  late Animation<Offset> _coinSlide;
  int _lastGranted = 0;

  // 저장 이펙트 (가방에서 착용한 이펙트, 버튼 기준)
  late final SaveFxController _saveFx;
  final _saveButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = widget.isSuperset
        ? TabController(length: widget.exercises.length, vsync: this)
        : null;

    if (widget.isAll) {
      final groups = widget.groups!;
      _groupController = TabController(
          length: groups.length,
          vsync: this,
          initialIndex: widget.initialGroup.clamp(0, groups.length - 1));
      _innerControllers = [
        for (final g in groups)
          g.length > 1 ? TabController(length: g.length, vsync: this) : null,
      ];
    }

    _allSets = List.generate(widget.exercises.length, (_) => []);
    _allRecentSets = List.generate(widget.exercises.length, (_) => []);
    _recentGroups = List.generate(widget.exercises.length, (_) => []);
    _allRecentDates = List.generate(widget.exercises.length, (_) => null);
    _history = List.generate(widget.exercises.length, (_) => []);
    _historyPos = List.filled(widget.exercises.length, 0);

    _coinAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _coinFade = Tween<double>(begin: 1, end: 0)
        .animate(CurvedAnimation(parent: _coinAnim, curve: Curves.easeOut));
    _coinSlide = Tween<Offset>(begin: Offset.zero, end: const Offset(0, -1.5))
        .animate(CurvedAnimation(parent: _coinAnim, curve: Curves.easeOut));

    _saveFx = SaveFxController(vsync: this)..prepare();

    _loadAll();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => RoutineTutorial.instance.event('log_opened'));
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _groupController?.dispose();
    for (final c in _innerControllers) {
      c?.dispose();
    }
    _coinAnim.dispose();
    _saveFx.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    for (int i = 0; i < widget.exercises.length; i++) {
      await _loadSets(i);
    }
    if (!mounted) return;
    setState(() {
      _isLoaded = true;
      _markAllSaved();
    });
  }

  // 저장될 내용(빈 세트 제외)을 글자로 — 비교용
  String _signature() =>
      jsonEncode([for (final groups in _allSets) _buildPayload(groups)]);

  bool get _hasInput => _allSets.any((g) => _buildPayload(g).isNotEmpty);

  // 저장할 게 있음 (저장 버튼). 미리 채운 최근 기록도 포함
  bool get _isDirty =>
      _isLoaded && _savedSignature != null && _signature() != _savedSignature;

  // 사용자가 직접 바꾼 게 있음 (회색 안내 문구·나가기 확인 팝업)
  bool get _isEdited => _isDirty && _signature() != _openedSignature;

  // 지금 입력을 "저장됨"으로 표시 (칸 글씨가 흰색으로)
  void _markAllSaved() {
    _savedSignature = _signature();
    _openedSignature = _savedSignature;
    for (final groups in _allSets) {
      for (final g in groups) {
        g.main.markSaved();
        for (final d in g.dropsets) {
          d.markSaved();
        }
      }
    }
  }

  // 저장 안 하고 나가려 할 때
  Future<void> _confirmLeave() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: N2.creamLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('저장하지 않은 기록이 있어요',
            style: TextStyle(
                color: N2.ink, fontSize: 18, fontWeight: FontWeight.w700)),
        content: const Text('저장하지 않고 나가면 입력한 기록이 사라져요.',
            style: TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx), // 그대로 계속 작성
            child: const Text('계속 쓰기', style: TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('저장 안 함', style: TextStyle(color: N2.inkSub)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: N2.orange, foregroundColor: N2.ink),
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('저장하고 나가기'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return; // 바깥을 누르면 그대로 계속 작성
    if (choice == 'discard') {
      setState(() => _savedSignature = _signature()); // 나가기 허용
      Navigator.pop(context);
    } else if (await _save(showFx: false)) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _loadSets(int index) async {
    try {
      final response =
          await _repository.getRecentSets(widget.exercises[index].id);

      if (response == null) {
        if (mounted)
          setState(() => _allSets[index] = [_SetGroup(setNumber: 1)]);
        return;
      }

      if (mounted) {
        setState(() {
          if (response.isToday) {
            // 오늘 기록은 입력칸에, 지난번 기록은 "최근 기록"에
            _allSets[index] = _buildGroupsFromSets(response.sets);
            _recentGroups[index] =
                _buildGroupsFromSets(response.previousSets, emptyOk: true);
            _allRecentSets[index] = response.previousSets;
            _allRecentDates[index] = response.previousLoggedDate;
          } else {
            // 오늘 기록이 없고 최근 기록이 있으면 세트 0개로 시작 → '+ 세트 추가'를 누를 때마다
            // 최근 기록의 같은 번호 세트로 채움 (사용자 결정 2026-12-08).
            // 따라하기 중이면 첫 세트 칸을 가리켜야 해서 빈 1세트를 둠
            _recentGroups[index] =
                _buildGroupsFromSets(response.sets, emptyOk: true);
            _allSets[index] =
                _recentGroups[index].isEmpty || RoutineTutorial.instance.active
                    ? [_SetGroup(setNumber: 1)]
                    : [];
            _allRecentSets[index] = response.sets;
            _allRecentDates[index] = response.loggedDate;
          }
        });
        _loadHistory(index, response.isToday ? response.loggedDate : null);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _allSets[index] = [_SetGroup(setNumber: 1)]);
      }
    }
  }

  // 그 운동의 날짜별 기록 (GET /workouts/exercises/{id}/history). 실패하면 넘겨보기 없이 그대로
  Future<void> _loadHistory(int index, String? todayDate) async {
    try {
      final list = await _repository
          .getExerciseDetail(widget.exercises[index].exerciseId);
      if (!mounted) return;
      final past = [
        for (final d in list)
          if (d.loggedDate != todayDate)
            _PastRecord(d.loggedDate, [
              for (final x in d.sets)
                WorkoutSetModel(
                    setNumber: x.setNumber,
                    weightKg: x.weightKg,
                    reps: x.reps,
                    isDropset: x.isDropset),
            ]),
      ];
      setState(() {
        _history[index] = past;
        _historyPos[index] = 0;
      });
    } catch (_) {}
  }

  // 지난 기록을 넘기면 카드에 그 기록만 보여 줌 (입력칸은 그대로, + 세트 추가를 누르면 이 기록으로 채움)
  void _showHistory(int index, int pos) {
    final h = _history[index];
    if (pos < 0 || pos >= h.length || pos == _historyPos[index]) return;
    setState(() {
      _historyPos[index] = pos;
      final rec = h[pos];
      _allRecentSets[index] = rec.sets;
      _allRecentDates[index] = rec.date;
      _recentGroups[index] = _buildGroupsFromSets(rec.sets, emptyOk: true);
    });
  }

  // 지난 기록은 ‹ › 버튼으로만 넘김. 카드를 밀면 화면(탭)이 넘어감 (사용자 결정 2026-12-30)
  Widget _historySwipe(int index, Widget child) => child;

  // ‹ 1 / 5 › (‹ = 더 예전, › = 더 최근). 지난 기록이 2개 이상일 때만
  List<Widget> _historyNav(int index, Color color) {
    final n = _history[index].length;
    if (n < 2) return const [];
    final pos = _historyPos[index];
    Widget arrow(IconData icon, int to, bool enabled) => InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? () => _showHistory(index, to) : null,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon,
                size: 22,
                color: enabled ? color : color.withValues(alpha: 0.25)),
          ),
        );
    return [
      arrow(Icons.chevron_left, pos + 1, pos < n - 1),
      Text('${pos + 1} / $n',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: color)),
      arrow(Icons.chevron_right, pos - 1, pos > 0),
    ];
  }

  // 드롭세트를 숨겼는지 (홀리 기억 탭). 따라하기 중에는 눌러 봐야 하므로 잠깐 보여 줌
  bool _dropsetHidden(HollyProvider holly) =>
      holly.dropsetHidden && !RoutineTutorial.instance.active;

  // 최근 기록 세트(드롭세트 포함) 숫자를 입력칸에 옮김. 드롭세트를 숨겼으면 본 세트만
  void _copyGroup(_SetGroup from, _SetGroup to) {
    to.main.weightController.text = from.main.weightController.text;
    to.main.repsController.text = from.main.repsController.text;
    if (_dropsetHidden(context.read<HollyProvider>())) return;
    for (final d in from.dropsets) {
      final drop = _SetInput();
      drop.weightController.text = d.weightController.text;
      drop.repsController.text = d.repsController.text;
      to.dropsets.add(drop);
    }
  }

  List<_SetGroup> _buildGroupsFromSets(List<WorkoutSetModel> sets,
      {bool emptyOk = false}) {
    final groups = <_SetGroup>[];
    int setNum = 1;

    for (int i = 0; i < sets.length; i++) {
      final s = sets[i];
      if (s.isDropset) continue;

      final group = _SetGroup(setNumber: setNum++);
      group.main.weightController.text = s.weightKg?.toString() ?? '';
      group.main.repsController.text = s.reps?.toString() ?? '';

      int j = i + 1;
      while (j < sets.length && sets[j].isDropset) {
        final drop = _SetInput();
        drop.weightController.text = sets[j].weightKg?.toString() ?? '';
        drop.repsController.text = sets[j].reps?.toString() ?? '';
        group.dropsets.add(drop);
        j++;
      }
      i = j - 1;
      groups.add(group);
    }

    if (emptyOk) return groups;
    return groups.isEmpty ? [_SetGroup(setNumber: 1)] : groups;
  }

  void _addSet(int index) {
    setState(() {
      final groups = _allSets[index];
      final group = _SetGroup(setNumber: groups.length + 1);
      final recent = _recentGroups[index];
      if (groups.length < recent.length) {
        // 최근 기록의 같은 번호 세트
        _copyGroup(recent[groups.length], group);
      } else if (groups.isNotEmpty) {
        group.main.weightController.text =
            groups.last.main.weightController.text;
        group.main.repsController.text = groups.last.main.repsController.text;
      }
      groups.add(group);
    });
  }

  void _removeSet(int index, int groupIndex) {
    setState(() {
      final groups = _allSets[index];
      groups.removeAt(groupIndex);
      for (int i = 0; i < groups.length; i++) groups[i].setNumber = i + 1;
    });
  }

  void _addDropset(int index, int groupIndex) {
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => RoutineTutorial.instance.event('dropset_added'));
    setState(() {
      final groups = _allSets[index];
      final prev = groups[groupIndex];
      final drop = _SetInput();
      drop.weightController.text = prev.dropsets.isNotEmpty
          ? prev.dropsets.last.weightController.text
          : prev.main.weightController.text;
      drop.repsController.text = prev.dropsets.isNotEmpty
          ? prev.dropsets.last.repsController.text
          : prev.main.repsController.text;
      groups[groupIndex].dropsets.add(drop);
    });
  }

  void _removeDropset(int index, int groupIndex, int dropIndex) {
    setState(() => _allSets[index][groupIndex].dropsets.removeAt(dropIndex));
  }

  List<Map<String, dynamic>> _buildPayload(List<_SetGroup> groups) {
    final result = <Map<String, dynamic>>[];
    for (final g in groups) {
      final w = double.tryParse(g.main.weightController.text) ?? 0;
      final r = int.tryParse(g.main.repsController.text) ?? 0;
      if (w == 0 && r == 0) continue;
      result.add({'weightKg': w, 'reps': r, 'isDropset': false});
      for (final d in g.dropsets) {
        final dw = double.tryParse(d.weightController.text) ?? 0;
        final dr = int.tryParse(d.repsController.text) ?? 0;
        if (dw == 0 && dr == 0) continue;
        result.add({'weightKg': dw, 'reps': dr, 'isDropset': true});
      }
    }
    return result;
  }

  /// 성공하면 true. showFx = 저장 이펙트 재생 (나가면서 저장할 때는 끔)
  Future<bool> _save({bool showFx = true}) async {
    setState(() => _isSaving = true);
    int totalGranted = 0;
    bool hasError = false;
    bool savedAny = false;

    for (int i = 0; i < widget.exercises.length; i++) {
      final payload = _buildPayload(_allSets[i]);
      if (payload.isEmpty) continue;

      try {
        final result = await _repository.saveWorkout(
          widget.exercises[i].id,
          payload,
          // 운동 기록하기 따라하기 중이면 코인 없이 저장 (기록·퀘스트는 그대로)
          tutorial: RoutineTutorial.instance.kind == TutorialKind.log,
        );
        totalGranted += result.grantedShoeCoin;
        savedAny = true;
      } catch (e) {
        hasError = true;
      }
    }

    if (savedAny) Analytics.workoutSaved(widget.exercises.length, totalGranted);
    if (!mounted) return false;
    // 운동 퀘스트(따라하기 포함)가 끝났으면 바로 빨간 점
    if (savedAny) context.read<QuestProvider>().refreshAllBadges();
    setState(() {
      _isSaving = false;
      if (!hasError) _markAllSaved();
    });

    if (hasError) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Row(children: [
          Icon(Icons.error_outline, color: Colors.white, size: 18),
          SizedBox(width: 8),
          Text('일부 저장에 실패했습니다.'),
        ]),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ));
      return false;
    }

    if (!savedAny) return true; // 적은 기록이 없으면 이펙트 없이 끝 (버튼도 꺼져 있음)
    // 집중모드 = 저장 이펙트·코인 연출 없이 조용히 "저장했어요"만 (사용자 결정 2026-12-08)
    final focus = context.read<ViewModeProvider>().isFocus;
    if (showFx && !focus) _saveFx.play(context, _saveButtonKey);
    RoutineTutorial.instance.event('workout_saved');
    context.read<CurrencyProvider>().load();
    context.read<StreakProvider>().load(); // 홈 🔥 연속 운동 갱신

    if (totalGranted > 0 && !focus) {
      setState(() => _lastGranted = totalGranted);
      _coinAnim.forward(from: 0);
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Text(focus
            ? '저장했어요'
            : (totalGranted > 0 ? '저장되었습니다.  👟 +$totalGranted' : '저장되었습니다.')),
      ]),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      duration: const Duration(seconds: 2),
    ));
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<CurrencyProvider>();
    final dirty = _isEdited;
    if (isFocusMode(context)) return _buildFocus(currency, dirty);

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: AnimatedBuilder(
        animation: _saveFx.anim,
        builder: (_, child) =>
            Transform.translate(offset: _saveFx.shake, child: child),
        child: Scaffold(
          backgroundColor: N2.bg,
          body: MaxSafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildTopBar(currency),
                if (widget.isSuperset) _buildTabs(),
                if (widget.isAll)
                  _buildTabs(
                      controller: _groupController, labels: _groupLabels()),
                Expanded(
                  child: Stack(
                    children: [
                      !_isLoaded
                          ? const Center(
                              child: CircularProgressIndicator(color: N2.ink))
                          : widget.isAll
                              ? _allView(_buildEditor, focus: false)
                              : widget.isSuperset
                                  ? TabBarView(
                                      controller: _tabController,
                                      children: List.generate(
                                          widget.exercises.length,
                                          (i) => _buildEditor(i)),
                                    )
                                  : _buildEditor(0),

                      // 코인 획득 애니메이션
                      if (_lastGranted > 0)
                        Positioned(
                          top: 8,
                          right: 20,
                          child: AnimatedBuilder(
                            animation: _coinAnim,
                            builder: (_, __) => FadeTransition(
                              opacity: _coinFade,
                              child: SlideTransition(
                                position: _coinSlide,
                                child: Container(
                                  padding:
                                      const EdgeInsets.fromLTRB(6, 6, 12, 6),
                                  decoration: N2.box(
                                      gradient: N2.orangeGradient, radius: 20),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      N2.svg(N2.pebbleSvg, 20),
                                      const SizedBox(width: 4),
                                      Text('+$_lastGranted',
                                          style: const TextStyle(
                                              color: N2.ink,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: N2.bg,
              border:
                  Border(top: BorderSide(color: Color(0xFFE6D8C2), width: 2)),
            ),
            child: MaxSafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dirty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.circle, size: 8, color: N2.inkSub),
                            SizedBox(width: 6),
                            Text('저장하지 않은 기록이 있어요 (회색 칸)',
                                style:
                                    TextStyle(fontSize: 12, color: N2.inkSub)),
                          ],
                        ),
                      ),
                    AnimatedBuilder(
                      animation: _saveFx.anim,
                      builder: (_, child) => Transform.scale(
                          scale: _saveFx.pressScale, child: child),
                      child: TutorialTarget(
                        id: 'log_save',
                        child: _SaveButton(
                          key: _saveButtonKey,
                          label: widget.isSuperset ? '슈퍼세트 저장하기' : '저장하기',
                          saving: _isSaving,
                          // 이미 저장한 그대로면(바뀐 게 없으면) 또는 적은 기록이 없으면 꺼짐 → 연타·빈 저장 방지
                          onPressed: _isSaving || !_isDirty || !_hasInput
                              ? null
                              : _save,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ───────── 집중모드 (시안 focus/04_superset_log, 2026-12-08) ─────────
  // 같은 기능, 흰·파랑 모양. 오른쪽 위 = 오늘 받은 신발코인 / 20 (작게)

  Widget _buildFocus(CurrencyProvider currency, bool dirty) {
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: F.bg,
        body: MaxColumn(
          children: [
            FocusHeader(
              title: widget.isAll
                  ? (widget.routineName ?? '루틴')
                  : widget.isSuperset
                      ? '슈퍼세트'
                      : widget.exercises.first.exerciseName,
              subtitle: widget.isAll
                  ? '운동 ${widget.groups!.length}개 · 탭을 눌러 넘겨요'
                  : widget.isSuperset
                      ? widget.exercises.map((e) => e.exerciseName).join(' + ')
                      : widget.exercises.first.target,
              onBack: () => Navigator.maybePop(context),
              actions: [
                if (widget.isAll)
                  IconButton(
                    onPressed: _goEdit,
                    icon:
                        const Icon(Icons.edit_outlined, color: F.sub, size: 22),
                    tooltip: '루틴 편집',
                  ),
                FocusPill(
                  currency.isCapped
                      ? '오늘 최대'
                      : '${currency.todayShoeCoin} / ${currency.dailyCap}',
                  leading: N2.svg(N2.pebbleSvg, 16),
                ),
              ],
            ),
            if (widget.isSuperset) _focusTabs(),
            if (widget.isAll)
              _focusTabs(controller: _groupController, labels: _groupLabels()),
            Expanded(
              child: !_isLoaded
                  ? const Center(
                      child: CircularProgressIndicator(color: F.blue))
                  : widget.isAll
                      ? _allView(_focusEditor, focus: true)
                      : widget.isSuperset
                          ? TabBarView(
                              controller: _tabController,
                              children: List.generate(widget.exercises.length,
                                  (i) => _focusEditor(i)),
                            )
                          : _focusEditor(0),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: F.card,
            border: Border(top: BorderSide(color: F.line)),
          ),
          child: MaxSafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (dirty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('저장하지 않은 기록이 있어요 (회색 칸)',
                        style: F.t(13, color: F.sub)),
                  ),
                FocusButton(
                  label: widget.isSuperset ? '슈퍼세트 저장하기' : '저장하기',
                  loading: _isSaving,
                  onPressed:
                      _isSaving || !_isDirty || !_hasInput ? null : _save,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _focusTabs({TabController? controller, List<String>? labels}) {
    final names =
        labels ?? widget.exercises.map((e) => e.exerciseName).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: F.line, borderRadius: BorderRadius.circular(14)),
        child: SizedBox(
          height: 38,
          child: TabBar(
            controller: controller ?? _tabController,
            isScrollable: names.length > 3,
            tabAlignment: names.length > 3 ? TabAlignment.start : null,
            dividerHeight: 0,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: F.card,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 3,
                    offset: Offset(0, 1)),
              ],
            ),
            labelColor: F.ink,
            unselectedLabelColor: F.sub,
            labelStyle: F.t(14, weight: FontWeight.w700),
            unselectedLabelStyle: F.t(14),
            splashBorderRadius: BorderRadius.circular(10),
            tabs: names
                .map((n) => Tab(
                    child:
                        Text(n, maxLines: 1, overflow: TextOverflow.ellipsis)))
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _focusEditor(int index) {
    final groups = _allSets[index];
    final recent = _allRecentSets[index];
    final recentDate = _allRecentDates[index];
    final recentNumbers = <int>[];
    var normalSetNumber = 0;
    for (final s in recent) {
      if (!s.isDropset) normalSetNumber++;
      recentNumbers.add(normalSetNumber);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
          decoration: F.cardBox(),
          child: Column(
            children: [
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Text('아래 + 세트 추가를 눌러 기록해 보세요',
                      style: F.t(14, color: F.sub)),
                ),
              for (var g = 0; g < groups.length; g++)
                _SetGroupWidget(
                  focus: true,
                  group: groups[g],
                  last: false,
                  onRemoveSet: () => _removeSet(index, g),
                  showAddDropset:
                      !_dropsetHidden(context.watch<HollyProvider>()),
                  onAddDropset: () => _addDropset(index, g),
                  onRemoveDropset: (di) => _removeDropset(index, g, di),
                  onChanged: () => setState(() {}),
                ),
              const SizedBox(height: 16),
              FocusButton(
                  label: '+ 세트 추가',
                  soft: true,
                  height: 52,
                  onPressed: () => _addSet(index)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _historySwipe(
            index,
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              decoration: F.cardBox(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Text('지난 기록', style: F.t(17, weight: FontWeight.w700)),
                    const Spacer(),
                    if (recentDate != null && recent.isNotEmpty)
                      Text(recentDate, style: F.t(14, color: F.sub)),
                    ..._historyNav(index, F.sub),
                  ]),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: F.line),
                  if (recent.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text('지난 기록이 없어요', style: F.t(14, color: F.sub)),
                    )
                  else
                    for (var k = 0; k < recent.length; k++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          border: k == recent.length - 1
                              ? null
                              : const Border(bottom: BorderSide(color: F.line)),
                        ),
                        child: Row(children: [
                          Text(
                              recent[k].isDropset
                                  ? '   └ DROP'
                                  : '${recentNumbers[k]}세트',
                              style: F.t(15,
                                  color: recent[k].isDropset ? F.blue : F.ink2,
                                  weight: recent[k].isDropset
                                      ? FontWeight.w700
                                      : FontWeight.w500)),
                          const Spacer(),
                          Text(
                              '${_fmtKg(recent[k].weightKg)}kg × ${recent[k].reps}회',
                              style: F.t(16, weight: FontWeight.w700)),
                        ]),
                      ),
                ],
              ),
            )),
      ],
    );
  }

  String _fmtKg(num? w) {
    if (w == null) return '0';
    return w == w.roundToDouble() ? w.toInt().toString() : w.toString();
  }

  /// ← (SS) 제목 / 운동 이름들 · 오늘 신발코인
  Widget _buildTopBar(CurrencyProvider currency) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Row(
        children: [
          const N2BackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (widget.isSuperset) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 1),
                        decoration: N2.box(
                            gradient: N2.orangeGradient,
                            radius: 7,
                            shadow: const []),
                        child: const Text('SS',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: N2.ink)),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        widget.isAll
                            ? (widget.routineName ?? '루틴')
                            : widget.isSuperset
                                ? '슈퍼세트'
                                : widget.exercises.first.exerciseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: N2.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  widget.isAll
                      ? '운동 ${widget.groups!.length}개 · 탭을 눌러 넘겨요'
                      : widget.isSuperset
                          ? widget.exercises
                              .map((e) => e.exerciseName)
                              .join(' + ')
                          : widget.exercises.first.target,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: N2.inkSub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (widget.isAll) ...[
            N2IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20, color: N2.line),
              onTap: _goEdit,
            ),
            const SizedBox(width: 8),
          ],
          _CoinCapBadge(currency: currency),
        ],
      ),
    );
  }

  /// 슈퍼세트 운동 탭 (크림 칸 안, 고른 칸만 진한 버튼)
  Widget _buildTabs(
      {TabController? controller, List<String>? labels, double top = 0}) {
    final names =
        labels ?? widget.exercises.map((e) => e.exerciseName).toList();
    final bar = Container(
      margin: EdgeInsets.fromLTRB(16, top, 16, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: N2.chip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: SizedBox(
        height: 40,
        child: TabBar(
          controller: controller ?? _tabController,
          isScrollable: names.length > 3,
          tabAlignment: names.length > 3 ? TabAlignment.start : null,
          dividerHeight: 0,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            gradient: N2.darkGradient,
            borderRadius: BorderRadius.circular(10),
          ),
          labelColor: N2.cream,
          unselectedLabelColor: N2.inkSub,
          labelStyle: const TextStyle(
              fontFamily: 'Paperlogy',
              fontSize: 14,
              fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(
              fontFamily: 'Paperlogy',
              fontSize: 14,
              fontWeight: FontWeight.w500),
          splashBorderRadius: BorderRadius.circular(10),
          tabs: names
              .map((n) => Tab(
                  child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis)))
              .toList(),
        ),
      ),
    );
    // 따라하기는 슈퍼세트 탭만 가리킴 (한 화면 기록은 따라하기 중엔 안 열림)
    return controller == null
        ? TutorialTarget(id: 'log_tabs', child: bar)
        : bar;
  }

  /// 한 화면 기록 바깥 탭 이름: 운동 이름 / 슈퍼세트는 "SS 앞운동+뒷운동"
  List<String> _groupLabels() => [
        for (final g in widget.groups!)
          g.length == 1
              ? widget.exercises[g.first].exerciseName
              : 'SS ${g.map((i) => widget.exercises[i].exerciseName).join('+')}',
      ];

  /// 한 화면 기록 본문: 바깥 탭마다 운동 하나, 슈퍼세트는 안쪽 탭 (묶음 그대로, 사용자 결정 2026-12-28)
  Widget _allView(Widget Function(int) editor, {required bool focus}) {
    final groups = widget.groups!;
    return TabBarView(
      controller: _groupController,
      children: [
        for (var gi = 0; gi < groups.length; gi++)
          groups[gi].length == 1
              ? editor(groups[gi].first)
              : Column(children: [
                  focus
                      ? _focusTabs(controller: _innerControllers[gi], labels: [
                          for (final i in groups[gi])
                            widget.exercises[i].exerciseName
                        ])
                      : _buildTabs(
                          controller: _innerControllers[gi],
                          labels: [
                            for (final i in groups[gi])
                              widget.exercises[i].exerciseName
                          ],
                          top: 10),
                  Expanded(
                    child: TabBarView(
                      controller: _innerControllers[gi],
                      children: [for (final i in groups[gi]) editor(i)],
                    ),
                  ),
                ]),
      ],
    );
  }

  /// ✏️ 루틴 편집: 저장 안 된 기록이 있으면 먼저 물어봄 → 루틴 상세가 편집 상태로 열리고, 저장하면 이 화면이 다시 열림
  Future<void> _goEdit() async {
    if (_isEdited) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('저장하지 않은 기록이 있어요'),
          content: const Text('루틴을 편집하러 가기 전에 지금 기록을 저장할까요?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'skip'),
                child: const Text('저장 안 함')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'save'),
                child: const Text('저장하고 편집')),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'save' && !await _save(showFx: false)) return;
      if (!mounted) return;
    }
    Navigator.pop(context, 'edit');
  }

  Widget _buildEditor(int index) {
    final groups = _allSets[index];
    final recent = _allRecentSets[index];
    final recentDate = _allRecentDates[index];

    // 최근 기록 세트 번호 — 일반 세트만 1, 2, 3… (드롭세트는 번호 없이 DROP)
    final recentNumbers = <int>[];
    var normalSetNumber = 0;
    for (final s in recent) {
      if (!s.isDropset) normalSetNumber++;
      recentNumbers.add(normalSetNumber);
    }

    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      children: [
        // 세트 카드 (무게·횟수 제목 + 세트들)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 6),
          decoration: N2.box(),
          child: Column(
            children: [
              const Row(children: [
                SizedBox(width: 32),
                Expanded(
                    child: Center(
                        child: Text('무게(kg)',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: N2.inkSub)))),
                SizedBox(width: 8),
                Expanded(
                    child: Center(
                        child: Text('횟수',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: N2.inkSub)))),
                SizedBox(width: 40),
              ]),
              const SizedBox(height: 6),
              if (groups.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('아래 + 세트 추가를 눌러 기록해 보세요',
                      style: TextStyle(fontSize: 13, color: N2.inkSub)),
                ),
              ...groups.asMap().entries.map((e) => _SetGroupWidget(
                    group: e.value,
                    last: e.key == groups.length - 1,
                    onRemoveSet: () => _removeSet(index, e.key),
                    showAddDropset:
                        !_dropsetHidden(context.watch<HollyProvider>()),
                    onAddDropset: () => _addDropset(index, e.key),
                    onRemoveDropset: (di) => _removeDropset(index, e.key, di),
                    onChanged: () => setState(() {}), // 저장 안 됨 표시 갱신
                    tutorial: index == 0 && e.key == 0, // 따라하기가 가리킬 첫 세트
                  )),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _target(
          index == 0,
          'log_addset',
          N2Button(
            label: '+ 세트 추가',
            kind: N2ButtonKind.orange,
            height: 50,
            onPressed: () => _addSet(index),
          ),
        ),
        const SizedBox(height: 20),

        // 최근 기록 (옆으로 넘겨 지난 기록 보기)
        _historySwipe(
            index,
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: N2.chip,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Text('최근 기록',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: N2.ink)),
                    if (recentDate != null && recent.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(recentDate,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: N2.inkSub)),
                    ],
                    const Spacer(),
                    ..._historyNav(index, N2.inkSub),
                  ]),
                  const SizedBox(height: 4),
                  if (recent.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('최근 기록이 없습니다.',
                          style: TextStyle(fontSize: 13, color: N2.inkSub)),
                    )
                  else
                    ...recent.asMap().entries.map((entry) {
                      final s = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.isDropset
                                  ? '  └ DROP'
                                  : '${recentNumbers[entry.key]}세트',
                              style: TextStyle(
                                fontSize: 14,
                                color: s.isDropset
                                    ? const Color(0xFFB5701F)
                                    : N2.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text('${s.weightKg}KG · ${s.reps}회',
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: N2.inkSub)),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            )),
        const SizedBox(height: 40),
      ],
    );
    // 따라하기: 세트·드롭세트를 자유롭게 해 보는 단계에서 이 칸 전체를 엶
    return _target(index == 0, 'log_editor', list);
  }
}

// ── 오늘 신발코인 배지 (진한 알약 + 조약돌) ──
class _CoinCapBadge extends StatelessWidget {
  final CurrencyProvider currency;
  const _CoinCapBadge({required this.currency});

  @override
  Widget build(BuildContext context) {
    final isCapped = currency.isCapped;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: N2.darkGradient,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          N2.svg(N2.pebbleSvg, 20),
          const SizedBox(width: 6),
          Text(
            isCapped
                ? '오늘 최대'
                : '${currency.todayShoeCoin} / ${currency.dailyCap}',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: N2.cream),
          ),
        ],
      ),
    );
  }
}

/// 아래 저장 버튼: 켜지면 주황, 꺼지면 옅은 점선 칸
class _SaveButton extends StatelessWidget {
  final String label;
  final bool saving;
  final VoidCallback? onPressed;
  const _SaveButton(
      {super.key, required this.label, required this.saving, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final text = saving
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: N2.ink))
        : Text(label,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: enabled ? N2.ink : const Color(0xFFA89176)));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: enabled
          ? Container(
              height: 54,
              alignment: Alignment.center,
              decoration: N2.box(gradient: N2.orangeGradient, radius: 14),
              child: text,
            )
          : CustomPaint(
              foregroundPainter: _DashedRRect(),
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2D3BC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: text,
              ),
            ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC9B596)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), const Radius.circular(14));
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, (d + 6).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _target(bool on, String id, Widget child, {bool Function()? canNext}) =>
    on ? TutorialTarget(id: id, canNext: canNext, child: child) : child;

// 따라하기: 무게·횟수를 둘 다 적었는지 (연한 예시 숫자는 적은 게 아님)
bool _filled(_SetInput s) =>
    s.weightController.text.trim().isNotEmpty &&
    s.repsController.text.trim().isNotEmpty;

class _SetGroup {
  int setNumber;
  final _SetInput main;
  final List<_SetInput> dropsets;

  _SetGroup({required this.setNumber})
      : main = _SetInput(),
        dropsets = [];
}

class _SetInput {
  final TextEditingController weightController = TextEditingController();
  final TextEditingController repsController = TextEditingController();

  // 마지막으로 저장된 값 (다르면 칸을 회색으로)
  String savedWeight = '';
  String savedReps = '';

  void markSaved() {
    savedWeight = weightController.text;
    savedReps = repsController.text;
  }
}

class _SetGroupWidget extends StatelessWidget {
  final _SetGroup group;
  final bool last;
  final VoidCallback onRemoveSet;
  final bool showAddDropset; // false = '드롭세트 추가' 버튼 숨김 (이미 있는 DROP 줄은 보임)
  final VoidCallback onAddDropset;
  final void Function(int) onRemoveDropset;
  final VoidCallback onChanged;
  final bool tutorial;
  final bool focus; // 집중모드 모양

  const _SetGroupWidget({
    this.tutorial = false,
    this.focus = false,
    this.last = false,
    required this.group,
    required this.onRemoveSet,
    required this.showAddDropset,
    required this.onAddDropset,
    required this.onRemoveDropset,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (focus) return _focusBuild();
    return Column(
      children: [
        _target(tutorial, 'log_set',
            _row('${group.setNumber}', group.main, false, onRemoveSet),
            canNext: () => _filled(group.main)),
        ...group.dropsets.asMap().entries.map((e) => _target(
            tutorial && e.key == 0,
            'log_drop_row',
            _row('DROP', e.value, true, () => onRemoveDropset(e.key)),
            canNext: () => _filled(e.value))),
        if (showAddDropset)
          Align(
            alignment: Alignment.centerLeft,
            child: _target(
                tutorial,
                'log_drop',
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAddDropset,
                  child: const Padding(
                    padding: EdgeInsets.fromLTRB(32, 2, 12, 10),
                    child: Text('↳ 드롭세트 추가',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: N2.inkSub)),
                  ),
                )),
          ),
        if (!last)
          const Divider(height: 8, thickness: 1.5, color: Color(0xFFE6CFAB)),
      ],
    );
  }

  // 집중모드: '1세트' · [무게 kg] [횟수 회] ✕ / ↳ 드롭세트 추가 / 아래 구분선
  Widget _focusBuild() {
    return Container(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: F.line))),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _focusRow('${group.setNumber}세트', group.main, false, onRemoveSet),
          for (var d = 0; d < group.dropsets.length; d++)
            _focusRow(
                'DROP', group.dropsets[d], true, () => onRemoveDropset(d)),
          if (showAddDropset)
            Padding(
              padding: const EdgeInsets.only(left: 54),
              child: GestureDetector(
                onTap: onAddDropset,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                      color: F.bg, borderRadius: BorderRadius.circular(8)),
                  child: Text('↳ 드롭세트 추가',
                      style: F.t(13, weight: FontWeight.w600, color: F.ink2)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _focusRow(
      String label, _SetInput input, bool isDrop, VoidCallback onRemove) {
    Widget field(
            String title, TextEditingController c, String saved, String unit) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: F.t(13, color: F.sub)),
              const SizedBox(height: 6),
              _Num(
                  controller: c,
                  savedText: saved,
                  hint: '',
                  onChanged: onChanged,
                  focus: true,
                  unit: unit),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 44,
            height: 52,
            child: Align(
              alignment: Alignment.centerLeft,
              child: isDrop
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 3),
                      decoration: BoxDecoration(
                          color: F.blueSoft,
                          borderRadius: BorderRadius.circular(6)),
                      child: Text('DROP',
                          maxLines: 1,
                          softWrap: false,
                          style:
                              F.t(10, weight: FontWeight.w700, color: F.blue)),
                    )
                  : Text(label,
                      maxLines: 1,
                      softWrap: false,
                      style: F.t(16, weight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 10),
          field('무게', input.weightController, input.savedWeight, 'kg'),
          const SizedBox(width: 10),
          field('횟수', input.repsController, input.savedReps, '회'),
          SizedBox(
            width: 36,
            height: 52,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.close_rounded, color: F.faint, size: 22),
              onPressed: onRemove,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
      String label, _SetInput input, bool isDrop, VoidCallback onRemove) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          // 세트 줄과 DROP 줄의 입력칸이 같은 자리에서 시작하도록 폭을 같게
          SizedBox(
            width: 50,
            child: isDrop
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      decoration: N2.box(
                          gradient: N2.orangeGradient,
                          radius: 6,
                          shadow: const []),
                      child: const Text('DROP',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                              fontSize: 10,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: N2.ink)),
                    ),
                  )
                : Text(label,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: N2.ink)),
          ),
          Expanded(
              child: _Num(
                  controller: input.weightController,
                  savedText: input.savedWeight,
                  hint: '20',
                  onChanged: onChanged)),
          const SizedBox(width: 8),
          Expanded(
              child: _Num(
                  controller: input.repsController,
                  savedText: input.savedReps,
                  hint: '10',
                  onChanged: onChanged)),
          SizedBox(
            width: 40,
            child: IconButton(
              icon: Icon(Icons.cancel_outlined,
                  color: isDrop ? N2.red.withOpacity(0.7) : N2.inkSub,
                  size: 24),
              onPressed: onRemove,
            ),
          ),
        ],
      ),
    );
  }
}

class _Num extends StatelessWidget {
  final TextEditingController controller;
  final String savedText; // 저장된 값과 다르면 칸을 회색으로
  final String hint;
  final VoidCallback onChanged;
  final bool focus; // 집중모드: 회색 칸 + 오른쪽 정렬 숫자 + 단위
  final String unit;
  const _Num({
    required this.controller,
    required this.savedText,
    required this.hint,
    required this.onChanged,
    this.focus = false,
    this.unit = '',
  });

  @override
  Widget build(BuildContext context) {
    final unsaved = controller.text != savedText;
    if (focus) {
      // 저장 안 됨 = 진한 회색 칸 + 흰 글씨 (기본 모드와 같은 규칙)
      // 칸이 좁으면(폭 320·344 폰) 여백·글씨를 줄임 — "60.0"이 "60.("로 잘렸음 (2026-12-31)
      return LayoutBuilder(builder: (context, box) {
        final compact = box.maxWidth < 112;
        return Container(
          height: 52,
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
          decoration: BoxDecoration(
            color: unsaved ? const Color(0xFFA7B0BA) : F.bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))
                ],
                textAlign: TextAlign.right,
                textInputAction: TextInputAction.next,
                onChanged: (_) => onChanged(),
                style: F.t(compact ? 18 : 22,
                    weight: FontWeight.w700,
                    color: unsaved ? Colors.white : F.ink),
                onTap: () => controller.selection = TextSelection(
                    baseOffset: 0, extentOffset: controller.text.length),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            SizedBox(width: compact ? 2 : 4),
            Text(unit,
                style: F.t(compact ? 12 : 15,
                    color: unsaved ? Colors.white : F.sub)),
          ]),
        );
      });
    }
    return Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: unsaved
            ? const Color(0xFFA39C93) // 저장 안 됨 = 회색 칸
            : const Color(0xFFFFF8EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: N2.line),
      ),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
        textAlign: TextAlign.center,
        textInputAction: TextInputAction.next,
        onChanged: (_) => onChanged(),
        style: TextStyle(
            color: unsaved ? Colors.white : N2.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700),
        onTap: () => controller.selection =
            TextSelection(baseOffset: 0, extentOffset: controller.text.length),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
              color: Color(0xFFD9C7AA),
              fontSize: 22,
              fontWeight: FontWeight.w700),
          border: InputBorder.none,
          isCollapsed: true,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

// 지난 기록 하나 (날짜 + 세트)
class _PastRecord {
  final String date;
  final List<WorkoutSetModel> sets;
  const _PastRecord(this.date, this.sets);
}
