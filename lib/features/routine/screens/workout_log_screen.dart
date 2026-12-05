import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../data/models/routine_model.dart';
import '../../../data/models/workout_model.dart';
import '../../../data/repositories/routine_repository.dart';
import '../../currency/provider/currency_provider.dart';
import '../save_fx/save_fx_controller.dart';
import '../../tutorial/routine_tutorial.dart';

class WorkoutLogScreen extends StatefulWidget {
  final List<RoutineExerciseModel> exercises;

  const WorkoutLogScreen({super.key, required this.exercises});

  factory WorkoutLogScreen.single(RoutineExerciseModel exercise) =>
      WorkoutLogScreen(exercises: [exercise]);

  factory WorkoutLogScreen.superset(List<RoutineExerciseModel> exercises) =>
      WorkoutLogScreen(exercises: exercises);

  bool get isSuperset => exercises.length > 1;

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen>
    with TickerProviderStateMixin {
  final _repository = RoutineRepository();
  late TabController? _tabController;

  late List<List<_SetGroup>> _allSets;
  late List<List<WorkoutSetModel>> _allRecentSets;
  late List<String?> _allRecentDates; // "최근 기록" 옆에 표시할 날짜

  bool _isSaving = false;
  bool _isLoaded = false;

  // 저장된 상태(불러온 직후·저장 직후)의 기록 모양. 지금 입력과 다르면 "저장 안 됨"
  String? _savedSignature;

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

    _allSets = List.generate(widget.exercises.length, (_) => []);
    _allRecentSets = List.generate(widget.exercises.length, (_) => []);
    _allRecentDates = List.generate(widget.exercises.length, (_) => null);

    _coinAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _coinFade = Tween<double>(begin: 1, end: 0)
        .animate(CurvedAnimation(parent: _coinAnim, curve: Curves.easeOut));
    _coinSlide = Tween<Offset>(begin: Offset.zero, end: const Offset(0, -1.5))
        .animate(CurvedAnimation(parent: _coinAnim, curve: Curves.easeOut));

    _saveFx = SaveFxController(vsync: this)..prepare();

    _loadAll();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => RoutineTutorial.instance.event('log_opened'));
  }

  @override
  void dispose() {
    _tabController?.dispose();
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

  bool get _isDirty =>
      _isLoaded && _savedSignature != null && _signature() != _savedSignature;

  // 지금 입력을 "저장됨"으로 표시 (칸 글씨가 흰색으로)
  void _markAllSaved() {
    _savedSignature = _signature();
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
        backgroundColor: const Color(0xFF1C0E04),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('저장하지 않은 기록이 있어요',
            style: TextStyle(color: Colors.white, fontSize: 18)),
        content: const Text('저장하지 않고 나가면 입력한 기록이 사라져요.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child:
                const Text('저장 안 함', style: TextStyle(color: Colors.white54)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF4A259),
                foregroundColor: Colors.black),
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
            _allRecentSets[index] = response.previousSets;
            _allRecentDates[index] = response.previousLoggedDate;
          } else {
            _allSets[index] = [_SetGroup(setNumber: 1)];
            _allRecentSets[index] = response.sets;
            _allRecentDates[index] = response.loggedDate;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _allSets[index] = [_SetGroup(setNumber: 1)]);
      }
    }
  }

  List<_SetGroup> _buildGroupsFromSets(List<WorkoutSetModel> sets) {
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

    return groups.isEmpty ? [_SetGroup(setNumber: 1)] : groups;
  }

  void _addSet(int index) {
    setState(() {
      final groups = _allSets[index];
      final group = _SetGroup(setNumber: groups.length + 1);
      if (groups.isNotEmpty) {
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
    WidgetsBinding.instance
        .addPostFrameCallback((_) => RoutineTutorial.instance.event('dropset_added'));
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

    if (!mounted) return false;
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
    if (showFx) _saveFx.play(context, _saveButtonKey);
    RoutineTutorial.instance.event('workout_saved');
    context.read<CurrencyProvider>().load();

    if (totalGranted > 0) {
      setState(() => _lastGranted = totalGranted);
      _coinAnim.forward(from: 0);
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Text(totalGranted > 0 ? '저장되었습니다.  👟 +$totalGranted' : '저장되었습니다.'),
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
    final dirty = _isDirty;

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
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: const Color(0xFF160d1f),
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.white),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.maybePop(context),
            ),
            title: widget.isSuperset
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4A259).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('SS',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFF4A259),
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 6),
                        const Text('슈퍼세트',
                            style: TextStyle(
                                fontSize: 14, color: Color(0xFFF4A259))),
                      ]),
                      Text(
                        widget.exercises.map((e) => e.exerciseName).join(' + '),
                        style:
                            const TextStyle(fontSize: 13, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  )
                : Text(widget.exercises.first.exerciseName,
                    style: const TextStyle(color: Colors.white)),
            actions: [
              _CoinCapBadge(currency: currency),
              const SizedBox(width: 8),
            ],
            bottom: widget.isSuperset
                ? _tutorialTabs(TabBar(
                    controller: _tabController,
                    isScrollable: widget.exercises.length > 3,
                    indicatorColor: const Color(0xFFF4A259),
                    labelColor: const Color(0xFFF4A259),
                    unselectedLabelColor: Colors.white38,
                    tabs: widget.exercises
                        .map((e) => Tab(text: e.exerciseName))
                        .toList(),
                  ))
                : null,
          ),
          body: Stack(
            children: [
              !_isLoaded
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white))
                  : widget.isSuperset
                      ? TabBarView(
                          controller: _tabController,
                          children: List.generate(
                              widget.exercises.length, (i) => _buildEditor(i)),
                        )
                      : _buildEditor(0),

              // 코인 획득 애니메이션
              if (_lastGranted > 0)
                Positioned(
                  top: 60,
                  right: 20,
                  child: AnimatedBuilder(
                    animation: _coinAnim,
                    builder: (_, __) => FadeTransition(
                      opacity: _coinFade,
                      child: SlideTransition(
                        position: _coinSlide,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4A259),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF4A259).withOpacity(0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('👟', style: TextStyle(fontSize: 16)),
                              const SizedBox(width: 4),
                              Text('+$_lastGranted',
                                  style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.bold,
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
          bottomNavigationBar: Container(
            color: const Color(0xFF160d1f),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dirty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.circle,
                                size: 8, color: Colors.white.withOpacity(0.4)),
                            const SizedBox(width: 6),
                            Text('저장하지 않은 기록이 있어요 (회색 칸)',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withOpacity(0.5))),
                          ],
                        ),
                      ),
                    AnimatedBuilder(
                      animation: _saveFx.anim,
                      builder: (_, child) => Transform.scale(
                          scale: _saveFx.pressScale, child: child),
                      child: TutorialTarget(
                        id: 'log_save',
                        child: ElevatedButton(
                        key: _saveButtonKey,
                        // 이미 저장한 그대로면(바뀐 게 없으면) 또는 적은 기록이 없으면 꺼짐 → 연타·빈 저장 방지
                        onPressed: _isSaving || !_isDirty || !_hasInput ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF4A259),
                          foregroundColor: Colors.black,
                          disabledBackgroundColor:
                              Colors.white.withOpacity(0.1),
                          minimumSize: const Size(double.infinity, 52),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.black))
                            : Text(
                                widget.isSuperset ? '슈퍼세트 저장하기' : '저장하기',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      )),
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

  // 따라하기: 슈퍼세트 탭 설명 (AppBar bottom 자리라 크기를 그대로 넘김)
  PreferredSizeWidget _tutorialTabs(TabBar tabs) => PreferredSize(
        preferredSize: tabs.preferredSize,
        child: TutorialTarget(id: 'log_tabs', child: tabs),
      );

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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const SizedBox(width: 56),
            Expanded(
                child: Center(
                    child: Text('무게(kg)',
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.4))))),
            const SizedBox(width: 8),
            Expanded(
                child: Center(
                    child: Text('횟수',
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.4))))),
            const SizedBox(width: 40),
          ]),
        ),
        ...groups.asMap().entries.map((e) => _SetGroupWidget(
              group: e.value,
              onRemoveSet: () => _removeSet(index, e.key),
              onAddDropset: () => _addDropset(index, e.key),
              onRemoveDropset: (di) => _removeDropset(index, e.key, di),
              onChanged: () => setState(() {}), // 저장 안 됨 표시 갱신
              tutorial: index == 0 && e.key == 0, // 따라하기가 가리킬 첫 세트
            )),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: _target(index == 0, 'log_addset', OutlinedButton(
            onPressed: () => _addSet(index),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFF4A259),
              side: const BorderSide(color: Color(0xFFF4A259), width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('+ 세트 추가',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          )),
        ),

        // 최근 기록
        Divider(height: 32, color: Colors.white.withOpacity(0.08)),
        Row(children: [
          Text('최근 기록',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.white.withOpacity(0.8))),
          if (recentDate != null && recent.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(recentDate,
                style: TextStyle(
                    fontSize: 13, color: Colors.white.withOpacity(0.4))),
          ],
        ]),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          Text('최근 기록이 없습니다.',
              style: TextStyle(color: Colors.white.withOpacity(0.3)))
        else
          ...recent.asMap().entries.map((entry) {
            final s = entry.value;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.isDropset ? '  └ DROP' : '${recentNumbers[entry.key]}세트',
                    style: TextStyle(
                      color:
                          s.isDropset ? const Color(0xFFF4A259) : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('${s.weightKg}KG · ${s.reps}회',
                      style: TextStyle(color: Colors.white.withOpacity(0.4))),
                ],
              ),
            );
          }),
        const SizedBox(height: 80),
      ],
    );
    // 따라하기: 세트·드롭세트를 자유롭게 해 보는 단계에서 이 칸 전체를 엶
    return _target(index == 0, 'log_editor', list);
  }
}

// ── 코인 캡 배지 ──
class _CoinCapBadge extends StatelessWidget {
  final CurrencyProvider currency;
  const _CoinCapBadge({required this.currency});

  @override
  Widget build(BuildContext context) {
    final isCapped = currency.isCapped;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isCapped
            ? Colors.white.withOpacity(0.06)
            : const Color(0xFFF4A259).withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('👟', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 4),
          Text(
            isCapped
                ? '오늘 최대'
                : '${currency.todayShoeCoin} / ${currency.dailyCap}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isCapped
                  ? Colors.white.withOpacity(0.3)
                  : const Color(0xFFF4A259),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _target(bool on, String id, Widget child, {bool Function()? canNext}) =>
    on ? TutorialTarget(id: id, canNext: canNext, child: child) : child;

// 따라하기: 무게·횟수를 둘 다 적었는지 (연한 예시 숫자는 적은 게 아님)
bool _filled(_SetInput s) =>
    s.weightController.text.trim().isNotEmpty && s.repsController.text.trim().isNotEmpty;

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
  final VoidCallback onRemoveSet;
  final VoidCallback onAddDropset;
  final void Function(int) onRemoveDropset;
  final VoidCallback onChanged;
  final bool tutorial;

  const _SetGroupWidget({
    this.tutorial = false,
    required this.group,
    required this.onRemoveSet,
    required this.onAddDropset,
    required this.onRemoveDropset,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _target(tutorial, 'log_set', _row('${group.setNumber}', group.main, false, onRemoveSet),
            canNext: () => _filled(group.main)),
        ...group.dropsets.asMap().entries.map((e) => Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: _target(tutorial && e.key == 0, 'log_drop_row',
                  _row('DROP', e.value, true, () => onRemoveDropset(e.key)),
                  canNext: () => _filled(e.value)),
            )),
        Align(
          alignment: Alignment.centerLeft,
          child: _target(tutorial, 'log_drop', TextButton(
            onPressed: onAddDropset,
            child: Text('↳ 드롭세트 추가',
                style: TextStyle(
                    fontSize: 13, color: Colors.white.withOpacity(0.3))),
          )),
        ),
        Divider(color: Colors.white.withOpacity(0.08)),
      ],
    );
  }

  Widget _row(
      String label, _SetInput input, bool isDrop, VoidCallback onRemove) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: isDrop
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4A259).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('DROP',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFF4A259),
                            fontWeight: FontWeight.bold)),
                  )
                : Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.white)),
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
          IconButton(
            icon: Icon(Icons.cancel_outlined,
                color: isDrop
                    ? Colors.red.withOpacity(0.5)
                    : Colors.white.withOpacity(0.2),
                size: 20),
            onPressed: onRemove,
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
  const _Num({
    required this.controller,
    required this.savedText,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final unsaved = controller.text != savedText;
    return Container(
      decoration: BoxDecoration(
        color: unsaved
            ? const Color(0xFF5A5A5A) // 저장 안 됨 = 회색 칸
            : const Color(0xFF0D0A1A).withOpacity(0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: unsaved
                ? const Color(0xFF9E9E9E)
                : const Color(0xFF8B5E3C).withOpacity(0.4)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
        textAlign: TextAlign.center,
        textInputAction: TextInputAction.next,
        onChanged: (_) => onChanged(),
        style: const TextStyle(
            color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        onTap: () => controller.selection =
            TextSelection(baseOffset: 0, extentOffset: controller.text.length),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle:
              TextStyle(color: Colors.white.withOpacity(0.2), fontSize: 18),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}
