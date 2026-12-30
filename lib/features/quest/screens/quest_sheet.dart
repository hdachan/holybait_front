import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../provider/quest_provider.dart';
import '../../../data/models/quest_model.dart';
import '../../currency/provider/currency_provider.dart';
import '../../main/provider/main_provider.dart';
import '../../tutorial/routine_tutorial.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../routine/provider/routine_provider.dart';

/// 퀘스트 창 (시안 holyhabit_quest.zip, 2026-12-30)
void showQuestSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x732B1A10),
    isScrollControlled: true,
    builder: (_) => const _QuestSheet(),
  );
}

// 시안 색
const _sheetBg = Color(0xFFF8F1E6);
const _cardBg = Color(0xFFFFFBF3);
const _sub = Color(0xFF9A7A5A);
const _barBg = Color(0xFFEDE0CB);
const _done = Color(0xFF5F8A30);

const _coinSvg =
    '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9.2" fill="#F8C24C" stroke="#5A3A20" stroke-width="1.5"/>'
    '<circle cx="12" cy="12" r="6" fill="none" stroke="#C98A1E" stroke-width="1.4"/>'
    '<path d="M8.6 9.4 C9.6 8.2 11 7.6 12.4 7.8" fill="none" stroke="#FFF6E0" stroke-width="1.4" stroke-linecap="round"/></svg>';
const _clipboardSvg =
    '<svg viewBox="0 0 24 24"><rect x="4.5" y="4" width="15" height="17.5" rx="3" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.5"/>'
    '<rect x="8.5" y="2.5" width="7" height="4" rx="1.5" fill="#FFF6E6" stroke="#5A3A20" stroke-width="1.3"/>'
    '<path d="M8 11h8M8 14.5h8M8 18h5" stroke="#5A3A20" stroke-width="1.5" stroke-linecap="round"/></svg>';
const _routineSvg =
    '<svg viewBox="0 0 24 24"><rect x="4" y="3.5" width="16" height="17" rx="3" fill="#FFF6E6" stroke="#5A3A20" stroke-width="1.5"/>'
    '<path d="M8 9h8M8 12.5h8M8 16h5" stroke="#5A3A20" stroke-width="1.5" stroke-linecap="round"/>'
    '<circle cx="17.5" cy="17.5" r="4" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.3"/>'
    '<path d="M17.5 15.6v3.8M15.6 17.5h3.8" stroke="#5A3A20" stroke-width="1.4" stroke-linecap="round"/></svg>';
const _checkSvg =
    '<svg viewBox="0 0 24 24" fill="none" stroke="#FFF6E8" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M6 12.5l4 4 8-9"/></svg>';

class _QuestSheet extends StatefulWidget {
  const _QuestSheet();

  @override
  State<_QuestSheet> createState() => _QuestSheetState();
}

class _QuestSheetState extends State<_QuestSheet> {
  String _selectedType = 'tutorial';
  bool _doneOpen = false; // 완료한 퀘스트 펼침
  Timer? _clock; // 일일·주간 남은 시간 표시

  static const _tabs = [
    ('tutorial', '튜토리얼'),
    ('daily', '일일'),
    ('weekly', '주간'),
    ('achievement', '업적'),
  ];

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final q = context.read<QuestProvider>();
      q.loadQuests(type: _selectedType);
      q.refreshAllBadges(); // 탭의 빨간 점
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  // 선택한 탭에 맞는 시트 제목
  String _titleFor(String type) => switch (type) {
        'daily' => '일일 퀘스트',
        'weekly' => '주간 퀘스트',
        'achievement' => '업적',
        _ => '초보자 퀘스트',
      };

  void _switchTab(String type) {
    if (_selectedType == type) return;
    setState(() {
      _selectedType = type;
      _doneOpen = false;
    });
    context.read<QuestProvider>().loadQuests(type: type);
  }

  // 서버 기준(한국 시간): 일일 = 매일 자정, 주간 = 월요일 0시
  String? _resetText() {
    final kst = DateTime.now().toUtc().add(const Duration(hours: 9));
    final today = DateTime.utc(kst.year, kst.month, kst.day);
    if (_selectedType == 'daily') {
      final left = today.add(const Duration(days: 1)).difference(kst);
      return '${left.inHours}:${(left.inMinutes % 60).toString().padLeft(2, '0')} 남음';
    }
    if (_selectedType == 'weekly') {
      final next = today.add(Duration(days: 8 - kst.weekday)); // 다음 월요일
      final left = next.difference(kst);
      return left.inDays > 0
          ? '${left.inDays}일 ${left.inHours % 24}시간 남음'
          : '${left.inHours}:${(left.inMinutes % 60).toString().padLeft(2, '0')} 남음';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final quest = context.watch<QuestProvider>();
    final list = quest.quests;
    final claimable = list.where((q) => q.isCompleted).toList();
    final doing = list.where((q) => q.isInProgress).toList();
    final done = list.where((q) => q.isClaimed).toList();
    final reset = _resetText();

    return Container(
      // 탭을 바꿔도 높이 그대로 (시안)
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: _sheetBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: N2.line)),
        boxShadow: [
          BoxShadow(
              color: Color(0x402B1A10), offset: Offset(0, -6), blurRadius: 20)
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 5,
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFD9C7A8),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Row(
              children: [
                SvgPicture.string(_clipboardSvg, width: 22, height: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_titleFor(_selectedType),
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.5,
                          color: N2.ink)),
                ),
                if (list.isNotEmpty)
                  Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '${claimable.length + done.length}',
                            style:
                                const TextStyle(fontSize: 16, color: N2.ink)),
                        TextSpan(text: ' / ${list.length} 완료'),
                      ]),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: N2.inkSub)),
              ],
            ),
          ),
          // 탭 (튜토리얼 / 일일 / 주간 / 업적)
          Container(
            margin: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: N2.chip, borderRadius: BorderRadius.circular(13)),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _QuestTab(
                      label: _tabs[i].$2,
                      isSelected: _selectedType == _tabs[i].$1,
                      dot: quest.hasClaimableFor(_tabs[i].$1),
                      onTap: () => _switchTab(_tabs[i].$1),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: quest.isLoading && list.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(color: N2.orange),
                  )
                : list.isEmpty
                    ? _empty(quest.error ?? '아직 준비 중인 퀘스트예요')
                    : ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                        children: [
                          if (reset != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
                              child: Row(children: [
                                Expanded(
                                  child: Text(
                                      _selectedType == 'daily'
                                          ? '매일 자정에 새로 바뀌어요'
                                          : '매주 월요일 0시에 새로 바뀌어요',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: N2.inkSub)),
                                ),
                                Container(
                                  height: 22,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                      color: N2.ink,
                                      borderRadius: BorderRadius.circular(11)),
                                  child: Text(reset,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: N2.cream)),
                                ),
                              ]),
                            ),
                          if (claimable.isNotEmpty) ...[
                            _sectionTitle('받을 수 있어요', claimable.length, N2.red,
                                N2.red, const Color(0xFFFFF6E8)),
                            for (final q in claimable)
                              _QuestCard(quest: q, type: _selectedType),
                          ],
                          if (doing.isNotEmpty) ...[
                            _sectionTitle('진행 중', doing.length, N2.inkSub,
                                const Color(0xFFE3D3B8), N2.line),
                            for (final q in doing)
                              _QuestCard(quest: q, type: _selectedType),
                          ],
                          if (done.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            _doneBox(done),
                          ],
                        ],
                      ),
          ),
          // 안드로이드 하단 버튼(내비게이션 바)과 겹치지 않게 그 높이만큼 비움
          SizedBox(height: MediaQuery.of(context).viewPadding.bottom),
        ],
      ),
    );
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/n2/meerkat_idle.png', width: 90),
          const SizedBox(height: 8),
          Text(text,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: _sub)),
        ]),
      );

  Widget _sectionTitle(
          String text, int n, Color color, Color badge, Color badgeText) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
        child: Row(children: [
          Text(text,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(width: 6),
          Container(
            height: 18,
            constraints: const BoxConstraints(minWidth: 18),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: badge, borderRadius: BorderRadius.circular(9)),
            child: Text('$n',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: badgeText)),
          ),
        ]),
      );

  // 완료한 퀘스트 N개 (눌러서 펼침)
  Widget _doneBox(List<QuestModel> done) => CustomPaint(
        painter: _DashedBorder(),
        child: Column(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _doneOpen = !_doneOpen),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(children: [
                Expanded(
                  child: Text('완료한 퀘스트 ${done.length}개',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: N2.inkSub)),
                ),
                AnimatedRotation(
                  turns: _doneOpen ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      color: N2.inkSub),
                ),
              ]),
            ),
          ),
          if (_doneOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(children: [
                for (final q in done)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF3EADB),
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Container(
                        width: 24,
                        height: 24,
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                            color: _done, shape: BoxShape.circle),
                        child: SvgPicture.string(_checkSvg),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(q.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: N2.inkSub,
                                decoration: TextDecoration.lineThrough,
                                decorationColor: Color(0x667A5A3A))),
                      ),
                      if (q.rewards.isNotEmpty)
                        Text('받음 · ${q.rewards.join(' · ')}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _sub)),
                    ]),
                  ),
              ]),
            ),
        ]),
      );
}

class _QuestTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool dot;
  final VoidCallback onTap;

  const _QuestTab(
      {required this.label,
      required this.isSelected,
      required this.dot,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [N2.orangeLight, Color(0xFFF3AC51)],
                  stops: [0, .5])
              : null,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected ? N2.dropShadow : null,
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? N2.ink : N2.inkSub)),
          if (dot)
            Positioned(
              right: -10,
              top: -3,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: N2.red,
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: const Color(0xFFFFF6E8), width: 1.5),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _QuestCard extends StatefulWidget {
  final QuestModel quest;
  final String type;
  const _QuestCard({required this.quest, required this.type});

  @override
  State<_QuestCard> createState() => _QuestCardState();
}

class _QuestCardState extends State<_QuestCard> {
  bool _claiming = false; // 받는 중에는 한 번 더 눌리지 않게

  QuestModel get q => widget.quest;

  Future<void> _claim() async {
    if (_claiming) return;
    setState(() => _claiming = true);
    final quests = context.read<QuestProvider>();
    final currency = context.read<CurrencyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await quests.claimReward(q.questId, type: widget.type);
    currency.load(); // 실패해도 서버에서 받아졌을 수 있어서 같이 새로 불러옴
    if (mounted) setState(() => _claiming = false);
    messenger.showSnackBar(SnackBar(
      content: Text(result != null
          ? '🎁 ${result.rewards.join(' · ')} 받았어요!'
          : '보상을 받지 못했어요. 목록을 다시 불러왔어요.'),
      backgroundColor: result != null ? _done : N2.red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ));
  }

  // 퀘스트 그림 (actionType 기준)
  Widget _icon() {
    final a = q.actionType;
    Widget child;
    if (a == 'create_routine') {
      child = SvgPicture.string(_routineSvg, width: 24, height: 24);
    } else if (a == 'battle_win' || a == 'stage_clear') {
      child = Image.asset('assets/images/n2/icon_battle_swords.png',
          width: 28, height: 28);
    } else if (a == 'check_character' || a == 'level_up') {
      child = Image.asset('assets/images/n2/nav_character_face.png', width: 30);
    } else if (a == 'total_steps') {
      child =
          const Icon(Icons.directions_walk_rounded, color: N2.line, size: 24);
    } else {
      child =
          Image.asset('assets/images/n2/icon_sword.png', width: 24, height: 24);
    }
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: N2.creamGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: N2.line),
      ),
      child: child,
    );
  }

  // 오른쪽 아래 이동 버튼 (따라하기 / 시작 / 이어서 / 탐험 / 바로가기)
  (String, VoidCallback)? _go() {
    final a = q.actionType;
    if (widget.type == 'tutorial' &&
        (a == 'create_routine' || a == 'log_workout')) {
      return ('따라하기', _startTutorial);
    }
    if (a == 'battle_win' || a == 'stage_clear' || a == 'level_up')
      return ('탐험', () => _goTab(1));
    if (a == 'check_character') return ('바로가기', () => _goTab(2));
    if (a == 'total_steps') return null; // 걸음 기능이 꺼져 있음
    return (q.progress > 0 ? '이어서' : '시작', () => _goTab(0));
  }

  void _goTab(int index) {
    context.read<MainProvider>().setIndex(index);
    Navigator.pop(context); // 퀘스트 창 닫기
  }

  void _startTutorial() {
    // 루틴이 하나도 없으면 기록 연습을 할 수 없어서 루틴 만들기부터
    final noRoutine = context.read<RoutineProvider>().routines.isEmpty;
    final kind = q.actionType == 'log_workout' && !noRoutine
        ? TutorialKind.log
        : TutorialKind.routine;
    context.read<MainProvider>().setIndex(0); // 홈 탭으로
    Navigator.pop(context); // 퀘스트 창 닫기
    RoutineTutorial.instance
        .start(kind, forLog: q.actionType == 'log_workout' && noRoutine);
  }

  Widget _rewardRow({double fontSize = 12}) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (q.rewardGold > 0) ...[
          SvgPicture.string(_coinSvg, width: 18, height: 18),
          const SizedBox(width: 3),
          Text('${q.rewardGold}',
              style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  color: N2.ink)),
        ],
        if (q.rewardShoeCoin > 0) ...[
          if (q.rewardGold > 0) const SizedBox(width: 6),
          SvgPicture.string(N2.pebbleSvg, width: 18, height: 18),
          const SizedBox(width: 3),
          Text('${q.rewardShoeCoin}',
              style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  color: N2.ink)),
        ],
        if (q.rewardItemName != null && q.rewardItemCount > 0) ...[
          if (q.rewardGold > 0 || q.rewardShoeCoin > 0)
            const SizedBox(width: 6),
          Text('${q.rewardItemName} ${q.rewardItemCount}',
              style: TextStyle(
                  fontSize: fontSize - 1,
                  fontWeight: FontWeight.w800,
                  color: N2.ink)),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final ready = q.isCompleted;
    final go = ready ? null : _go();
    final hasReward = q.rewards.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFFFFF8E8) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: ready ? const Color(0xFFF3AC51) : N2.line,
            width: ready ? 1.5 : 1),
        boxShadow: const [
          BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 2))
        ],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Row(children: [
          _icon(),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(q.title,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.3,
                      color: N2.ink)),
              const SizedBox(height: 3),
              Text(q.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: N2.inkSub)),
              const SizedBox(height: 7),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 6,
                      color: _barBg,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: q.progressRatio,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: ready
                                  ? const [Color(0xFF8DB858), _done]
                                  : const [N2.orangeLight, Color(0xFFF3AC51)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text('${q.progress}/${q.targetCount}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _sub)),
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          if (ready)
            PressBounce(
              style: PressStyles.reward,
              child: GestureDetector(
                onTap: _claiming ? null : _claim,
                child: Opacity(
                  opacity: _claiming ? .6 : 1,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [N2.orangeLight, Color(0xFFF3AC51)],
                          stops: [0, .5]),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: N2.line),
                      boxShadow: N2.dropShadow,
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_claiming)
                        const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: N2.ink))
                      else ...[
                        const Text('받기',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: N2.ink)),
                        if (hasReward) ...[
                          const SizedBox(width: 4),
                          _rewardRow(fontSize: 14)
                        ],
                      ],
                    ]),
                  ),
                ),
              ),
            )
          else
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (hasReward)
                Container(
                  height: 24,
                  padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3DD),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE3C79C)),
                  ),
                  child: _rewardRow(),
                ),
              if (go != null) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: go.$2,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
                    decoration: BoxDecoration(
                        color: N2.ink, borderRadius: BorderRadius.circular(10)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(go.$1,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: N2.cream)),
                      const Icon(Icons.chevron_right_rounded,
                          size: 16, color: N2.cream),
                    ]),
                  ),
                ),
              ],
            ]),
        ]),
        if (ready)
          Positioned(
            left: -12,
            top: -14,
            child: Container(
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: _done,
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    bottomRight: Radius.circular(10)),
              ),
              child: const Text('완료!',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFFF6E8))),
            ),
          ),
      ]),
    );
  }
}

/// 점선 테두리 (완료한 퀘스트 칸)
class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(14)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFC9A97C);
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
