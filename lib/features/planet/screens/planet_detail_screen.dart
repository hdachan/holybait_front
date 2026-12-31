import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../data/models/planet_model.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../../adventure/screens/battle_screen.dart';
import '../../adventure/widgets/pending_battle_dialog.dart';
import '../../currency/provider/currency_provider.dart';
import '../provider/planet_provider.dart';
import '../widgets/roulette_dialog.dart';
import '../widgets/stage_map.dart';
import '../../../core/widgets/max_width.dart';

/// 행성 안 스테이지 = 점 지형 지도 (시안 holyhabit_map_consent.zip, 2026-12-30)
/// 핀 = 스테이지(개수 자동) + 맨 끝 룰렛(기획 중이라 잠김). 보스는 아직 없음
class PlanetDetailScreen extends StatefulWidget {
  final PlanetModel planet;
  const PlanetDetailScreen({super.key, required this.planet});

  @override
  State<PlanetDetailScreen> createState() => _PlanetDetailScreenState();
}

class _PlanetDetailScreenState extends State<PlanetDetailScreen> {
  // 아직 안 깬 첫 스테이지를 골라 둠 (다 깼으면 마지막)
  late int _sel = _firstStage(widget.planet);

  // 탐험하기를 누른 뒤 서버가 배틀을 만드는 동안 (버튼에 "출발 준비 중" + 다시 못 누름, 2026-12-31)
  bool _starting = false;

  static int _firstStage(PlanetModel p) {
    final stages = p.stages;
    final i = stages.indexWhere((s) => s.unlocked && !s.cleared);
    return i >= 0 ? i : (stages.isEmpty ? 0 : stages.length - 1);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AdventureProvider>().loadStages();
      // 끝내지 않은 배틀이 있으면 이어서 하기 / 포기 팝업
      if (mounted) await checkPendingBattleAndPrompt(context);
      // 이어서 이겼으면 새로 열린 스테이지 반영
      if (mounted) context.read<PlanetProvider>().loadPlanets(silent: true);
    });
  }

  /// 지도 아래 카드 자리 (카드가 이보다 조금 커도 지도 아래쪽 빈 곳에 겹칠 뿐)
  static const double _cardSpace = 170;

  static MapPinState _stateOf(PlanetStageModel s) =>
      !s.unlocked ? MapPinState.lock : (s.cleared ? MapPinState.done : MapPinState.now);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdventureProvider>();
    final currency = context.watch<CurrencyProvider>();
    final planets = context.watch<PlanetProvider>().planets;
    // 배틀을 마치면 목록을 다시 불러오므로 항상 최신 행성을 씀
    final planet = planets.firstWhere((p) => p.id == widget.planet.id, orElse: () => widget.planet);
    final index = planets.indexWhere((p) => p.id == planet.id);
    final stages = planet.stages;
    final cleared = stages.where((s) => s.cleared).length;
    final pins = [
      for (final s in stages)
        MapPin(
          label: s.label,
          selectedLabel: s.unlocked && s.monsterName != null ? '${s.label} · ${s.monsterName}' : null,
          state: _stateOf(s),
        ),
      MapPin(label: '룰렛 · $cleared/${stages.length}', state: MapPinState.lock, wheel: true),
    ];
    final sel = _sel.clamp(0, pins.length - 1);

    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              child: Row(children: [
                const N2BackButton(),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(planet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: N2.ink)),
                ),
                const N2CurrencyRow(),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Row(children: [
                Text('구역 ${index >= 0 ? index + 1 : 1}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF9A7A5A))),
                const SizedBox(width: 8),
                Container(width: 60, height: 1, color: const Color(0xFFD9C7A8)),
                const SizedBox(width: 8),
                Text('$cleared / ${stages.length} 클리어',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFE8603A))),
                const SizedBox(width: 8),
                // 폭이 좁으면(아주 작은 폰) 넘치지 않고 작아짐
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text('챕터 근처를 눌러 보세요',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF9A7A5A))),
                  ),
                ),
              ]),
            ),
            // 아래 카드는 지도 위에 겹쳐 둠 → 카드 높이가 바뀌어도(룰렛 ↔ 스테이지) 지도 크기·자리는 그대로
            Expanded(
              child: provider.isLoading && stages.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: N2.orange))
                  : stages.isEmpty
                      ? const Center(
                          child: Text('탐험 구역이 없습니다.', style: TextStyle(color: N2.inkSub, fontWeight: FontWeight.w600)))
                      : Stack(children: [
                          Positioned.fill(
                            bottom: _cardSpace,
                            child: StageMap(
                              key: ValueKey('map${planet.id}-${stages.length}'),
                              pins: pins,
                              selected: sel,
                              wheelDone: cleared / stages.length,
                              onSelect: (i) => setState(() => _sel = i),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: sel >= stages.length
                                ? _card(
                                    code: '룰렛',
                                    tag: _Tag.lock,
                                    name: '구역 룰렛',
                                    desc: '기획 중이에요. 테스트로 무제한 돌려 볼 수 있어요',
                                    button: '테스트로 돌려 보기',
                                    onGo: () => showRouletteDialog(context))
                                : _stageCard(stages[sel], currency),
                          ),
                        ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stageCard(PlanetStageModel s, CurrencyProvider currency) {
    if (!s.unlocked) {
      return _card(code: s.label, tag: _Tag.lock, name: '???', desc: '앞 스테이지를 깨면 열려요', button: '잠겨 있어요');
    }
    final name = s.monsterName ?? s.name;
    final desc = s.description.trim().isNotEmpty ? s.description : '$name${_josa(name)} 기다리고 있어요';
    return _card(
      code: s.label,
      tag: s.cleared ? _Tag.done : _Tag.now,
      name: name,
      desc: desc,
      button: s.cleared ? '다시 탐험하기' : '탐험하기',
      level: s.maxLevel,
      coin: s.shoeCoinCost,
      busy: _starting,
      onGo: () => _onStageTap(s, currency),
    );
  }

  Widget _card({
    required String code,
    required _Tag tag,
    required String name,
    required String desc,
    required String button,
    int? level,
    int? coin,
    VoidCallback? onGo,
    bool busy = false,
  }) {
    final (tagText, tagBg, tagFg) = switch (tag) {
      _Tag.done => ('✓ 깸', const Color(0xFFE3EFCF), const Color(0xFF49711D)),
      _Tag.now => ('도전 가능', const Color(0xFFFDE8C5), const Color(0xFFB5701F)),
      _Tag.lock => ('잠김', const Color(0xFFEADBC4), const Color(0xFF8C7458)),
    };
    Widget chip(Widget child, {Color bg = Colors.white, Color? border}) => Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: border == null ? null : Border.all(color: border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [child]),
        );
    const chipText = TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: N2.ink);
    final go = Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      decoration: onGo == null
          ? BoxDecoration(
              color: const Color(0xFFEADBC4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFCDB89A)),
            )
          : BoxDecoration(
              gradient: N2.orangeGradient,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: N2.line),
              boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
            ),
      child: busy
          ? const Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: N2.ink)),
              SizedBox(width: 8),
              Text('출발 준비 중…',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: N2.ink)),
            ])
          : Text(button,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w900, color: onGo == null ? const Color(0xFFA08A6E) : N2.ink)),
    );
    return Container(
      margin: EdgeInsets.fromLTRB(14, 0, 14, 16),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: N2.creamGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: N2.line),
        boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              chip(Text(code, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFFDE8C5))),
                  bg: N2.ink),
              const SizedBox(width: 6),
              chip(Text(tagText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: tagFg)),
                  bg: tagBg, border: tagFg),
            ]),
            const SizedBox(height: 6),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.5, color: N2.ink)),
            const SizedBox(height: 4),
            Text(desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: N2.inkSub)),
            if (level != null || coin != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (level != null) chip(Text('권장 Lv.$level', style: chipText), border: N2.line),
                if (coin != null) ...[
                  const SizedBox(width: 6),
                  chip(
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        SvgPicture.string(N2.pebbleSvg, width: 16, height: 16),
                        const SizedBox(width: 4),
                        Text('$coin', style: chipText),
                      ]),
                      border: N2.line),
                ],
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 12),
        onGo == null || busy ? go : PressBounce(style: PressStyles.wood, child: GestureDetector(onTap: onGo, child: go)),
      ]),
    );
  }

  void _onStageTap(PlanetStageModel stage, CurrencyProvider currency) async {
    if (_starting) return;
    if (currency.shoeCoin < stage.shoeCoinCost) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('신발코인이 부족합니다. (보유: ${currency.shoeCoin}개)'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ));
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: Text(stage.name,
            style: const TextStyle(color: N2.ink, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stage.description,
                style: const TextStyle(color: N2.inkSub)),
            if (stage.expReward > 0) ...[
              const SizedBox(height: 12),
              const Text('이기면', style: TextStyle(color: N2.inkSub, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                  '✨ 경험치 ${stage.expReward}   💰 골드 ${stage.goldReward}   🌿 재료 ${stage.materialReward}',
                  style: const TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 12),
            Row(children: [
              const Text('👟 신발코인 ',
                  style: TextStyle(color: N2.inkSub)),
              Text('${stage.shoeCoinCost}개',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFF4A259))),
              const Text(' 소모',
                  style: TextStyle(color: N2.inkSub)),
            ]),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('취소',
                style:
                TextStyle(color: N2.inkSub)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF4A259),
                foregroundColor: N2.ink),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('탐험하기'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final provider = context.read<AdventureProvider>();
    setState(() => _starting = true);
    final result = await provider.startBattle(stage.id);
    if (mounted) setState(() => _starting = false);

    if (result == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(provider.error ?? '탐험 시작에 실패했습니다.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
        // 끝내지 않은 배틀 때문에 막혔을 수 있음 (시작 응답만 못 받은 경우 포함)
        await checkPendingBattleAndPrompt(context);
      }
      return;
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BattleScreen(battle: result)),
      ).then((_) {
        provider.loadStages();
        if (!mounted) return;
        context.read<CurrencyProvider>().load();
        context.read<PlanetProvider>().loadPlanets(silent: true);
      });
    }
  }
}


enum _Tag { done, now, lock }

/// 받침 있으면 이, 없으면 가
String _josa(String w) {
  if (w.isEmpty) return '가';
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return '이(가)';
  return (c - 0xAC00) % 28 == 0 ? '가' : '이';
}
