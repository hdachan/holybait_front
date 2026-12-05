import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/quest_remote_ds.dart';

/// 따라하기 튜토리얼 2개 (튜토리얼 퀘스트에 하나씩)
/// - 🅰 루틴 만들기 (퀘스트 create_routine): 루틴 탭에 처음 들어올 때
/// - 🅱 운동 기록하기 (퀘스트 log_workout): 🅰 끝에서 [좋아요], 또는 루틴에 처음 들어갈 때
/// - 화면 전체를 어둡게 하고 눌러야 할 곳만 뚫어서 보여줌. 사용자가 진짜 버튼을 눌러 진행
/// - 자동으로는 그 퀘스트가 아직 진행 중이고 이 기기에서 한 번도 안 보여줬을 때만 1번.
///   다시 보기 = 퀘스트 창의 '따라하기 ▶'
/// - 🅰에서 만든 루틴은 남김 (🅱에서 그 루틴으로 기록 연습). 🅱는 실제로 저장 → 퀘스트 완료
enum TutorialKind { routine, log }

class RoutineTutorial extends ChangeNotifier {
  RoutineTutorial._();
  static final instance = RoutineTutorial._();

  static const _routineSteps = <TutorialStep>[
    TutorialStep(null,
        '여기는 루틴 화면이에요\n\n'
            '루틴 = 자주 하는 운동을 묶어 둔 목록이에요\n'
            '루틴에서 운동을 기록하면 신발코인을 받아요\n\n'
            '같이 하나 만들어 볼까요?',
        // 운동 기록하기를 하려는데 루틴이 하나도 없어서 여기로 온 경우
        textForLog: '운동을 기록하려면 루틴이 필요해요\n\n'
            '루틴이 하나도 없어서\n먼저 하나 만들고 기록해 볼게요',
        gate: 'home_fab'),
    TutorialStep('home_fab', '＋ 버튼을 눌러\n새 루틴을 만들어요', advanceOn: 'form_opened'),
    TutorialStep('form_name', '루틴 이름을 적어 주세요\n(예: 가슴 운동)',
        canNextKey: 'form_name', interactive: true, pad: 0, radius: 12),
    TutorialStep('form_pick', '\'불러오기\'를 눌러\n루틴에 넣을 운동을 골라요', advanceOn: 'pick_opened'),
    TutorialStep('pick_list', '운동을 눌러서 2개 이상 골라요\n(뒤에서 2개를 묶어 볼 거예요)',
        canNextKey: 'pick_list', interactive: true),
    TutorialStep('pick_done', '다 골랐으면\n완료하기를 눌러요', advanceOn: 'pick_closed'),
    TutorialStep('form_save', '저장하기를 누르면\n루틴이 만들어져요', advanceOn: 'routine_created'),
    TutorialStep('home_card', '루틴이 생겼어요!\n눌러서 들어가 봐요', advanceOn: 'detail_opened'),
    TutorialStep('detail_edit', '이 버튼을 누르면\n루틴을 편집할 수 있어요', advanceOn: 'edit_opened'),
    TutorialStep('edit_list',
        '슈퍼세트 = 두 운동을 쉬지 않고 번갈아 하는 것\n\n'
            '운동 왼쪽 ○ 를 눌러 2개를 골라요',
        canNextKey: 'edit_two', interactive: true, autoNextWhenReady: true),
    TutorialStep('edit_superset', '\'슈퍼세트로 묶기\'를 눌러요', advanceOn: 'superset_made'),
    TutorialStep('edit_list',
        '편집에서 할 수 있는 것\n'
            '• 순서: 오른쪽 ≡ 를 꾹 눌러 끌기\n'
            '• 빼기: 운동을 왼쪽으로 밀기\n'
            '• 묶음 풀기: SS 옆 \'해제\'\n'
            '직접 해 봐도 돼요',
        interactive: true),
    TutorialStep('edit_save', '다 했으면\n저장을 눌러요', advanceOn: 'edit_saved'),
    TutorialStep(null, '루틴 만들기 끝!\n\n이어서 이 루틴으로\n운동 기록도 해 볼까요?',
        isFinish: true, finishNext: '좋아요', finishAlt: '나중에'),
  ];

  static const _logSteps = <TutorialStep>[
    // 🅰에서 이어지면 이미 루틴 안이라 이 단계는 건너뜀
    TutorialStep('home_first_card', '루틴을 눌러 들어가요',
        advanceOn: 'detail_opened', skipIfMissing: true),
    TutorialStep('detail_row', '운동을 누르면\n기록하는 화면으로 가요', advanceOn: 'log_opened'),
    TutorialStep('log_set', '한 줄 = 한 세트\n무게(kg)와 횟수를 적어요\n(둘 다 적어야 다음으로 가요)',
        canNextKey: 'log_set', interactive: true),
    TutorialStep('log_drop',
        '드롭세트 = 한 세트가 끝나자마자\n무게를 줄여 바로 이어서 하는 것\n\n'
            '\'드롭세트 추가\'를 눌러 봐요',
        advanceOn: 'dropset_added'),
    TutorialStep('log_drop_row', 'DROP 줄에 줄인 무게와 횟수를 적어요\n⊗ 를 누르면 지워져요',
        canNextKey: 'log_drop_row', interactive: true),
    TutorialStep('log_editor',
        '이제 자유롭게 해 봐요\n'
            '• \'+ 세트 추가\'로 세트 늘리기\n'
            '• 드롭세트 추가, ⊗ 로 지우기\n'
            '• 무게·횟수 고치기\n'
            '다 했으면 [다음]',
        interactive: true, pad: 0),
    TutorialStep('log_save', '다 적었으면 저장하기!\n기록이 남고 신발코인을 받아요',
        advanceOn: 'workout_saved'),
    TutorialStep(null, '운동 기록 끝!\n\n캐릭터 탭 퀘스트 창에서\n보상을 받아 보세요', isFinish: true),
  ];

  TutorialKind? _kind; // null = 진행 안 함
  int _index = 0;
  int? routineId; // 🅰에서 만든 루틴 (카드 가리키기용)
  bool _forLog = false; // 운동 기록하기를 하려다 루틴이 없어서 🅰부터 하는 중
  final _targets = <String, _TargetState>{};

  /// 잠깐 숨기기 (예: 저장 이펙트가 끝날 때까지)
  bool paused = false;

  /// [다음]을 켜도 되는지 (화면이 등록, 예: 운동 2개 골랐는지)
  final conditions = <String, bool Function()>{};

  /// 루틴 탭으로 가 달라는 요청 (퀘스트 창에서 시작할 때 홈 화면이 들음)
  final showRoutineTab = ValueNotifier<int>(0);

  List<TutorialStep> get _steps =>
      _kind == TutorialKind.log ? _logSteps : _routineSteps;
  bool get active => _kind != null;
  TutorialKind? get kind => _kind;
  TutorialStep? get step => _kind == null ? null : _steps[_index];
  int get stepNumber => _index + 1;
  int get stepCount => _steps.length;
  String textOf(TutorialStep s) =>
      _forLog && s.textForLog != null ? s.textForLog! : s.text;

  static String _seenKey(TutorialKind k, String owner) =>
      'tutorial_${k == TutorialKind.log ? 'log' : 'routine'}_seen_$owner';
  static String _questAction(TutorialKind k) =>
      k == TutorialKind.log ? 'log_workout' : 'create_routine';

  /// 자동 시작: 그 튜토리얼 퀘스트가 진행 중이고 이 기기에서 처음일 때만. owner = 유저 uuid
  /// - 루틴 만들기: 홈(루틴 탭) 처음 열 때 / 운동 기록하기: 루틴 상세 처음 열 때
  Future<void> maybeAutoStart(TutorialKind k, String owner) async {
    if (active || owner.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_seenKey(k, owner)) == true) return;
      final quests = await QuestRemoteDataSource().getMyQuests(type: 'tutorial');
      final q = quests.where((q) => q.actionType == _questAction(k));
      if (q.isEmpty || !q.first.isInProgress) return; // 이미 한 사람은 안 보여줌
      await prefs.setBool(_seenKey(k, owner), true);
      if (!active) start(k);
    } catch (_) {
      // 퀘스트를 못 읽으면 이번엔 건너뜀
    }
  }

  /// forLog = 운동 기록하기를 하려는데 루틴이 없어서 루틴 만들기부터 (첫 말풍선 문구만 다름)
  void start(TutorialKind k, {bool forLog = false}) {
    _forLog = forLog;
    if (k == TutorialKind.routine) routineId = null;
    _kind = k;
    _index = 0;
    paused = false;
    showRoutineTab.value++; // 홈은 루틴 탭으로
    notifyListeners();
  }

  /// 화면 코드에서 알려 줌. 지금 단계가 그 일을 기다리고 있으면 다음으로
  void event(String name, {int? id}) {
    final s = step;
    if (s == null) return;
    if (name == 'routine_created') routineId = id;
    if (name == 'detail_opened' && _kind == TutorialKind.routine && id != routineId) return;
    if (s.advanceOn != name) return;
    if (name == 'workout_saved') {
      // 저장 이펙트가 끝난 뒤에 '끝' 말풍선 (어두운 화면이 이펙트를 가리지 않게)
      paused = true;
      notifyListeners();
      Future.delayed(const Duration(milliseconds: 1800), () {
        paused = false;
        next();
      });
      return;
    }
    next();
  }

  void next() {
    if (_kind == null) return;
    if (_index + 1 >= _steps.length) return;
    _index++;
    notifyListeners();
  }

  void _jumpTo(int i) {
    _index = i;
    notifyListeners();
  }

  /// 끝내기 / 그만하기 (만든 루틴·기록은 그대로 둠)
  void finish() {
    if (_kind == null) return;
    _kind = null;
    _index = 0;
    paused = false;
    notifyListeners();
  }

  /// 로그아웃 등
  void cancel() {
    finish();
    routineId = null;
  }

  /// 루틴을 만든 뒤로는 이 단계보다 앞으로 돌아가지 않음
  int get _minRecoverIndex {
    if (_kind == TutorialKind.routine && routineId != null) {
      return _routineSteps.indexWhere((s) => s.target == 'home_card');
    }
    return 0;
  }

  bool _ready(TutorialStep s) {
    final key = s.canNextKey;
    if (key == null) return true;
    final c = conditions[key] ?? _targets[key]?.widget.canNext;
    return c?.call() ?? false;
  }

  void _register(String id, _TargetState s) => _targets[id] = s;
  void _unregister(String id, _TargetState s) {
    if (_targets[id] == s) _targets.remove(id);
  }

  _TargetState? _visible(String? id) {
    if (id == null) return null;
    final t = _targets[id];
    if (t == null || !t.mounted) return null;
    if (!t.tickerOn) return null; // 안 보이는 탭
    final route = t.route;
    if (route != null && !route.isCurrent) return null; // 위에 다른 화면·팝업
    final box = t.context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return t;
  }
}

class TutorialStep {
  const TutorialStep(
    this.target,
    this.text, {
    this.advanceOn,
    this.canNextKey,
    this.interactive = false,
    this.gate,
    this.isFinish = false,
    this.finishNext = '확인',
    this.finishAlt,
    this.skipIfMissing = false,
    this.autoNextWhenReady = false,
    this.pad = 4,
    this.radius = 14,
    this.textForLog,
  });

  /// 루틴 없이 운동 기록하기를 눌러 루틴 만들기부터 할 때 쓰는 문구
  final String? textForLog;

  /// 가리킬 곳 (null = 가운데 말풍선만)
  final String? target;
  final String text;

  /// 이 일이 일어나면 다음 단계 (null이면 말풍선의 [다음] 버튼)
  final String? advanceOn;

  /// [다음] 버튼을 켜도 되는지 물어볼 조건 (conditions 또는 TutorialTarget.canNext)
  final String? canNextKey;

  /// [다음] 단계에서 뚫린 곳을 만질 수 있는지 (advanceOn 단계는 항상 만질 수 있음)
  final bool interactive;

  /// 가운데 말풍선 단계: 이 대상이 보일 때만 띄움 (다른 화면·팝업 위에 뜨지 않게)
  final String? gate;

  /// 마지막 말풍선: finishNext = 오른쪽 버튼, finishAlt = 왼쪽 버튼 (루틴 만들기 끝의 [나중에])
  final bool isFinish;
  final String finishNext;
  final String? finishAlt;

  /// 대상이 없으면 건너뜀
  final bool skipIfMissing;

  /// 조건이 채워지면 [다음] 없이 바로 넘어감
  final bool autoNextWhenReady;

  /// 뚫린 곳 여백·모서리 (이름 칸은 칸 테두리와 딱 맞춰 선이 두 줄로 안 보이게)
  final double pad;
  final double radius;
}

/// 튜토리얼이 가리킬 위젯을 감싸기
class TutorialTarget extends StatefulWidget {
  const TutorialTarget({super.key, required this.id, required this.child, this.canNext});

  final String id;
  final Widget child;

  /// [다음] 버튼을 켜도 되는지 (예: 이름을 적었는지)
  final bool Function()? canNext;

  @override
  State<TutorialTarget> createState() => _TargetState();
}

class _TargetState extends State<TutorialTarget> {
  // build 때 받아 둠 (값이 바뀌면 Flutter가 다시 build 해 줌)
  bool tickerOn = true;
  ModalRoute<dynamic>? route;

  @override
  void initState() {
    super.initState();
    RoutineTutorial.instance._register(widget.id, this);
  }

  @override
  void didUpdateWidget(TutorialTarget old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      RoutineTutorial.instance._unregister(old.id, this);
      RoutineTutorial.instance._register(widget.id, this);
    }
  }

  @override
  void dispose() {
    RoutineTutorial.instance._unregister(widget.id, this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    tickerOn = TickerMode.of(context);
    route = ModalRoute.of(context);
    return widget.child;
  }
}

/// 앱 맨 위 층 (MaterialApp.builder 에서 감쌈)
class TutorialLayer extends StatefulWidget {
  const TutorialLayer({super.key, required this.child});

  final Widget child;

  @override
  State<TutorialLayer> createState() => _TutorialLayerState();
}

class _TutorialLayerState extends State<TutorialLayer> with SingleTickerProviderStateMixin {
  final _t = RoutineTutorial.instance;
  final _layerKey = GlobalKey();
  late final Ticker _ticker;
  Rect? _hole;
  bool _show = false;
  bool _canNext = false;
  bool _canPrev = false;
  Duration _missingSince = Duration.zero;
  Duration _now = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _t.addListener(_onChange);
  }

  void _onChange() {
    if (_t.active && !_ticker.isActive) _ticker.start();
    if (!_t.active && _ticker.isActive) {
      _ticker.stop();
      _hole = null;
      _show = false;
    }
    _missingSince = _now;
    setState(() {});
  }

  // 매 프레임 가리킬 곳의 위치를 다시 잼 (화면 전환·키보드·스크롤 따라감)
  void _tick(Duration now) {
    _now = now;
    final s = _t.step;
    if (s == null) return;
    if (_t.paused) {
      _missingSince = now;
      if (_show) setState(() => _show = false);
      return;
    }
    Rect? hole;
    var show = false;
    if (s.isFinish) {
      show = true;
    } else if (s.target == null) {
      show = s.gate == null || _t._visible(s.gate) != null;
    } else {
      final target = _t._visible(s.target);
      if (target != null) {
        hole = _rectOf(target, s);
        show = hole != null;
        _missingSince = now;
      } else if (now - _missingSince > const Duration(milliseconds: 500)) {
        _missingSince = now;
        if (s.skipIfMissing) {
          _t.next();
        } else {
          _recover();
        }
        return;
      }
    }
    final canNext = _t._ready(s);
    if (canNext && s.autoNextWhenReady) {
      _t.next();
      return;
    }
    final canPrev = !s.isFinish && _prevIndex() != null;
    if (hole != _hole || show != _show || canNext != _canNext || canPrev != _canPrev) {
      setState(() {
        _hole = hole;
        _show = show;
        _canNext = canNext;
        _canPrev = canPrev;
      });
    }
  }

  // [이전]으로 갈 단계: 바로 앞 단계가 지금 화면에 보일 때만 (안 보이는 화면으로는 못 돌아감)
  int? _prevIndex() {
    final j = _t._index - 1;
    if (j < _t._minRecoverIndex || j < 0) return null;
    final p = _t._steps[j];
    if (p.isFinish || p.autoNextWhenReady || p.skipIfMissing) return null;
    final ok = p.target == null
        ? (p.gate == null || _t._visible(p.gate) != null)
        : _t._visible(p.target) != null;
    return ok ? j : null;
  }

  // 뒤로가기 등으로 가리킬 곳이 사라지면, 지금 보이는 앞 단계로 돌아감
  void _recover() {
    final steps = _t._steps;
    for (var j = _t._index - 1; j >= _t._minRecoverIndex; j--) {
      final st = steps[j];
      if (st.target != null && !st.skipIfMissing && _t._visible(st.target) != null) {
        _t._jumpTo(j);
        return;
      }
    }
  }

  Rect? _rectOf(_TargetState t, TutorialStep s) {
    final box = t.context.findRenderObject() as RenderBox;
    final layer = _layerKey.currentContext?.findRenderObject() as RenderBox?;
    if (layer == null) return null;
    final topLeft = layer.globalToLocal(box.localToGlobal(Offset.zero));
    return (topLeft & box.size).inflate(s.pad);
  }

  @override
  void dispose() {
    _t.removeListener(_onChange);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _t.step;
    return Stack(
      key: _layerKey,
      children: [
        widget.child,
        if (s != null && _show)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) => _overlay(context, Size(c.maxWidth, c.maxHeight), s),
            ),
          ),
      ],
    );
  }

  Widget _overlay(BuildContext context, Size size, TutorialStep s) {
    final hole = s.target == null ? null : _hole;
    final holeTouch = hole != null && (s.advanceOn != null || s.interactive);
    final mq = MediaQuery.of(context);
    final safeTop = mq.padding.top + 8;
    // 키보드 또는 안드로이드 하단 바(내비게이션 바) 중 큰 쪽 위까지만 말풍선을 둠
    final bottomInset = mq.viewInsets.bottom > mq.viewPadding.bottom
        ? mq.viewInsets.bottom
        : mq.viewPadding.bottom;
    final bottomLimit = size.height - bottomInset - 8;

    // 뚫린 곳 밖은 터치를 막음 (뚫린 곳은 아래 진짜 버튼으로 통과)
    Widget block(Rect r) => Positioned.fromRect(
          rect: r,
          child: const AbsorbPointer(child: SizedBox.expand()),
        );
    final blockers = <Widget>[];
    if (hole == null || !holeTouch) {
      blockers.add(Positioned.fill(
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {})));
    } else {
      final h = Rect.fromLTRB(
        hole.left.clamp(0.0, size.width),
        hole.top.clamp(0.0, size.height),
        hole.right.clamp(0.0, size.width),
        hole.bottom.clamp(0.0, size.height),
      );
      blockers.addAll([
        block(Rect.fromLTRB(0, 0, size.width, h.top)),
        block(Rect.fromLTRB(0, h.bottom, size.width, size.height)),
        block(Rect.fromLTRB(0, h.top, h.left, h.bottom)),
        block(Rect.fromLTRB(h.right, h.top, size.width, h.bottom)),
      ]);
    }

    // 말풍선 자리: 뚫린 곳 아래 → 위 → (둘 다 좁으면) 화면 아래쪽에 겹쳐서
    final bubbleW = (size.width - 32).clamp(0.0, 320.0);
    final text = _t.textOf(s);
    final lines = '\n'.allMatches(text).length + 1;
    final bubbleH = lines * 21.0 + 80; // 대략의 높이
    double? top, bottom;
    if (hole != null) {
      if (bottomLimit - hole.bottom >= bubbleH + 12) {
        top = hole.bottom + 12;
      } else if (hole.top - safeTop >= bubbleH + 12) {
        bottom = size.height - hole.top + 12;
      } else {
        bottom = size.height - bottomLimit + 16;
      }
    }
    final left = ((hole?.center.dx ?? size.width / 2) - bubbleW / 2)
        .clamp(16.0, (size.width - bubbleW - 16).clamp(16.0, double.infinity));

    final isRoutineEnd = s.isFinish && _t.kind == TutorialKind.routine;
    final bubble = _Bubble(
      text: text,
      progress: '${_t.stepNumber} / ${_t.stepCount}',
      // [다음]: 일이 일어나야 넘어가는 단계에는 없음
      nextLabel: s.isFinish
          ? s.finishNext
          : (s.advanceOn == null && !s.autoNextWhenReady ? '다음' : null),
      nextEnabled: s.isFinish || _canNext,
      onNext: () {
        if (isRoutineEnd) {
          _t.start(TutorialKind.log); // 이어서 운동 기록하기
        } else if (s.isFinish) {
          _t.finish();
        } else {
          FocusManager.instance.primaryFocus?.unfocus();
          _t.next();
        }
      },
      altLabel: s.finishAlt,
      onAlt: _t.finish,
      onPrev: _canPrev
          ? () {
              final j = _prevIndex();
              if (j != null) _t._jumpTo(j);
            }
          : null,
      onStop: s.isFinish ? null : _t.finish,
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          IgnorePointer(
            child: CustomPaint(size: size, painter: _DimPainter(hole, s.radius)),
          ),
          ...blockers,
          if (hole == null)
            Center(child: SizedBox(width: bubbleW, child: bubble))
          else
            Positioned(
              left: left,
              top: top,
              bottom: bottom,
              width: bubbleW,
              child: bubble,
            ),
        ],
      ),
    );
  }
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.radius);
  final Rect? hole;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()..color = Colors.black.withOpacity(0.72);
    final h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, dimPaint);
      return;
    }
    final rr = RRect.fromRectAndRadius(h, Radius.circular(radius));
    // 바깥 사각형 + 안쪽 둥근 사각형을 한 그림에 넣고 evenOdd → 겹친 안쪽은 안 칠해짐 (구멍)
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rr);
    canvas.drawPath(dim, dimPaint);
    // 흰 테두리 + 바깥 은은한 빛 → 어두운 화면에서도 어디인지 잘 보이게
    canvas.drawRRect(
      rr.inflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withOpacity(0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole || old.radius != radius;
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.progress,
    required this.nextLabel,
    required this.nextEnabled,
    required this.onNext,
    required this.altLabel,
    required this.onAlt,
    required this.onPrev,
    required this.onStop,
  });

  final String text;
  final String progress;
  final String? nextLabel;
  final bool nextEnabled;
  final VoidCallback onNext;
  final String? altLabel;
  final VoidCallback onAlt;
  final VoidCallback? onPrev;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1225),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF4A259).withOpacity(0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 위: 진행 단계 + 그만하기 (다음 버튼과 멀리 떨어뜨려 잘못 누르지 않게)
          Row(
            children: [
              Text(progress, style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 11)),
              const Spacer(),
              if (onStop != null)
                GestureDetector(
                  onTap: onStop,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 4, 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('그만하기',
                          style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11)),
                      const SizedBox(width: 2),
                      Icon(Icons.close, size: 14, color: Colors.white.withOpacity(0.45)),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45)),
          const SizedBox(height: 4),
          Row(
            children: [
              if (onPrev != null)
                TextButton(
                  onPressed: onPrev,
                  style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 8)),
                  child: Text('‹ 이전',
                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13)),
                ),
              const Spacer(),
              if (altLabel != null)
                TextButton(
                  onPressed: onAlt,
                  child: Text(altLabel!,
                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13)),
                ),
              if (nextLabel != null)
                TextButton(
                  onPressed: nextEnabled ? onNext : null,
                  child: Text(nextLabel!,
                      style: TextStyle(
                          color: nextEnabled
                              ? const Color(0xFFF4A259)
                              : Colors.white.withOpacity(0.25),
                          fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
