import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/quest_remote_ds.dart';
import '../../main.dart' show scaffoldMessengerKey;
import '../auth/provider/auth_provider.dart';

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
    TutorialStep('form_pick', '\'운동 추가하기\'를 눌러\n루틴에 넣을 운동을 골라요', advanceOn: 'pick_opened'),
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

class _TutorialLayerState extends State<TutorialLayer> with TickerProviderStateMixin {
  final _t = RoutineTutorial.instance;
  final _layerKey = GlobalKey();
  late final Ticker _ticker;
  // 강조 칸 고리·꼬리 움직임 (1.4초 반복)
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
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
    if (_t.active && !_pulse.isAnimating) _pulse.repeat();
    if (!_t.active) _pulse.stop();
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

  // 건너뛰기: 끝내고 다시 보는 곳 안내
  void _skip() {
    _t.finish();
    scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('따라하기는 캐릭터 탭 퀘스트 창에서 다시 볼 수 있어요'),
        duration: Duration(seconds: 3),
      ));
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
    _pulse.dispose();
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
    final bubbleW = (size.width - 36).clamp(0.0, 340.0);
    final text = _t.textOf(s);
    final (title, body) = _splitText(text);
    int lineCount(String? t) => t == null ? 0 : '\n'.allMatches(t).length + 1;
    // 대략의 높이: 위 줄 + 제목 + 설명 + 버튼
    final bubbleH = 150.0 + lineCount(title) * 27 + lineCount(body) * 22;
    double? top, bottom;
    bool? arrowUp; // 꼬리: true = 말풍선이 아래(꼬리는 위를 가리킴)
    if (hole != null) {
      if (bottomLimit - hole.bottom >= bubbleH + 16) {
        top = hole.bottom + 16;
        arrowUp = true;
      } else if (hole.top - safeTop >= bubbleH + 16) {
        bottom = size.height - hole.top + 16;
        arrowUp = false;
      } else {
        bottom = size.height - bottomLimit + 16;
      }
    }
    final arrowX = (hole?.center.dx ?? 0).clamp(40.0, size.width - 40);
    final left = ((hole?.center.dx ?? size.width / 2) - bubbleW / 2)
        .clamp(16.0, (size.width - bubbleW - 16).clamp(16.0, double.infinity));

    final isRoutineEnd = s.isFinish && _t.kind == TutorialKind.routine;
    final bubble = _Bubble(
      name: _t.kind == TutorialKind.log ? '운동 기록하기' : '루틴 만들기',
      text: text,
      n: _t.stepNumber,
      total: _t.stepCount,
      isFinish: s.isFinish,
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
      // 게스트는 퀘스트 창을 못 열어서 다시 볼 방법이 없음 → 건너뛰기 없음
      onStop: (s.isFinish || context.read<AuthProvider>().isGuest) ? null : _skip,
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) =>
                  CustomPaint(size: size, painter: _DimPainter(hole, s.radius, _pulse.value)),
            ),
          ),
          ...blockers,
          if (hole != null && arrowUp != null)
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) {
                // 1.4초에 한 번 5px 위로 (시안 tt-point)
                final ph = _pulse.value;
                final bob = -5 * (ph < .5 ? ph * 2 : 2 - ph * 2);
                return Positioned(
                  left: arrowX - 12,
                  top: (arrowUp! ? hole.bottom + 3 : hole.top - 17) + bob,
                  width: 24,
                  height: 14,
                  child: IgnorePointer(child: CustomPaint(painter: _ArrowPainter(arrowUp))),
                );
              },
            ),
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

// ── 모양 (시안 holyhabit_tutorial.zip, 2026-12-30) ──────────────
const _ttLine = Color(0xFF5A3A20);
const _ttInk = Color(0xFF2B1A10);
const _ttSub = Color(0xFF5A3A20);
const _ttMuted = Color(0xFF7A5A3A);
const _ttPaper = Color(0xFFFFFBF3);
const _ttAccent = Color(0xFFC77A1E);
const _ttOrange = Color(0xFFF3AC51);
const _ttDim = Color(0x9E2B1A10); // rgba(43,26,16,.62)

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.radius, this.pulse);
  final Rect? hole;
  final double radius;
  final double pulse; // 0~1, 1.4초마다 한 번

  @override
  void paint(Canvas canvas, Size size) {
    final dimPaint = Paint()..color = _ttDim;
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
    // 주황 고리가 바깥으로 퍼지며 사라짐 (0 → 8px, 진하게 → 투명)
    final p = pulse < .5 ? pulse * 2 : 2 - pulse * 2;
    if (p > 0) {
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(rr.inflate(8 * p))
        ..addRRect(rr);
      canvas.drawPath(ring, Paint()..color = _ttOrange.withOpacity(.8 * (1 - p)));
    }
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _ttOrange,
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) =>
      old.hole != hole || old.radius != radius || old.pulse != pulse;
}

/// 말풍선 꼬리 (크림 삼각형 + 갈색 선)
class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.up);
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = up
        ? (Path()
          ..moveTo(0, h)
          ..lineTo(w / 2, 0)
          ..lineTo(w, h))
        : (Path()
          ..moveTo(0, 0)
          ..lineTo(w / 2, h)
          ..lineTo(w, 0));
    canvas.drawPath(path, Paint()..color = _ttPaper);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = _ttLine);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.up != up;
}

/// "제목\n\n설명" → 제목·설명 (빈 줄이 없으면 전부 제목)
(String, String?) _splitText(String text) {
  final i = text.indexOf('\n\n');
  if (i < 0) return (text, null);
  return (text.substring(0, i), text.substring(i + 2));
}

Widget _ttBar(int n, int total) => Row(children: [
      for (var k = 0; k < total; k++) ...[
        if (k > 0) const SizedBox(width: 3),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: k < n ? _ttOrange : const Color(0xFFE3D3B8),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    ]);

Widget _ttButton(String label, VoidCallback? onTap, {double height = 50, double size = 16}) => Opacity(
      opacity: onTap == null ? .45 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF8C27C), _ttOrange],
              stops: [0, .5],
            ),
            border: Border.all(color: _ttLine),
            boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
          ),
          child: Text(label, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: _ttInk)),
        ),
      ),
    );

Widget _ttGhost(String label, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _ttMuted)),
      ),
    );

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.name,
    required this.text,
    required this.n,
    required this.total,
    required this.isFinish,
    required this.nextLabel,
    required this.nextEnabled,
    required this.onNext,
    required this.altLabel,
    required this.onAlt,
    required this.onPrev,
    required this.onStop,
  });

  final String name;
  final String text;
  final int n;
  final int total;
  final bool isFinish;
  final String? nextLabel;
  final bool nextEnabled;
  final VoidCallback onNext;
  final String? altLabel;
  final VoidCallback onAlt;
  final VoidCallback? onPrev;
  final VoidCallback? onStop;

  static const _shadow = [
    BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 4)),
    BoxShadow(color: Color(0x4D2B1A10), offset: Offset(0, 18), blurRadius: 40),
  ];

  @override
  Widget build(BuildContext context) {
    final (title, body) = _splitText(text);
    return TweenAnimationBuilder<double>(
      key: ValueKey('$name$n'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: const Cubic(.2, .8, .3, 1),
      builder: (_, t, c) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: Transform.scale(scale: .96 + .04 * t, child: c),
        ),
      ),
      child: isFinish ? _final(title, body) : _card(title, body),
    );
  }

  Widget _card(String title, String? body) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: _ttPaper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _ttLine),
        boxShadow: _shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$name · $n / $total',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _ttAccent)),
                const SizedBox(height: 4),
                _ttBar(n, total),
              ]),
            ),
            if (onStop != null) ...[
              const SizedBox(width: 10),
              GestureDetector(
                onTap: onStop,
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFEADBC4), borderRadius: BorderRadius.circular(10)),
                  child: const Text('건너뛰기',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _ttMuted)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.4, height: 1.4, color: _ttInk)),
          if (body != null) ...[
            const SizedBox(height: 10),
            Text(body,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.55, color: _ttSub)),
          ],
          const SizedBox(height: 10),
          if (nextLabel == null)
            Row(children: [
              const Text('👆 ', style: TextStyle(fontSize: 13)),
              const Expanded(
                child: Text('강조된 곳을 눌러보세요',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ttAccent)),
              ),
              if (onPrev != null) _ttGhost('‹ 이전', onPrev!),
            ])
          else
            Row(children: [
              if (onPrev != null) _ttGhost('‹ 이전', onPrev!),
              Expanded(child: _ttButton('$nextLabel ›', nextEnabled ? onNext : null)),
            ]),
        ],
      ),
    );
  }

  Widget _final(String title, String? body) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: _ttPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _ttLine),
        boxShadow: _shadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE3EFCF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF5F8A30)),
              ),
              child: Text('✓ $name 완료',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF5F8A30))),
            ),
          ),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.4, height: 1.4, color: _ttInk)),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.55, color: _ttSub)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _ttBar(n, total)),
            const SizedBox(width: 10),
            Text('$n / $total',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _ttMuted)),
          ]),
          const SizedBox(height: 16),
          _ttButton(nextLabel ?? '좋아요', onNext, height: 54, size: 17),
          if (altLabel != null) ...[
            const SizedBox(height: 6),
            _ttGhost(altLabel!, onAlt),
          ],
        ],
      ),
    );
  }
}
