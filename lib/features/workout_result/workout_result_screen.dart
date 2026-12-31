import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/n2.dart';
import '../../core/widgets/press_bounce.dart';
import '../../data/models/workout_history_model.dart';
import '../../data/repositories/routine_repository.dart';
import '../routine/screens/workout_history_detail_screen.dart';
import 'streak_provider.dart';
import '../../core/widgets/max_width.dart';

const _streakSubStyle =
    TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF6B3F12));

/// 운동 결과 (2026-12-07 시안 N2 home_result): 홈 왼쪽 위 🔥를 누르면 열림
/// - 통계: 연속 운동, 달력, 기간별(일·주) 부위별 종목 수 + 한 운동
/// - 리포트: 월별 운동 횟수, 요일별, 부위, 운동한 시간대
/// - 날짜는 자정 기준. 총 운동 시간·평균 시간은 DB에 시작·끝 시각이 없어서 뺌 (사용자 결정)
/// - 데이터는 GET /workouts/days 로 달 단위로 받아서 앱이 묶음
class WorkoutResultScreen extends StatefulWidget {
  const WorkoutResultScreen({super.key});

  @override
  State<WorkoutResultScreen> createState() => _WorkoutResultScreenState();
}

/// 부위 (서버 ExerciseService.TARGETS 와 같은 순서)
const _targets = ['하체', '가슴', '등', '어깨', '팔'];
const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _month(DateTime d) => DateTime(d.year, d.month);
bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// DateTime.weekday: 월1~일7 → 0=일 ~ 6=토
int _wd(DateTime d) => d.weekday % 7;

class _WorkoutResultScreenState extends State<WorkoutResultScreen> {
  final _repository = RoutineRepository();

  /// 달(1일) → 그 달 운동 기록. 받은 달만 들어 있음
  final Map<DateTime, List<WorkoutDayEntry>> _byMonth = {};
  final Set<DateTime> _loading = {};
  bool _failed = false;

  int _tab = 0; // 0 통계 / 1 리포트
  late DateTime _today;
  late DateTime _calMonth;
  late DateTime _reportMonth;
  bool _weekMode = true;
  late DateTime _selDay;
  late DateTime _weekStart; // 일요일

  @override
  void initState() {
    super.initState();
    _today = _day(DateTime.now());
    _calMonth = _month(_today);
    _reportMonth = _month(_today);
    _selDay = _today;
    _weekStart = _today.subtract(Duration(days: _wd(_today)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StreakProvider>().load();
    });
    _ensureMonths();
  }

  // ── 데이터 ──

  /// 지금 화면에 필요한 달을 받아 둠
  void _ensureMonths() {
    final need = <DateTime>{
      _calMonth,
      _month(_selDay),
      _month(_weekStart),
      _month(_weekStart.add(const Duration(days: 6))),
      _reportMonth,
      DateTime(_reportMonth.year, _reportMonth.month - 1),
    };
    for (final m in need) {
      if (m.isAfter(_month(_today))) continue;
      if (_byMonth.containsKey(m) || _loading.contains(m)) continue;
      _load(m);
    }
  }

  Future<void> _load(DateTime month) async {
    _loading.add(month);
    try {
      final last = DateTime(month.year, month.month + 1, 0);
      final list = await _repository.getWorkoutDays(month, last);
      _byMonth[month] = list;
    } catch (_) {
      _failed = true;
    } finally {
      _loading.remove(month);
      if (mounted) setState(() {});
    }
  }

  bool _ready(Iterable<DateTime> months) => months
      .where((m) => !m.isAfter(_month(_today)))
      .every(_byMonth.containsKey);

  /// from ~ to (둘 다 포함) 기록
  List<WorkoutDayEntry> _entries(DateTime from, DateTime to) {
    final out = <WorkoutDayEntry>[];
    for (var m = _month(from); !m.isAfter(_month(to)); m = DateTime(m.year, m.month + 1)) {
      for (final e in _byMonth[m] ?? const <WorkoutDayEntry>[]) {
        if (!e.date.isBefore(from) && !e.date.isAfter(to)) out.add(e);
      }
    }
    return out;
  }

  Set<DateTime> _workedDays(DateTime month) =>
      (_byMonth[month] ?? const <WorkoutDayEntry>[]).map((e) => _day(e.date)).toSet();

  // ── 화면 ──

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: const [
                  N2BackButton(),
                  SizedBox(width: 12),
                  Text('운동 결과',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: N2.ink)),
                ],
              ),
            ),
            _tabs(),
            if (_failed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: GestureDetector(
                  onTap: () => setState(() {
                    _failed = false;
                    _ensureMonths();
                  }),
                  child: const Text('기록을 불러오지 못했어요. 눌러서 다시 시도',
                      style: TextStyle(fontSize: 12, color: N2.red)),
                ),
              ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 24 + MediaQuery.of(context).viewPadding.bottom),
                children: _tab == 0 ? _statsChildren() : _reportChildren(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget tab(String label, int i) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = i),
          child: SizedBox(
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                        color: on ? N2.ink : const Color(0xFFA08A6E))),
                if (on)
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: -1,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3AC51),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: N2.line),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE6D6BE), width: 2)),
      ),
      child: Row(children: [tab('통계', 0), tab('리포트', 1)]),
    );
  }

  // ════════════ 통계 ════════════

  List<Widget> _statsChildren() {
    final summary = context.watch<StreakProvider>().summary;
    return [
      _streakCard(summary),
      const SizedBox(height: 14),
      _calendar(),
      const SizedBox(height: 18),
      Row(
        children: [
          const Text('기간별 기록',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
          const Spacer(),
          _dayWeekToggle(),
        ],
      ),
      const SizedBox(height: 14),
      ..._periodChildren(),
    ];
  }

  Widget _streakCard(WorkoutSummaryModel? s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: N2.box(
        gradient: N2.orangeGradient,
        radius: 20,
        shadow: const [
          BoxShadow(color: Color(0x295A3A20), offset: Offset(0, 3), blurRadius: 8),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: N2.creamGradient,
              border: Border.fromBorderSide(BorderSide(color: N2.line)),
            ),
            child: N2.svg(N2.flameSvg, 42),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('연속으로 운동한 날',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B3F12))),
                _bigNumber('${s?.streakDays ?? 0}', '일'),
                if ((s?.bestStreakDays ?? 0) > 0)
                  // 좁은 폰(320)은 뒷말을 통째로 다음 줄로 (단어 중간에서 안 끊기게, 2026-12-31)
                  Wrap(children: [
                    Text('최고 기록 ${s!.bestStreakDays}일 · ', style: _streakSubStyle),
                    const Text('이틀 연속 쉬면 끊겨요', style: _streakSubStyle),
                  ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendar() {
    final worked = _workedDays(_calMonth);
    final first = _calMonth;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final lead = _wd(first);
    final canNext = _calMonth.isBefore(_month(_today));

    final cells = <Widget>[
      for (var i = 0; i < 7; i++)
        Center(
          child: Text(_weekdays[i],
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: i == 0 ? N2.red : N2.inkSub)),
        ),
      for (var i = 0; i < lead; i++) const SizedBox(),
      for (var d = 1; d <= daysInMonth; d++)
        _calendarDay(DateTime(first.year, first.month, d), worked),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: N2.box(radius: 18),
      child: Column(
        children: [
          _navRow(
            label: '${first.year}년 ${first.month}월',
            onPrev: () => _moveCal(-1),
            onNext: canNext ? () => _moveCal(1) : null,
            framed: false,
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            childAspectRatio: 1.15,
            children: cells,
          ),
          if (!_ready([_calMonth]))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: N2.ink)),
            ),
        ],
      ),
    );
  }

  Widget _calendarDay(DateTime d, Set<DateTime> worked) {
    final isToday = _sameDay(d, _today);
    final did = worked.contains(d);
    final future = d.isAfter(_today);

    final BoxDecoration? deco = isToday
        ? N2.box(gradient: N2.darkGradient, radius: 12, shadow: const [])
        : did
            ? N2.box(gradient: N2.orangeGradient, radius: 12, shadow: const [])
            : null;
    final color = isToday
        ? N2.cream
        : did
            ? N2.ink
            : future
                ? const Color(0xFFC9B697)
                : N2.inkSub;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 날짜를 누르면 아래 기간별 기록을 그날로
      onTap: future
          ? null
          : () => setState(() {
                _weekMode = false;
                _selDay = d;
                _ensureMonths();
              }),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: deco,
              child: Text('${d.day}',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          (did || isToday) ? FontWeight.w700 : FontWeight.w500,
                      color: color)),
            ),
            if (did)
              Positioned(
                right: -5,
                top: -7,
                child: N2.svg(N2.flameSvg, 16),
              ),
          ],
        ),
      ),
    );
  }

  void _moveCal(int delta) {
    setState(() {
      _calMonth = DateTime(_calMonth.year, _calMonth.month + delta);
      _ensureMonths();
    });
  }

  Widget _dayWeekToggle() {
    Widget btn(String label, bool week) {
      final on = _weekMode == week;
      return GestureDetector(
        onTap: () => setState(() {
          _weekMode = week;
          _ensureMonths();
        }),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: on
              ? N2.box(gradient: N2.orangeGradient, radius: 9, shadow: const [])
              : null,
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: on ? N2.ink : N2.inkSub)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: N2.chip,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: N2.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [btn('일', false), const SizedBox(width: 2), btn('주', true)],
      ),
    );
  }

  List<Widget> _periodChildren() {
    final DateTime from;
    final DateTime to;
    final String label;
    final bool canNext;
    if (_weekMode) {
      from = _weekStart;
      to = _weekStart.add(const Duration(days: 6));
      label = '${from.month}.${from.day} (일) – ${to.month}.${to.day} (토)';
      canNext = to.isBefore(_today);
    } else {
      from = _selDay;
      to = _selDay;
      label = '${from.month}월 ${from.day}일 (${_weekdays[_wd(from)]})'
          '${_sameDay(from, _today) ? ' · 오늘' : ''}';
      canNext = from.isBefore(_today);
    }

    final entries = _entries(from, to);
    final ready = _ready({_month(from), _month(to)});

    // 부위별 종목 수 (같은 운동은 기간 안에서 1번만)
    final exByTarget = <String, Set<int>>{for (final t in _targets) t: {}};
    for (final e in entries) {
      exByTarget.putIfAbsent(e.target, () => {}).add(e.exerciseId);
    }
    final totalExercises = entries.map((e) => e.exerciseId).toSet().length;

    // 날짜별 묶음 (최근 날짜 먼저)
    final byDate = <DateTime, List<WorkoutDayEntry>>{};
    for (final e in entries) {
      byDate.putIfAbsent(_day(e.date), () => []).add(e);
    }
    final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));

    return [
      _navRow(
        label: label,
        onPrev: () => _movePeriod(-1),
        onNext: canNext ? () => _movePeriod(1) : null,
      ),
      const SizedBox(height: 16),
      _sectionTitle('부위별', '총 $totalExercises종목'),
      const SizedBox(height: 10),
      _targetBars(exByTarget.map((k, v) => MapEntry(k, v.length))),
      const SizedBox(height: 16),
      _sectionTitle('한 운동', _weekMode && dates.isNotEmpty ? '${dates.length}일' : null),
      const SizedBox(height: 10),
      if (!ready)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(color: N2.ink),
          ),
        )
      else if (dates.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 22),
          alignment: Alignment.center,
          decoration: N2.box(radius: 16, shadow: const []),
          child: Text(_weekMode ? '이 주에는 운동한 기록이 없어요' : '이 날에는 운동한 기록이 없어요',
              style: const TextStyle(fontSize: 13, color: N2.inkSub)),
        )
      else
        for (final d in dates) _DayCard(date: d, today: _today, entries: byDate[d]!),
    ];
  }

  void _movePeriod(int delta) {
    setState(() {
      if (_weekMode) {
        _weekStart = _weekStart.add(Duration(days: 7 * delta));
      } else {
        _selDay = _selDay.add(Duration(days: delta));
      }
      _ensureMonths();
    });
  }

  /// 부위별 막대 (많은 순, 0이면 흐리게)
  Widget _targetBars(Map<String, int> counts) {
    final order = [..._targets, ...counts.keys.where((k) => !_targets.contains(k))];
    order.sort((a, b) {
      final c = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
      return c != 0 ? c : order.indexOf(a).compareTo(order.indexOf(b));
    });
    final max = counts.values.fold<int>(0, (a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: N2.box(radius: 18),
      child: Column(
        children: [
          for (var i = 0; i < order.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _barRow(
              label: Text(order[i],
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: (counts[order[i]] ?? 0) > 0
                          ? N2.ink
                          : const Color(0xFFB9A58A))),
              labelWidth: 40,
              value: counts[order[i]] ?? 0,
              max: max,
              unit: '종목',
            ),
          ],
        ],
      ),
    );
  }

  // ════════════ 리포트 ════════════

  List<Widget> _reportChildren() {
    final m = _reportMonth;
    final prev = DateTime(m.year, m.month - 1);
    final isThisMonth = m == _month(_today);
    final ready = _ready([m, prev]);

    final entries = _byMonth[m] ?? const <WorkoutDayEntry>[];
    final days = entries.map((e) => _day(e.date)).toSet();
    final prevDays = (_byMonth[prev] ?? const <WorkoutDayEntry>[])
        .map((e) => _day(e.date))
        .toSet();

    return [
      _navRow(
        label: '${m.year}년 ${m.month}월',
        onPrev: () => _moveReport(-1),
        onNext: isThisMonth ? null : () => _moveReport(1),
      ),
      const SizedBox(height: 14),
      if (!ready)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(color: N2.ink),
          ),
        )
      else ...[
        _monthCountCard(isThisMonth ? '이번 달 운동 횟수' : '${m.month}월 운동 횟수',
            days.length, prevDays.length),
        const SizedBox(height: 18),
        _sectionTitle('요일별 운동 횟수', null, big: true),
        const SizedBox(height: 10),
        _weekdayChart(days),
        const SizedBox(height: 18),
        _sectionTitle('부위', null, big: true),
        const SizedBox(height: 10),
        _targetCards(entries, isThisMonth),
        const SizedBox(height: 18),
        _sectionTitle('운동한 시간대', null, big: true),
        const SizedBox(height: 10),
        _timeOfDay(entries),
      ],
    ];
  }

  void _moveReport(int delta) {
    setState(() {
      _reportMonth = DateTime(_reportMonth.year, _reportMonth.month + delta);
      _ensureMonths();
    });
  }

  Widget _monthCountCard(String title, int count, int prevCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: N2.box(
        gradient: N2.orangeGradient,
        radius: 20,
        shadow: const [
          BoxShadow(color: Color(0x295A3A20), offset: Offset(0, 3), blurRadius: 8),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B3F12))),
          _bigNumber('$count', '회'),
          Text('지난달 $prevCount회',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF6B3F12))),
        ],
      ),
    );
  }

  Widget _weekdayChart(Set<DateTime> days) {
    final counts = List<int>.filled(7, 0);
    for (final d in days) {
      counts[_wd(d)]++;
    }
    final max = counts.fold<int>(0, (a, b) => a > b ? a : b);
    final zero = [for (var i = 0; i < 7; i++) if (counts[i] == 0) '${_weekdays[i]}요일'];
    final String message;
    if (days.isEmpty) {
      message = '이 달에는 아직 운동한 기록이 없어요';
    } else if (zero.isEmpty) {
      message = '모든 요일에 운동했어요!';
    } else {
      final names = zero.length == 1
          ? zero.first
          : '${zero.sublist(0, zero.length - 1).join(', ')}과 ${zero.last}';
      message = '$names엔 아직 운동한 적이 없어요';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: N2.box(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 높이를 정하지 않음: 막대 최대 84 + 글씨 높이만큼 (글씨 크기 설정이 커도 넘치지 않게)
          SizedBox(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${counts[i]}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: counts[i] > 0
                                    ? N2.ink
                                    : const Color(0xFFB9A58A))),
                        const SizedBox(height: 6),
                        Container(
                          width: 26,
                          height: counts[i] == 0 ? 6 : 84 * counts[i] / max,
                          decoration: counts[i] == 0
                              ? BoxDecoration(
                                  color: N2.chip,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                      bottom: Radius.circular(4)),
                                  border: Border.all(color: const Color(0xFFCDB89A)),
                                )
                              : BoxDecoration(
                                  gradient: N2.orangeGradient,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                      bottom: Radius.circular(4)),
                                  border: Border.all(color: N2.line),
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(_weekdays[i],
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: i == 0 ? N2.red : N2.inkSub)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(message,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
          ),
        ],
      ),
    );
  }

  /// 제일 많이 한 부위 / 부족한 부위 (종목 수 기준, 같으면 부위 순서대로)
  Widget _targetCards(List<WorkoutDayEntry> entries, bool isThisMonth) {
    final ex = <String, Set<int>>{for (final t in _targets) t: {}};
    final dayCount = <String, Set<DateTime>>{for (final t in _targets) t: {}};
    for (final e in entries) {
      ex.putIfAbsent(e.target, () => {}).add(e.exerciseId);
      dayCount.putIfAbsent(e.target, () => {}).add(_day(e.date));
    }
    final order = ex.keys.toList();
    String pick(bool most) {
      var best = order.first;
      for (final t in order) {
        final c = ex[t]!.length.compareTo(ex[best]!.length);
        if (most ? c > 0 : c < 0) best = t;
      }
      return best;
    }

    final most = pick(true);
    final least = pick(false);
    final monthWord = isThisMonth ? '이번 달' : '이 달';

    Widget label(String svg, String text) => Row(
          children: [
            N2.svg(svg, 20),
            const SizedBox(width: 4),
            Text(text,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: N2.inkSub)),
          ],
        );

    Widget big(String text) => Text(text,
        style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: N2.ink));

    Widget small(String text) => Text(text,
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub));

    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 22),
        alignment: Alignment.center,
        decoration: N2.box(radius: 18, shadow: const []),
        child: small('$monthWord 운동한 부위가 아직 없어요'),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: N2.box(radius: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label(_upSvg, '제일 많이 한 부위'),
                  const SizedBox(height: 6),
                  big(most),
                  const SizedBox(height: 6),
                  small('${ex[most]!.length}종목 · ${dayCount[most]!.length}번 운동'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomPaint(
              painter: _DashedBorderPainter(),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8EC),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label(_alertSvg, '부족한 부위'),
                    const SizedBox(height: 6),
                    big(least),
                    const SizedBox(height: 6),
                    small(ex[least]!.isEmpty
                        ? '$monthWord 아직 0종목'
                        : '$monthWord ${ex[least]!.length}종목'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 운동한 시간대: 운동한 날마다 그날 처음 저장한 시각으로 셈
  Widget _timeOfDay(List<WorkoutDayEntry> entries) {
    final firstHour = <DateTime, int>{};
    for (final e in entries) {
      final d = _day(e.date);
      final h = firstHour[d];
      if (h == null || e.hour < h) firstHour[d] = e.hour;
    }
    // 0 아침 6–11, 1 낮 11–17, 2 저녁 17–21, 3 밤 21시 이후(새벽 포함)
    int slot(int h) => h >= 6 && h < 11
        ? 0
        : h >= 11 && h < 17
            ? 1
            : h >= 17 && h < 21
                ? 2
                : 3;
    final counts = List<int>.filled(4, 0);
    for (final h in firstHour.values) {
      counts[slot(h)]++;
    }
    const names = ['아침', '낮', '저녁', '밤'];
    const ranges = ['6–11시', '11–17시', '17–21시', '21시 이후'];
    final max = counts.fold<int>(0, (a, b) => a > b ? a : b);
    final top = max == 0 ? -1 : counts.indexOf(max);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: N2.box(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (top >= 0) ...[
                N2.svg(top >= 2 ? _moonSvg : _sunSvg, 20),
                const SizedBox(width: 6),
              ],
              Text(top < 0 ? '아직 운동한 기록이 없어요' : '주로 ${names[top]}에 운동했어요',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
            ],
          ),
          for (var i = 0; i < 4; i++) ...[
            const SizedBox(height: 12),
            _barRow(
              label: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(names[i],
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: counts[i] > 0 ? N2.ink : const Color(0xFFB9A58A))),
                  Text(ranges[i],
                      style: const TextStyle(
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFA08A6E))),
                ],
              ),
              labelWidth: 74,
              value: counts[i],
              max: max,
              unit: '회',
              dark: i == top,
            ),
          ],
        ],
      ),
    );
  }

  // ════════════ 공용 ════════════

  Widget _bigNumber(String number, String unit) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
              text: number,
              style: const TextStyle(
                  fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
          TextSpan(
              text: ' $unit',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ],
      ),
      style: const TextStyle(color: N2.ink, height: 1.15),
    );
  }

  Widget _sectionTitle(String title, String? sub, {bool big = false}) {
    return Text.rich(TextSpan(children: [
      TextSpan(
          text: title,
          style: TextStyle(
              fontSize: big ? 15 : 14, fontWeight: FontWeight.w700, color: N2.ink)),
      if (sub != null)
        TextSpan(
            text: '  $sub',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
    ]));
  }

  /// ‹ 가운데 글씨 › (다음이 없으면 흐린 화살표)
  Widget _navRow({
    required String label,
    required VoidCallback onPrev,
    required VoidCallback? onNext,
    bool framed = true,
  }) {
    Widget arrow(IconData icon, VoidCallback? onTap) => PressBounce(
          style: PressStyles.round,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: 32,
              height: 32,
              decoration: N2.box(radius: 10, shadow: const []),
              child: Icon(icon,
                  size: 20, color: N2.line.withOpacity(onTap == null ? 0.4 : 1)),
            ),
          ),
        );

    final row = Row(
      children: [
        arrow(Icons.chevron_left_rounded, onPrev),
        Expanded(
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: framed ? 15 : 16,
                  fontWeight: FontWeight.w700,
                  color: N2.ink)),
        ),
        arrow(Icons.chevron_right_rounded, onNext),
      ],
    );
    if (!framed) return row;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: N2.box(radius: 14),
      child: row,
    );
  }

  /// 이름 | 막대 | 숫자+단위
  Widget _barRow({
    required Widget label,
    required double labelWidth,
    required int value,
    required int max,
    required String unit,
    bool dark = false,
  }) {
    final ratio = max == 0 ? 0.0 : value / max;
    return Row(
      children: [
        SizedBox(width: labelWidth, child: label),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              color: const Color(0xFFF1E3CB),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: N2.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: ratio,
                  heightFactor: 1,
                  child: value == 0
                      ? const SizedBox()
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: dark ? N2.darkGradient : N2.orangeGradient,
                            border: const Border(right: BorderSide(color: N2.line)),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: '$value',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: value > 0 ? N2.ink : const Color(0xFFB9A58A))),
              TextSpan(
                  text: unit,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w500, color: N2.inkSub)),
            ]),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

/// 한 운동 카드: 날짜 | 루틴 이름 + 부위 태그 + 운동 이름들 | ›
class _DayCard extends StatelessWidget {
  final DateTime date;
  final DateTime today;
  final List<WorkoutDayEntry> entries;
  const _DayCard({required this.date, required this.today, required this.entries});

  /// 같은 운동은 1번만 (저장 순서대로)
  List<WorkoutDayEntry> get _unique {
    final seen = <int>{};
    return [for (final e in entries) if (seen.add(e.exerciseId)) e];
  }

  /// 그날 쓴 루틴 이름. 연결이 끊긴 기록뿐이면 '자유 운동'
  String get _title {
    final names = <String>[];
    for (final e in entries) {
      final n = e.routineName;
      if (n != null && !names.contains(n)) names.add(n);
    }
    if (names.isEmpty) return '자유 운동';
    if (names.length <= 2) return names.join(' · ');
    return '${names.take(2).join(' · ')} 외 ${names.length - 2}개';
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _sameDay(date, today);
    final list = _unique;
    final tags = <String, int>{};
    for (final e in list) {
      tags[e.target] = (tags[e.target] ?? 0) + 1;
    }
    final tagOrder = tags.keys.toList()..sort((a, b) => tags[b]!.compareTo(tags[a]!));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PressBounce(
        style: PressStyles.card,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDay(context, list),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: N2.box(shadow: N2.softShadow),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: N2.box(
                      gradient: isToday ? N2.darkGradient : N2.orangeGradient,
                      radius: 12,
                      shadow: const []),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                          '${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}',
                          style: TextStyle(
                              fontSize: 13,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: isToday ? N2.cream : N2.ink)),
                      Text(isToday ? '오늘' : _weekdays[_wd(date)],
                          style: TextStyle(
                              fontSize: 10,
                              height: 1.1,
                              fontWeight: FontWeight.w500,
                              color: isToday ? N2.cream : N2.ink)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Text(_title,
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: N2.ink)),
                          ),
                          for (final t in tagOrder)
                            Container(
                              height: 20,
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                              decoration: BoxDecoration(
                                color: N2.creamLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: N2.line),
                              ),
                              // widthFactor 1 = 글씨 폭만큼만 (Wrap 안에서 한 줄 전체로 늘어나지 않게)
                              child: Center(
                                widthFactor: 1,
                                child: Text('$t ${tags[t]}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: N2.ink)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(list.map((e) => e.exerciseName).join(' · '),
                          style: const TextStyle(
                              fontSize: 12, height: 1.45, color: N2.inkSub)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Icon(Icons.chevron_right_rounded, color: N2.line, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 그날 한 운동 목록 → 누르면 그 운동의 날짜별 기록 (기존 화면)
  void _openDay(BuildContext context, List<WorkoutDayEntry> list) {
    showModalBottomSheet(
      context: context,
      backgroundColor: N2.creamLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            Text('${date.month}월 ${date.day}일 (${_weekdays[_wd(date)]})',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 16, color: N2.ink)),
            const SizedBox(height: 4),
            for (final e in list)
              ListTile(
                title: Text(e.exerciseName,
                    style: const TextStyle(
                        color: N2.ink, fontWeight: FontWeight.w600)),
                subtitle: Text(e.target,
                    style: const TextStyle(color: N2.inkSub, fontSize: 12)),
                trailing: const Icon(Icons.chevron_right_rounded, color: N2.line),
                onTap: () {
                  Navigator.pop(sheet);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WorkoutHistoryDetailScreen(
                        exerciseId: e.exerciseId,
                        exerciseName: e.exerciseName,
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// 부족한 부위 카드의 점선 테두리
class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = N2.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(18)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 시안 아이콘 (03_report.html)
const _upSvg =
    '<svg viewBox="0 0 24 24"><path d="M12 4l7 8h-4.5v8h-5v-8H5z" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/></svg>';
const _alertSvg =
    '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="8.5" fill="#FFF6E6" stroke="#5A3A20" stroke-width="1.4"/><path d="M12 7.5v5.5" stroke="#D9483B" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="16.4" r="1.3" fill="#D9483B"/></svg>';
const _moonSvg =
    '<svg viewBox="0 0 24 24"><path d="M15.5 3.5a8.5 8.5 0 1 0 5 13.5a7 7 0 0 1-5-13.5z" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/></svg>';
// 아침·낮용 해 (시안에 없어서 같은 모양 규칙으로 그림)
const _sunSvg =
    '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="4.6" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.4"/><g stroke="#5A3A20" stroke-width="1.6" stroke-linecap="round"><path d="M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M5.5 18.5l1.7-1.7M16.8 7.2l1.7-1.7"/></g></svg>';
