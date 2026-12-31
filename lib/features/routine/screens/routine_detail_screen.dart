import 'package:flutter/material.dart';
import '../../../core/widgets/reorder_proxy.dart';
import '../../../data/models/routine_model.dart';
import '../../../data/repositories/routine_repository.dart';
import 'exercise_pick_screen.dart';
import 'workout_log_screen.dart';
import '../../tutorial/routine_tutorial.dart';
import 'package:provider/provider.dart';
import '../../auth/provider/auth_provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../core/widgets/focus_ui.dart';
import '../../../core/view_mode/view_mode_provider.dart';
import '../../holly/provider/holly_provider.dart';
import '../../../core/widgets/max_width.dart';

class RoutineDetailScreen extends StatefulWidget {
  final RoutineModel routine;
  const RoutineDetailScreen({super.key, required this.routine});

  @override
  State<RoutineDetailScreen> createState() => _RoutineDetailScreenState();
}

const _editGuideStyle =
    TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: N2.inkSub);

class _RoutineDetailScreenState extends State<RoutineDetailScreen> {
  final _tutorial = RoutineTutorial.instance;
  final _repository = RoutineRepository();
  bool _isEditMode = false;
  bool _isSaving = false;
  late List<_RowItem> _rows;
  final Set<int> _selecting = {};
  List<_RowItem>? _rowsSnapshot;
  // 한 화면 기록에서 ✏️로 편집하러 왔으면: 편집 저장 뒤 이 탭으로 기록 화면을 다시 엶
  int? _reopenGroup;

  @override
  void initState() {
    super.initState();
    _initRows(widget.routine.exercises);
    _refreshFromServer();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) {
      _tutorial.event('detail_opened', id: widget.routine.id);
      // 루틴에 처음 들어옴 → 운동 기록하기 따라하기 (퀘스트 '첫 운동 기록하기'가 진행 중일 때만). 집중모드는 끔
      if (context.read<ViewModeProvider>().isFocus) return;
      _tutorial.maybeAutoStart(
          TutorialKind.log, context.read<AuthProvider>().user?.uuid ?? '');
    });
    // 따라하기: 슈퍼세트로 묶을 운동 2개를 골랐는지
    _tutorial.conditions['edit_two'] = _hasTwoSelected;
  }

  bool _hasTwoSelected() => _selecting.length >= 2;

  @override
  void dispose() {
    if (_tutorial.conditions['edit_two'] == _hasTwoSelected) {
      _tutorial.conditions.remove('edit_two');
    }
    super.dispose();
  }

  Future<void> _refreshFromServer() async {
    try {
      final fresh = await _repository.getRoutine(widget.routine.id);
      if (mounted) setState(() => _initRows(fresh.exercises));
    } catch (_) {}
  }

  void _initRows(List<RoutineExerciseModel> exercises) {
    final rows = <_RowItem>[];
    final visited = <int>{};

    for (int i = 0; i < exercises.length; i++) {
      if (visited.contains(i)) continue;
      final ex = exercises[i];
      if (ex.supersetGroup == null) {
        rows.add(_SingleItem(exercise: ex));
      } else {
        final group = <RoutineExerciseModel>[ex];
        visited.add(i);
        for (int j = i + 1; j < exercises.length; j++) {
          if (exercises[j].supersetGroup == ex.supersetGroup) {
            group.add(exercises[j]);
            visited.add(j);
          }
        }
        rows.add(_SupersetItem(exercises: group, groupId: ex.supersetGroup!));
      }
    }
    _rows = rows;
  }

  int get _totalExerciseCount => _rows.fold(
      0, (sum, r) => sum + (r is _SupersetItem ? r.exercises.length : 1));

  Set<int> get _currentExerciseIds {
    final ids = <int>{};
    for (final row in _rows) {
      if (row is _SingleItem) ids.add(row.exercise.exerciseId);
      if (row is _SupersetItem) {
        ids.addAll(row.exercises.map((e) => e.exerciseId));
      }
    }
    return ids;
  }

  List<Map<String, dynamic>> _buildExercisesPayload() {
    final exercises = <Map<String, dynamic>>[];
    int order = 0;
    for (final row in _rows) {
      if (row is _SingleItem) {
        exercises.add({
          'exerciseId': row.exercise.exerciseId,
          'orderIndex': order++,
          'supersetGroup': null,
        });
      } else if (row is _SupersetItem) {
        for (final ex in row.exercises) {
          exercises.add({
            'exerciseId': ex.exerciseId,
            'orderIndex': order++,
            'supersetGroup': row.groupId,
          });
        }
      }
    }
    return exercises;
  }

  Future<void> _addExercisesAndSave(List exercises) async {
    setState(() => _isSaving = true);
    try {
      for (final ex in exercises) {
        _rows.add(_SingleItem(
          exercise: RoutineExerciseModel(
            id: -DateTime.now().millisecondsSinceEpoch,
            exerciseId: ex.id,
            exerciseName: ex.name,
            target: ex.target,
            orderIndex: _rows.length,
          ),
        ));
      }

      final saved = await _repository.saveRoutineDetail(
          widget.routine.id, _buildExercisesPayload());

      if (mounted) setState(() => _initRows(saved.exercises));
    } catch (_) {
      if (mounted) {
        setState(() {
          _rows.removeWhere((r) => r is _SingleItem && r.exercise.id < 0);
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('운동 추가에 실패했습니다.'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _toggleSelect(int index) {
    if (_rows[index] is! _SingleItem) return;
    setState(() {
      if (_selecting.contains(index)) {
        _selecting.remove(index);
      } else {
        _selecting.add(index);
      }
    });
  }

  void _applySuperset() {
    if (_selecting.length < 2) return;
    final indices = _selecting.toList()..sort();
    final groupId = DateTime.now().millisecondsSinceEpoch % 100000;
    final exercises =
    indices.map((i) => (_rows[i] as _SingleItem).exercise).toList();

    setState(() {
      for (final i in indices.reversed) _rows.removeAt(i);
      _rows.insert(
          indices.first, _SupersetItem(exercises: exercises, groupId: groupId));
      _selecting.clear();
    });
    _tutorial.event('superset_made');
  }

  void _breakSuperset(int rowIndex) {
    setState(() {
      final superset = _rows[rowIndex] as _SupersetItem;
      final singles =
      superset.exercises.map((e) => _SingleItem(exercise: e)).toList();
      _rows.removeAt(rowIndex);
      _rows.insertAll(rowIndex, singles);
      _selecting.clear();
    });
  }

  void _removeRow(int index) {
    final removed = _rows[index];
    setState(() {
      _rows.removeAt(index);
      final newSelecting = <int>{};
      for (final i in _selecting) {
        if (i < index) newSelecting.add(i);
        else if (i > index) newSelecting.add(i - 1);
      }
      _selecting..clear()..addAll(newSelecting);
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(removed is _SingleItem
          ? '\'${removed.exercise.exerciseName}\' 삭제됨'
          : '슈퍼세트 삭제됨'),
      action: SnackBarAction(
        label: '되돌리기',
        onPressed: () => setState(() => _rows.insert(index, removed)),
      ),
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ));
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      final saved = await _repository.saveRoutineDetail(
          widget.routine.id, _buildExercisesPayload());

      if (mounted) {
        setState(() {
          _isEditMode = false;
          _selecting.clear();
          _rowsSnapshot = null;
          _initRows(saved.exercises);
          _isSaving = false;
        });
        _tutorial.event('edit_saved');
        final reopen = _reopenGroup;
        _reopenGroup = null;
        if (reopen != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openAll(reopen);
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Row(children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('저장되었습니다.'),
          ]),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: const Duration(seconds: 2),
        ));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Row(children: [
            Icon(Icons.error_outline, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('저장에 실패했습니다.'),
          ]),
          backgroundColor: N2.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
      }
    }
  }

  void _exitEditMode() {
    _reopenGroup = null;
    setState(() {
      _isEditMode = false;
      _selecting.clear();
      if (_rowsSnapshot != null) {
        _rows = List.from(_rowsSnapshot!);
        _rowsSnapshot = null;
      }
    });
  }

  /// 루틴 상세·편집 (2026-12-06 시안 N2 05·06). 집중모드면 같은 기능 + 흰·파랑 모양 (2026-12-08)
  @override
  Widget build(BuildContext context) {
    if (isFocusMode(context)) return _buildFocus();
    return PopScope(
      canPop: !_isEditMode,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _isEditMode) _exitEditMode();
      },
      child: Scaffold(
        backgroundColor: N2.bg,
        body: MaxSafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _isEditMode ? _buildEditMode() : _buildNormalMode(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────── 집중모드 (시안 focus/02_routine_detail · 03_routine_edit) ─────────

  Future<void> _openPick() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExercisePickScreen(
          alreadyAdded: _currentExerciseIds,
          onComplete: (exercises) async => _addExercisesAndSave(exercises),
        ),
      ),
    );
  }

  /// 운동(또는 슈퍼세트)을 눌렀을 때. 홀리 '한 화면 기록'이 켜져 있으면 루틴 전체를 탭으로 (2026-12-28)
  Future<void> _openLog(_RowItem row) async {
    final all = context.read<HollyProvider>().allInOne && !_tutorial.active;
    if (!all) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => row is _SingleItem
                  ? WorkoutLogScreen.single(row.exercise)
                  : WorkoutLogScreen.superset((row as _SupersetItem).exercises)));
      return;
    }
    await _openAll(_rows.indexOf(row));
  }

  Future<void> _openAll(int start) async {
    if (_rows.isEmpty) return;
    final groups = [
      for (final r in _rows)
        r is _SingleItem ? [r.exercise] : (r as _SupersetItem).exercises,
    ];
    final at = start.clamp(0, groups.length - 1);
    final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (_) => WorkoutLogScreen.routine(
                name: widget.routine.name, groups: groups, initialGroup: at)));
    if (result == 'edit' && mounted) {
      _reopenGroup = at;
      _enterEdit();
    }
  }

  void _enterEdit() => setState(() {
        _isEditMode = true;
        _selecting.clear();
        _rowsSnapshot = List.from(_rows);
      });

  Widget _buildFocus() {
    return PopScope(
      canPop: !_isEditMode,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _isEditMode) _exitEditMode();
      },
      child: Scaffold(
        backgroundColor: F.bg,
        body: MaxColumn(
          children: [
            FocusHeader(
              title: widget.routine.name,
              subtitle: _isEditMode
                  ? '총 $_totalExerciseCount개의 운동'
                  : '$_totalExerciseCount개 운동',
              onBack: () => _isEditMode ? _exitEditMode() : Navigator.maybePop(context),
              actions: _isEditMode
                  ? [
                      _isSaving
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: F.blue)))
                          : FocusPill('저장', blue: true, onTap: _saveChanges),
                    ]
                  : [
                      if (_isSaving)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2, color: F.blue)),
                        )
                      else
                        IconButton(
                          onPressed: _openPick,
                          icon: const Icon(Icons.add_rounded, size: 28, color: F.ink),
                        ),
                      IconButton(
                        onPressed: _enterEdit,
                        icon: const Icon(Icons.tune_rounded, size: 26, color: F.ink),
                      ),
                    ],
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _isEditMode ? _focusEdit() : _focusNormal(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 보기: 혼자 운동은 이어서 한 흰 카드에 번호 줄, 슈퍼세트는 따로 카드
  Widget _focusNormal() {
    if (_rows.isEmpty) {
      return Center(
        key: const ValueKey('f_empty'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.fitness_center, size: 44, color: F.faint),
          const SizedBox(height: 12),
          Text('오른쪽 위 + 로 운동을 추가해보세요', style: F.t(15, color: F.sub)),
        ]),
      );
    }
    final blocks = <Widget>[];
    var n = 0;
    var singles = <Widget>[];
    void flush() {
      if (singles.isEmpty) return;
      blocks.add(Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: F.cardBox(),
        child: Column(children: [
          for (var i = 0; i < singles.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: F.line),
            singles[i],
          ],
        ]),
      ));
      singles = [];
    }

    for (final row in _rows) {
      if (row is _SingleItem) {
        n++;
        singles.add(_FocusExerciseRow(
          number: n,
          ex: row.exercise,
          onTap: () => _openLog(row),
        ));
      } else {
        flush();
        final ss = row as _SupersetItem;
        n += ss.exercises.length;
        blocks.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openLog(ss),
            child: _FocusSupersetCard(
              item: ss,
              trailing: const Icon(Icons.chevron_right_rounded, size: 24, color: F.faint),
            ),
          ),
        ));
      }
    }
    flush();
    return ListView(
      key: const ValueKey('f_normal'),
      padding: EdgeInsets.fromLTRB(
          12, 12, 12, 24 + MediaQuery.of(context).viewPadding.bottom),
      children: blocks,
    );
  }

  /// 편집: 안내 띠 + 끌어서 순서 / 옆으로 밀어 삭제 / 동그라미로 슈퍼세트
  Widget _focusEdit() {
    return Column(
      key: const ValueKey('f_edit'),
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
              color: F.line, borderRadius: BorderRadius.circular(16)),
          child: _selecting.isEmpty
              ? Row(children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: F.ink2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('옆으로 밀어 삭제 · 동그라미로 슈퍼세트 묶기 · ≡ 끌어서 순서 변경',
                        style: F.t(13, color: F.ink2, height: 1.4)),
                  ),
                ])
              : Row(children: [
                  Text('${_selecting.length}개 선택',
                      style: F.t(14, weight: FontWeight.w700, color: F.blue)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => setState(() => _selecting.clear()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('취소', style: F.t(14, color: F.ink2)),
                    ),
                  ),
                  Opacity(
                    opacity: _selecting.length >= 2 ? 1 : 0.4,
                    child: FocusPill('슈퍼세트로 묶기',
                        blue: true,
                        onTap: _selecting.length >= 2 ? _applySuperset : null),
                  ),
                ]),
        ),
        Expanded(
          child: ReorderableListView.builder(
            proxyDecorator: reorderProxyDecorator,
            padding: EdgeInsets.fromLTRB(
                12, 12, 12, 24 + MediaQuery.of(context).viewPadding.bottom),
            buildDefaultDragHandles: false,
            itemCount: _rows.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex--;
              setState(() {
                final item = _rows.removeAt(oldIndex);
                _rows.insert(newIndex, item);
                _selecting.clear();
              });
            },
            itemBuilder: (_, i) {
              final row = _rows[i];
              if (row is _SingleItem) {
                final selected = _selecting.contains(i);
                return Dismissible(
                  key: ValueKey('fs_${row.exercise.exerciseId}_$i'),
                  direction: DismissDirection.endToStart,
                  dismissThresholds: const {DismissDirection.endToStart: 0.35},
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                        color: F.red, borderRadius: BorderRadius.circular(20)),
                    child: Text('삭제',
                        style: F.t(14, weight: FontWeight.w700, color: Colors.white)),
                  ),
                  onDismissed: (_) => _removeRow(i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    decoration: F.cardBox().copyWith(
                        color: selected ? F.blueSoft : F.card,
                        border: Border.all(color: selected ? F.blue : F.line)),
                    child: Row(children: [
                      GestureDetector(
                        onTap: () => _toggleSelect(i),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? F.blue : Colors.transparent,
                            border: Border.all(
                                color: selected ? F.blue : F.radio, width: 2.5),
                          ),
                          child: selected
                              ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: _FocusName(row.exercise)),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(Icons.drag_handle_rounded, size: 24, color: F.faint),
                        ),
                      ),
                    ]),
                  ),
                );
              }
              final ss = row as _SupersetItem;
              return Padding(
                key: ValueKey('fss_${ss.groupId}_$i'),
                padding: const EdgeInsets.only(bottom: 8),
                child: _FocusSupersetCard(
                  item: ss,
                  leading: ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.only(right: 10),
                      child: Icon(Icons.drag_handle_rounded, size: 24, color: F.faint),
                    ),
                  ),
                  trailing: FocusPill('묶음 해제', onTap: () => _breakSuperset(i)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// ← 제목/운동 수 · (보기) ＋, 편집 / (편집) ✓ 저장
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Row(
        children: [
          N2BackButton(
            onTap: () => _isEditMode ? _exitEditMode() : Navigator.maybePop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.routine.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: N2.ink)),
                const SizedBox(height: 1),
                Text('총 $_totalExerciseCount개의 운동',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
              ],
            ),
          ),
          if (_isEditMode)
            TutorialTarget(
              id: 'edit_save',
              child: GestureDetector(
                onTap: _isSaving ? null : _saveChanges,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: N2.box(gradient: N2.orangeGradient, radius: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: N2.ink))
                          : const Icon(Icons.check_rounded, size: 18, color: N2.line),
                      const SizedBox(width: 4),
                      const Text('저장',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            _isSaving
                ? const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: N2.ink)),
                    ),
                  )
                : TutorialTarget(
                    id: 'detail_add',
                    child: N2IconButton(
                      icon: const Icon(Icons.add_rounded, size: 22, color: N2.line),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ExercisePickScreen(
                              alreadyAdded: _currentExerciseIds,
                              onComplete: (exercises) async {
                                await _addExercisesAndSave(exercises);
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
            const SizedBox(width: 8),
            TutorialTarget(
              id: 'detail_edit',
              child: N2IconButton(
                icon: const Icon(Icons.tune_rounded, size: 22, color: N2.line),
                onTap: () => setState(() {
                  _isEditMode = true;
                  _selecting.clear();
                  _rowsSnapshot = List.from(_rows);
                  _tutorial.event('edit_opened');
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNormalMode() {
    if (_rows.isEmpty) {
      return const Center(
        key: ValueKey('empty'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.fitness_center, size: 48, color: N2.inkSub),
            SizedBox(height: 12),
            Text('운동을 추가해보세요', style: TextStyle(color: N2.inkSub, fontSize: 15)),
          ],
        ),
      );
    }

    return ListView.builder(
      key: const ValueKey('normal'),
      // 안드로이드 하단 버튼(내비게이션 바)에 마지막 운동이 가려지지 않게 그 높이만큼 더 띄움
      padding: EdgeInsets.fromLTRB(
          16, 6, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
      itemCount: _rows.length,
      itemBuilder: (_, i) {
        final row = _rows[i];
        final card = _normalCard(row);
        // 따라하기: 첫 운동을 눌러 기록 화면으로
        return i == 0 ? TutorialTarget(id: 'detail_row', child: card) : card;
      },
    );
  }

  Widget _normalCard(_RowItem row) {
    if (row is _SingleItem) {
      return _SingleCard(
        item: row,
        onTap: () => _openLog(row),
      );
    } else {
      final ss = row as _SupersetItem;
      return _SupersetCard(
        item: ss,
        onTap: () => _openLog(ss),
      );
    }
  }

  Widget _buildEditMode() {
    return Column(
      key: const ValueKey('edit'),
      children: [
        _buildBanner(),
        Expanded(
          child: TutorialTarget(
            id: 'edit_list',
            child: ReorderableListView.builder(
              proxyDecorator: reorderProxyDecorator, // 끌 때 카드 뒤 흰 바탕 없애기
              padding: EdgeInsets.fromLTRB(
                  16, 14, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
              buildDefaultDragHandles: false,
              itemCount: _rows.length,
              onReorder: (oldIndex, newIndex) {
                if (newIndex > oldIndex) newIndex--;
                setState(() {
                  final item = _rows.removeAt(oldIndex);
                  _rows.insert(newIndex, item);
                  _selecting.clear();
                });
              },
              itemBuilder: (_, i) {
                final row = _rows[i];
                if (row is _SingleItem) {
                  return Dismissible(
                    key: ValueKey('s_${row.exercise.exerciseId}_$i'),
                    direction: DismissDirection.endToStart,
                    dismissThresholds: const {DismissDirection.endToStart: 0.35},
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: N2.red,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: N2.line),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.delete_outline, color: Colors.white, size: 22),
                          SizedBox(height: 2),
                          Text('삭제', style: TextStyle(color: Colors.white, fontSize: 11)),
                        ],
                      ),
                    ),
                    onDismissed: (_) => _removeRow(i),
                    child: _EditSingleCard(
                      index: i,
                      item: row,
                      isSelected: _selecting.contains(i),
                      onSelect: () => _toggleSelect(i),
                    ),
                  );
                } else {
                  final ss = row as _SupersetItem;
                  return _EditSupersetCard(
                    key: ValueKey('ss_${ss.groupId}_$i'),
                    index: i,
                    item: ss,
                    onBreak: () => _breakSuperset(i),
                  );
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  /// 안내 띠 (고른 운동이 있으면 '슈퍼세트로 묶기')
  Widget _buildBanner() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: EdgeInsets.symmetric(
            horizontal: 12, vertical: _selecting.isEmpty ? 8 : 6),
        decoration: BoxDecoration(
          color: N2.chip,
          borderRadius: BorderRadius.circular(10),
        ),
        child: _selecting.isEmpty
            ? const Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: N2.inkSub),
                  SizedBox(width: 6),
                  // 좁은 폰(320·344)은 안내 하나씩 통째로 다음 줄로 (단어 중간에서 안 끊기게, 2026-12-31)
                  Expanded(
                    child: Wrap(
                      children: [
                        Text('← 스와이프 삭제 · ', style: _editGuideStyle),
                        Text('○ 탭 후 슈퍼세트 묶기 · ', style: _editGuideStyle),
                        Text('≡ 드래그 순서변경', style: _editGuideStyle),
                      ],
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: N2.box(
                        gradient: N2.orangeGradient, radius: 8, shadow: const []),
                    child: Text('${_selecting.length}개 선택',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: N2.ink)),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _selecting.clear()),
                    style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        foregroundColor: N2.inkSub),
                    child: const Text('취소', style: TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 4),
                  TutorialTarget(
                    id: 'edit_superset',
                    child: GestureDetector(
                      onTap: _selecting.length >= 2 ? _applySuperset : null,
                      child: Opacity(
                        opacity: _selecting.length >= 2 ? 1 : 0.5,
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: N2.box(gradient: N2.orangeGradient, radius: 10),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.link_rounded, size: 16, color: N2.line),
                              SizedBox(width: 4),
                              Text('슈퍼세트로 묶기',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: N2.ink)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

abstract class _RowItem {}

class _SingleItem extends _RowItem {
  final RoutineExerciseModel exercise;
  _SingleItem({required this.exercise});
}

class _SupersetItem extends _RowItem {
  final List<RoutineExerciseModel> exercises;
  final int groupId;
  _SupersetItem({required this.exercises, required this.groupId});
}

/// 운동 이름 + 부위 (두 줄)
class _NameBlock extends StatelessWidget {
  final RoutineExerciseModel ex;
  final double size;
  const _NameBlock(this.ex, {this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ex.exerciseName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: N2.ink)),
        const SizedBox(height: 1),
        Text(ex.target,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
      ],
    );
  }
}

/// 슈퍼세트 안 운동 한 줄 (왼쪽 주황 세로선)
class _SupersetLine extends StatelessWidget {
  final RoutineExerciseModel ex;
  const _SupersetLine(this.ex);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 2, 0, 2),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: N2.orange, width: 4)),
      ),
      child: _NameBlock(ex, size: 15),
    );
  }
}

/// 'SS 3개' 주황 꼬리표
class _SsTag extends StatelessWidget {
  final int count;
  const _SsTag(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: N2.box(gradient: N2.orangeGradient, radius: 8, shadow: const []),
      child: Text('SS $count개',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: N2.ink)),
    );
  }
}

// ── 일반 단일 카드: 주황 칸 아이콘 + 이름/부위 + › ──
class _SingleCard extends StatelessWidget {
  final _SingleItem item;
  final VoidCallback onTap;
  const _SingleCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: N2.box(),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: N2.box(gradient: N2.orangeGradient, radius: 12, shadow: const []),
                  child: const Icon(Icons.open_in_full_rounded, size: 20, color: N2.line),
                ),
                const SizedBox(width: 14),
                Expanded(child: _NameBlock(item.exercise)),
                const Icon(Icons.chevron_right_rounded, size: 22, color: N2.line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 슈퍼세트 카드 (보기) ──
class _SupersetCard extends StatelessWidget {
  final _SupersetItem item;
  final VoidCallback onTap;
  const _SupersetCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: N2.box(gradient: const LinearGradient(colors: [_ssBg, _ssBg])),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SsTag(item.exercises.length),
                      for (final ex in item.exercises) ...[
                        const SizedBox(height: 10),
                        _SupersetLine(ex),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 22, color: N2.line),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _ssBg = Color(0xFFFFF8EC);

// ── 편집 단일 카드: ○ 고르기 + 이름 + ≡ 끌기 ──
class _EditSingleCard extends StatelessWidget {
  final int index;
  final _SingleItem item;
  final bool isSelected;
  final VoidCallback onSelect;

  const _EditSingleCard({
    required this.index,
    required this.item,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: N2.box(
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFE9C8), Color(0xFFFAD9A8), Color(0xFFFAD9A8)],
                  stops: [0, 0.55, 1])
              : N2.creamGradient,
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onSelect,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? N2.orange : _ssBg,
                  border: Border.all(color: N2.line),
                ),
                child: isSelected
                    ? const Icon(Icons.check_rounded, size: 18, color: N2.ink)
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: _NameBlock(item.exercise)),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.drag_handle_rounded, size: 22, color: N2.inkSub),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 편집 슈퍼세트 카드: ≡ + SS 꼬리표 + 해제 ──
class _EditSupersetCard extends StatelessWidget {
  final int index;
  final _SupersetItem item;
  final VoidCallback onBreak;

  const _EditSupersetCard({
    super.key,
    required this.index,
    required this.item,
    required this.onBreak,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: N2.box(gradient: const LinearGradient(colors: [_ssBg, _ssBg])),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: Icon(Icons.drag_handle_rounded, size: 20, color: N2.inkSub),
                  ),
                ),
                _SsTag(item.exercises.length),
                const Spacer(),
                GestureDetector(
                  onTap: onBreak,
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: N2.box(radius: 10, shadow: const []),
                    child: const Text('해제',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700, color: N2.ink)),
                  ),
                ),
              ],
            ),
            for (final ex in item.exercises) ...[
              const SizedBox(height: 10),
              _SupersetLine(ex),
            ],
            const SizedBox(height: 10),
            const Text('해제 후 스와이프로 삭제',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFFA89176))),
          ],
        ),
      ),
    );
  }
}

// ───────── 집중모드 부품 ─────────

class _FocusName extends StatelessWidget {
  final RoutineExerciseModel ex;
  const _FocusName(this.ex);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ex.exerciseName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: F.t(17, weight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(ex.target, style: F.t(14, color: F.sub)),
      ],
    );
  }
}

/// 번호 · 이름/부위 · ›
class _FocusExerciseRow extends StatelessWidget {
  final int number;
  final RoutineExerciseModel ex;
  final VoidCallback onTap;
  const _FocusExerciseRow({required this.number, required this.ex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(children: [
          SizedBox(
            width: 40,
            child: Text('$number', style: F.t(17, weight: FontWeight.w600, color: F.sub)),
          ),
          Expanded(child: _FocusName(ex)),
          const Icon(Icons.chevron_right_rounded, size: 24, color: F.faint),
        ]),
      ),
    );
  }
}

/// 슈퍼세트 카드: [≡] 슈퍼세트 N개 · (오른쪽) / 파란 세로선 운동들
class _FocusSupersetCard extends StatelessWidget {
  final _SupersetItem item;
  final Widget? leading;
  final Widget? trailing;
  const _FocusSupersetCard({required this.item, this.leading, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 16),
      decoration: F.cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (leading != null) leading!,
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: F.blueSoft, borderRadius: BorderRadius.circular(8)),
              child: Text('슈퍼세트 ${item.exercises.length}개',
                  style: F.t(14, weight: FontWeight.w700, color: F.blue)),
            ),
            const Spacer(),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 12),
          const Divider(height: 1, color: F.line),
          const SizedBox(height: 12),
          for (final ex in item.exercises)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(16, 4, 0, 4),
              decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: F.blue, width: 3.5))),
              child: _FocusName(ex),
            ),
        ],
      ),
    );
  }
}
