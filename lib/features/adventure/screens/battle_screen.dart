import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../battle_anim/battle_anim_config.dart';
import '../battle_anim/battle_anim_player.dart';
import '../provider/adventure_provider.dart';
import '../widgets/battle_board.dart';
import '../../../data/models/adventure_model.dart';
import '../../../data/models/battle_model.dart';
import '../../../core/widgets/n2.dart';
import '../../currency/provider/currency_provider.dart';
import '../../quest/provider/quest_provider.dart';

/// 배틀 화면 (3×3 맵 · 룰렛 카드)
/// 서버가 룰렛까지 계산해 준 장면(events)을 보여 주고, 고른 카드를 보내 다음 장면을 받음
class BattleScreen extends StatefulWidget {
  final BattleModel battle;

  /// 개발용 모의 배틀: 서버 대신 이 함수가 다음 장면을 만들어 줌
  final BattleModel Function(int card)? previewPick;

  const BattleScreen({super.key, required this.battle, this.previewPick});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

enum _Phase { playing, spinning, picking, sending, failed, finished }

const _poisonColor = Color(0xFF3E8E5A); // 독
const _dimColor = Color(0xF0120B07); // 카드 고를 때 어두운 화면 (거의 검정)

class _BattleScreenState extends State<BattleScreen>
    with TickerProviderStateMixin {
  // 내 공격 이펙트: 서버가 준 가방 착용 이펙트, 없거나 모르는 이름이면 불꽃 베기
  static const _playerEffectKey = 'fire_slash'; // 불꽃 베기
  // 몬스터 공격 이펙트: 서버가 준 몬스터별 값, 없거나 모르는 이름이면 발톱 3줄
  static const _defaultMonsterEffectKey = 'claw';

  bool get _isPreview => widget.previewPick != null;

  late BattleModel _battle;
  late int _playerHp;
  late int _monsterHp;
  late int _row;
  late int _col;
  bool _guard = false;
  int _turn = 0;
  String? _action; // 예고된 스킬
  String? _actionEffect; // 예고된 스킬의 효과 (독·버프)
  List<BattleEffect> _effects = const []; // 걸려 있는 효과
  List<BattleCell> _zone = const []; // 독 장판
  List<BattleCell> _danger = const [];
  List<BattleCard> _cards = const [];
  BattleCell _cardsFrom = (0, 0); // 카드가 나왔을 때 내 자리 (이동한 뒤에도 카드 글씨 유지)
  bool _hitting = false; // 때리는 장면 중 (스킬 예고 표시와 데미지 숫자가 겹치지 않게)
  List<BattleCard>? _spinFaces; // 룰렛이 도는 동안 보여 줄 가짜 카드
  int _spinStopped = 0; // 멈춘 카드 수
  int? _picked;
  bool _threeAttacks = false;
  bool _dodged = false;
  _Phase _phase = _Phase.playing;
  String _message = '';
  bool _isConfirming = false;

  // 내가 맞을 때 내 HP 칸 흔들림·번쩍임
  late final AnimationController _playerShakeCtrl = _ctrl(350);
  late final Animation<double> _playerShakeAnim = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: -10.0), weight: 20),
    TweenSequenceItem(tween: Tween(begin: -10.0, end: 10.0), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 10.0, end: -6.0), weight: 20),
    TweenSequenceItem(tween: Tween(begin: -6.0, end: 0.0), weight: 20),
  ]).animate(
      CurvedAnimation(parent: _playerShakeCtrl, curve: Curves.easeInOut));
  late final AnimationController _playerFlashCtrl = _ctrl(200);
  late final AnimationController _boomCtrl = _ctrl(650); // 불길이 터짐
  late final AnimationController _flipCtrl = _ctrl(520); // 판 뒤집기
  late final AnimationController _hopCtrl = _ctrl(600); // 캐릭터가 폴짝
  late final AnimationController _bigTextCtrl = _ctrl(1400); // "회피!" 같은 큰 글자
  // 시안 연출 (2026-12-29)
  late final AnimationController _bobCtrl = _ctrl(1800)
    ..repeat(reverse: true); // 위 알약 둥둥
  late final AnimationController _cardInCtrl = _ctrl(900); // 카드가 날아 들어옴
  late final AnimationController _mergeCtrl = _ctrl(650); // 공격 3장이 가운데로 모임
  late final AnimationController _cutCtrl = _ctrl(1500); // 필살기 컷인
  bool _cutIn = false;
  String _bigText = '';
  Color _bigTextColor = N2.green;

  // 배틀 연출 (frame-lab 설정 그대로 재생)
  final _anim = BattleAnimController();
  BattleAnimConfig? _animConfig;
  Map<String, List<ui.Image>>? _animFrames;
  bool _animLoading = true;

  AnimationController _ctrl(int ms) =>
      AnimationController(vsync: this, duration: Duration(milliseconds: ms));

  @override
  void initState() {
    super.initState();
    final b = widget.battle;
    _battle = b;
    if (b.events.isEmpty) {
      _applySnapshot(b); // 이어하기: 저장된 자리부터
    } else {
      // 처음 시작: 체력 가득, 맨 뒷줄 가운데
      _playerHp = b.playerMaxHp;
      _monsterHp = b.monsterMaxHp;
      _row = b.rows - 1;
      _col = b.cols ~/ 2;
    }
    _message = b.events.isEmpty ? '이어서 싸워요!' : '${b.monsterName}이(가) 나타났어요!';

    // 그림을 모두 읽은 뒤 배틀 시작
    _loadAnim().then((_) async {
      if (await _wait(700)) await _run(b);
    });
  }

  void _applySnapshot(BattleModel b) {
    _playerHp = b.playerHp;
    _monsterHp = b.monsterHp;
    _row = b.row;
    _col = b.col;
    _guard = b.guard;
    _turn = b.turn;
    _action = b.action;
    _actionEffect = b.actionEffect;
    _effects = b.effects;
    _zone = b.zoneCells;
    _danger = b.dangerCells;
    _cards = b.cards;
    _cardsFrom = (b.row, b.col);
  }

  Future<void> _loadAnim() async {
    try {
      final config = await BattleAnimConfig.load();
      final monster = config.resolveMonster(_battle.monsterImageKey);
      final slash = config.slashEffect(_battle.playerAttackEffect) ??
          config.effect(_playerEffectKey);
      final claw = config.clawEffect(_battle.monsterAttackEffect) ??
          config.effect(_defaultMonsterEffectKey);
      Future<List<ui.Image>> effect(BattleAnimAsset? e) => e == null
          ? Future.value(<ui.Image>[])
          : BattleAnimImages.loadAll(
              BattleAnimAsset.effectPaths(e.key, e.frames));
      final frames = await Future.wait([
        monster == null
            ? Future.value(<ui.Image>[])
            : BattleAnimImages.loadAll(BattleAnimAsset.monsterPaths(monster.key,
                frames: monster.frames)),
        effect(slash),
        effect(claw),
      ]);
      if (!mounted) return;
      setState(() {
        _animConfig = config;
        _animFrames = {
          'monster': frames[0],
          'slash': frames[1],
          'claw': frames[2]
        };
        _animLoading = false;
      });
    } catch (_) {
      // 설정을 못 읽으면 연출 없이 진행 (몬스터는 👾로 표시)
      if (mounted) setState(() => _animLoading = false);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _playerShakeCtrl.dispose();
    _playerFlashCtrl.dispose();
    _boomCtrl.dispose();
    _flipCtrl.dispose();
    _hopCtrl.dispose();
    _bigTextCtrl.dispose();
    _bobCtrl.dispose();
    _cardInCtrl.dispose();
    _mergeCtrl.dispose();
    _cutCtrl.dispose();
    super.dispose();
  }

  // ── 장면 재생 ──────────────────────────────

  /// 기다리기. 화면이 닫혔으면 false
  Future<bool> _wait(int ms) async {
    await Future.delayed(Duration(milliseconds: ms));
    return mounted;
  }

  Future<void> _run(BattleModel b) async {
    _battle = b;
    setState(() => _phase = _Phase.playing);
    for (final e in b.events) {
      await _playEvent(e);
      if (!mounted) return;
    }
    if (b.isFinished) {
      if (b.events.isEmpty && b.isWin) _anim.die();
      setState(() {
        _applySnapshot(b);
        _clearRoulette(); // 불 칸·스킬 예고 지우기
        _phase = _Phase.finished;
        _message = b.isWin
            ? '${b.monsterName}을(를) 쓰러뜨렸어요!\n보상을 받으세요.'
            : _isTimeoutLose
                ? '⏱ 시간 초과! 50턴 안에 쓰러뜨리지 못했어요.'
                : '아쉽게 졌어요...\n더 강해져서 도전하세요!';
      });
    } else {
      setState(() {
        _applySnapshot(b);
        _picked = null;
        _phase = _Phase.picking;
        // 이어하기(앱을 껐다 켬)는 룰렛 장면 없이 바로 고르기라 카드 등장 연출을 여기서 시작 (안 하면 카드가 투명)
        if (_cardInCtrl.value == 0 && !_cardInCtrl.isAnimating) {
          _mergeCtrl.value = 0;
          _cardInCtrl.forward(from: 0);
        }
        _message = '${_skillComing(b.action, b.actionEffect)}\n카드 한 장을 골라요';
      });
    }
  }

  /// 카드를 고를 때 위에 뜨는 말
  String _skillComing(String? action, String? effect) => switch (action) {
        'FLIP' => '판 뒤집기! 곧 뒷줄로 밀려나요.',
        'BUFF' =>
          '${_battle.monsterName}이(가) ${BattleEffect.label(effect)}을(를) 써요!',
        'POISON' => '독 던지기! 피할 수 없어요. 회복 카드로 풀 수 있어요',
        'ZONE' => '독 장판! 초록 칸에 서 있으면 독에 걸려요',
        _ => effect == 'POISON' ? '스킬이 와요! 맞으면 독까지 걸려요' : '스킬이 와요!',
      };

  Future<void> _playEvent(BattleEvent e) async {
    await _playEventBody(e);
    if (!mounted) return;
    // 장면이 끝난 뒤 걸려 있는 효과·장판 (예전 서버는 비어 있음)
    setState(() {
      _effects = e.effects;
      _zone = e.zoneCells;
    });
  }

  Future<void> _playEventBody(BattleEvent e) async {
    final monster = _battle.monsterName;
    setState(() => _turn = e.turn);
    switch (e.type) {
      case 'PLAYER_HIT':
        await _hit('player', '-${e.damage}', '공격! ${e.damage} 데미지', e);
      case 'HOLY_SKILL':
        // 공격 카드 3장일 때만: 카드가 하나로 모임 → 필살기 컷인 → 때림 (카드는 안 고름)
        setState(() {
          _threeAttacks = true;
          _message = '공격 카드 3장! 필살기가 나가요';
        });
        if (!await _wait(700)) return;
        await _mergeCtrl.forward(from: 0);
        if (!mounted) return;
        setState(() {
          _cards = const [];
          _threeAttacks = false;
          _cutIn = true;
        });
        await _cutCtrl.forward(from: 0);
        if (!mounted) return;
        setState(() => _cutIn = false);
        _mergeCtrl.value = 0;
        await _hit(
            'player', '-${e.damage}', '필살기 $_attackName! ${e.damage} 데미지', e,
            power: 1.7);
        await _wait(300);
      case 'MONSTER_HIT':
        await _hit(
            'monster',
            e.damage == 0 ? '막았다!' : '-${e.damage}',
            e.damage == 0
                ? '방패로 막았어요!'
                : e.blocked > 0
                    ? '방패로 ${e.blocked} 막고 ${e.damage} 데미지'
                    : '$monster 공격! ${e.damage} 데미지',
            e);
      case 'ROULETTE':
        await _roulette(e);
      case 'MOVE':
        setState(() {
          _row = e.row;
          _col = e.col;
          _message = '${battleRowName(e.row, _battle.rows)}로 움직였어요';
        });
        await _wait(750);
      case 'SHIELD':
        setState(() {
          _guard = true;
          _message = '방패를 들었어요! 다음 공격을 한 번 막아요';
        });
        await _wait(900);
      case 'HEAL':
        _showBigText('+${e.damage}', N2.green);
        setState(() {
          _playerHp = e.playerHp;
          _message = e.cured
              ? '체력을 ${e.damage} 회복하고 독도 풀렸어요!'
              : '체력을 ${e.damage} 회복했어요';
        });
        await _wait(900);
      case 'SKILL':
        await _monsterSkill(e);
      case 'FLIP':
        setState(() => _message = '$monster이(가) 판을 뒤집었어요!');
        if (!await _wait(350)) return;
        final wasBack = _row == e.row;
        _flipCtrl.forward(from: 0);
        if (!await _wait(260)) return;
        setState(() {
          _clearRoulette();
          _row = e.row;
          _col = e.col;
          _message = wasBack ? '이미 뒷줄이라 그대로예요!' : '뒷줄로 밀려났어요!';
        });
        await _wait(1000);
      case 'POISON_TICK':
        _hurt();
        _showBigText('-${e.damage}', _poisonColor);
        setState(() {
          _playerHp = e.playerHp;
          _message = '🟢 독 때문에 ${e.damage} 데미지';
        });
        await _wait(900);
      case 'POISONED':
        _showBigText('독!', _poisonColor);
        setState(() {
          _clearRoulette();
          _message = '🟢 독에 걸렸어요! 매 턴 -${e.damage}\n회복 카드로 풀 수 있어요';
        });
        await _wait(1200);
      case 'THORNS':
        _hurt();
        setState(() {
          _playerHp = e.playerHp;
          _message = '🌵 가시에 찔렸어요! ${e.damage} 데미지';
        });
        await _wait(800);
      case 'BUFF':
        final label = BattleEffect.label(e.effect);
        _showBigText(label, N2.orange);
        setState(() {
          _clearRoulette();
          _message = switch (e.effect) {
            'THORNS' => '$monster이(가) 가시갑옷을 입었어요!\n때리면 ${e.damage}% 돌려받아요',
            'ARMOR' => '$monster이(가) 단단해졌어요!\n내 공격 -${e.damage}',
            'POWER' => '$monster의 공격력이 올랐어요!\n공격 +${e.damage}',
            _ => '$monster이(가) $label!',
          };
        });
        await _wait(1300);
      case 'ZONE':
        setState(() {
          _clearRoulette();
          _zone = e.zoneCells;
          _message = '🟢 바닥에 독 장판이 깔렸어요!\n초록 칸에 서 있으면 독에 걸려요';
        });
        await _wait(1300);
    }
  }

  /// 때리는 장면 하나 (view: 'player' 내 공격 / 'monster' 몬스터 공격). 숫자가 뜨는 순간 체력 반영
  /// power: 타격감 세기 (필살기는 크게)
  Future<void> _hit(
      String view, String damageText, String message, BattleEvent e,
      {double power = 1}) async {
    setState(() => _hitting = true);
    if (view == 'player') _hopCtrl.forward(from: 0);
    final config = _animConfig;
    final hitMs = config?.views[view]?.damage?.timed.startMs.round() ?? 200;
    // 내 공격만: 숫자가 뜨는 순간 몬스터가 맞음 → 잠깐 멈춤·번쩍임·밀려남·파편, 그 전엔 궤적
    final played = config != null
        ? _anim.play(view,
            damageText: damageText,
            impactMs: view == 'player' ? hitMs.toDouble() : null,
            power: power)
        : Future<void>.delayed(const Duration(milliseconds: 900));
    if (!await _wait(hitMs)) return;
    setState(() {
      _playerHp = e.playerHp;
      _monsterHp = e.monsterHp;
      _guard = e.guard;
      _message = message;
    });
    if (view == 'monster' && e.damage > 0) _hurt();
    final dead = view == 'player' && e.monsterHp <= 0;
    if (dead) _anim.die(); // 서서히 사라짐
    await played;
    if (!await _wait(dead ? 700 : 450)) return;
    setState(() => _hitting = false);
  }

  void _hurt() {
    _playerShakeCtrl.forward(from: 0);
    _playerFlashCtrl.forward(from: 0).then((_) {
      if (mounted) _playerFlashCtrl.reverse();
    });
  }

  Future<void> _monsterSkill(BattleEvent e) async {
    setState(() => _message = '${_battle.monsterName} 스킬!');
    if (!await _wait(700)) return;
    _boomCtrl.forward(from: 0);
    if (e.dodged) {
      setState(() {
        _dodged = true;
        _message = '스킬을 피했어요!';
      });
      _hopCtrl.forward(from: 0);
      _showBigText('회피!', N2.green);
      if (!await _wait(1400)) return;
    } else {
      await _hit(
          'monster',
          e.damage == 0 ? '막았다!' : '-${e.damage}',
          e.damage == 0
              ? '방패로 스킬을 막았어요!'
              : e.blocked > 0
                  ? '방패로 ${e.blocked} 막고 ${e.damage} 데미지'
                  : '스킬에 맞았어요! ${e.damage} 데미지',
          e);
      if (!mounted) return;
    }
    setState(() {
      _dodged = false;
      _clearRoulette();
    });
    await _wait(200);
  }

  void _clearRoulette() {
    _action = null;
    _actionEffect = null;
    _danger = const [];
    _cards = const [];
    _picked = null;
  }

  /// 스킬 예고 + 카드 3장이 하나씩 멈춤
  Future<void> _roulette(BattleEvent e) async {
    setState(() {
      _action = e.action;
      _actionEffect = e.effect;
      _danger = e.dangerCells;
      _message = switch (e.action) {
        'FLIP' => '판 뒤집기를 준비해요!',
        'BUFF' =>
          '${_battle.monsterName}이(가) ${BattleEffect.label(e.effect)}을(를) 준비해요!',
        'POISON' => '독 던지기를 준비해요! 피할 수 없어요',
        'ZONE' => '독 장판을 준비해요! 초록 칸을 피하세요',
        _ => e.effect == 'POISON'
            ? '스킬을 준비해요! 불 칸을 피하세요 (맞으면 독)'
            : '스킬을 준비해요! 불 칸을 피하세요',
      };
    });
    if (!await _wait(800)) return;
    final rnd = math.Random();
    BattleCard fake() => switch (rnd.nextInt(4)) {
          0 => BattleCard(BattleCardType.move,
              row: _row == 0 ? 1 : _row - 1, col: rnd.nextInt(_battle.cols)),
          1 => const BattleCard(BattleCardType.attack),
          2 => const BattleCard(BattleCardType.shield),
          _ => const BattleCard(BattleCardType.heal),
        };
    const stops = [8, 13, 18];
    setState(() {
      _cards = e.cards;
      _cardsFrom = (_row, _col);
      _picked = null;
      _phase = _Phase.spinning;
    });
    _mergeCtrl.value = 0;
    _cardInCtrl.forward(from: 0);
    for (var i = 0; i <= stops.last; i++) {
      setState(() {
        _spinFaces = [fake(), fake(), fake()];
        _spinStopped = stops.where((s) => i >= s).length;
      });
      if (!await _wait(i > 12 ? 85 : 50)) return;
    }
    setState(() {
      _spinFaces = null;
      _phase = _Phase.playing;
    });
  }

  void _showBigText(String text, Color color) {
    setState(() {
      _bigText = text;
      _bigTextColor = color;
    });
    _bigTextCtrl.forward(from: 0);
  }

  // ── 카드 고르기 ──────────────────────────────

  Future<void> _pick(int index) async {
    if (_phase != _Phase.picking && _phase != _Phase.failed) return;
    setState(() {
      _picked = index;
      _phase = _Phase.sending;
    });
    BattleModel? next;
    if (_isPreview) {
      next = widget.previewPick!(index);
    } else {
      // 응답을 못 받아 다시 보내도 서버가 한 번만 처리하고 같은 결과를 줌
      next = await context
          .read<AdventureProvider>()
          .pickCard(_battle.battleId, _battle.turn, index);
    }
    if (!mounted) return;
    if (next == null) {
      setState(() {
        _phase = _Phase.failed;
        _message = '연결이 원활하지 않아요.\n다시 연결을 눌러 주세요';
      });
      return;
    }
    await _run(next);
  }

  // ── 보상 ──────────────────────────────

  Future<void> _confirm() async {
    if (_isPreview) {
      Navigator.pop(context);
      return;
    }
    setState(() => _isConfirming = true);
    final provider = context.read<AdventureProvider>();
    final result = await provider.confirmRewards();
    if (!mounted) return;
    setState(() => _isConfirming = false);
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('보상 수령에 실패했습니다.'),
        backgroundColor: Colors.red,
      ));
      return;
    }
    context.read<CurrencyProvider>().load();
    context
        .read<QuestProvider>()
        .refreshAllBadges(); // '1-1 깨기' 같은 퀘스트가 끝났으면 빨간 점

    // 1. 결과 다이얼로그
    await _showResultDialog(result);
    if (!mounted) return;

    // 2. 레벨업 연출 (레벨업 했을 때만)
    if (result.levelsGained > 0) {
      await _showLevelUpDialog(result);
      if (!mounted) return;
    }

    // 3. 캐릭터 드롭 팝업 (드롭 됐을 때만)
    if (result.hasDroppedCharacter) {
      await _showDropDialog(result);
      if (!mounted) return;
    }

    if (mounted) Navigator.pop(context);
  }

  Future<void> _showResultDialog(BattleConfirmResult result) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text(
            result.isWin ? '🎉 승리!' : (_isTimeoutLose ? '⏱ 시간 초과' : '💀 패배'),
            style: TextStyle(
                color: result.isWin ? Colors.amber : Colors.red,
                fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (result.isWin) ...[
              _rewardRow('✨ 경험치', '+${result.expGained} EXP'),
              _rewardRow('💰 골드', '+${result.goldGained} G'),
              if (result.levelsGained > 0)
                _rewardRow('⬆️ 레벨업', '${result.levelsGained}번!',
                    highlight: true),
              if (result.hasDroppedCharacter)
                _rewardRow('🎁 캐릭터 획득', result.droppedCharacterName!,
                    highlight: true),
            ] else
              Text(
                  _isTimeoutLose
                      ? '50턴 안에 쓰러뜨리지 못했어요.\n공격력을 더 키워서 도전하세요!'
                      : '다음엔 더 강해져서 도전하세요!',
                  style: const TextStyle(color: Colors.grey)),
            if (result.materialGained > 0)
              _rewardRow('🌿 흔한 재료', '+${result.materialGained}'),
            if (result.pieceGained != null)
              _rewardRow('💎 조각', '${result.pieceGained} +1', highlight: true),
            if (result.openedStage != null)
              _rewardRow('🔓 새 스테이지', '${result.openedStage} 열림!',
                  highlight: true),
            const SizedBox(height: 12),
            const Divider(),
            Text('현재 Lv.${result.newLevel}',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (result.newExp / result.requiredExp).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.grey.withOpacity(0.2),
                valueColor: const AlwaysStoppedAnimation(Colors.deepPurple),
              ),
            ),
            const SizedBox(height: 4),
            Text('${result.newExp} / ${result.requiredExp} EXP',
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  // 레벨업 팝업 (임시 디자인, N2 색. 2026-12-08)
  // "공격 37 → 40 (+3)" — 레벨업 전 값은 서버 prevAtk 등 (예전 서버면 새 값만)
  Future<void> _showLevelUpDialog(BattleConfirmResult result) async {
    final fromLevel =
        result.prevLevel ?? (result.newLevel - result.levelsGained);
    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x8C2B1A10),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          decoration: N2.box(radius: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                decoration: N2.box(gradient: N2.orangeGradient, radius: 14),
                child: const Text('LEVEL UP!',
                    style: TextStyle(
                        color: N2.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5)),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Lv $fromLevel',
                      style: const TextStyle(
                          color: N2.inkSub,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.arrow_forward_rounded,
                        color: N2.inkSub, size: 20),
                  ),
                  Text('Lv ${result.newLevel}',
                      style: const TextStyle(
                          color: N2.green,
                          fontSize: 24,
                          fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8EC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: N2.line.withOpacity(0.4)),
                ),
                child: Column(
                  children: [
                    _levelStatRow('assets/images/n2/icon_sword.png', '공격',
                        result.prevAtk, result.newAtk),
                    const SizedBox(height: 8),
                    _levelStatRow('assets/images/n2/icon_leaf_medal.png', '방어',
                        result.prevDef, result.newDef),
                    const SizedBox(height: 8),
                    _levelStatRow('assets/images/n2/heart.png', '체력',
                        result.prevMaxHp, result.newMaxHp),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: N2Button(
                  label: '계속하기',
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _levelStatRow(String icon, String label, int? before, int after) {
    final gain = before == null ? null : after - before;
    return Row(
      children: [
        Image.asset(icon, width: 24, height: 24, fit: BoxFit.contain),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                color: N2.ink, fontSize: 15, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (before != null) ...[
          Text('$before',
              style: const TextStyle(
                  color: N2.inkSub, fontSize: 15, fontWeight: FontWeight.w600)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child:
                Icon(Icons.arrow_forward_rounded, color: N2.inkSub, size: 16),
          ),
        ],
        Text('$after',
            style: const TextStyle(
                color: N2.ink, fontSize: 18, fontWeight: FontWeight.w900)),
        if (gain != null && gain > 0) ...[
          const SizedBox(width: 8),
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE3EFCF),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: N2.green),
            ),
            child: Text('+$gain',
                style: const TextStyle(
                    color: Color(0xFF3E6317),
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ],
    );
  }

  // 캐릭터 드롭 팝업
  Future<void> _showDropDialog(BattleConfirmResult result) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1A3A2A), Color(0xFF0D1F0D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: Colors.greenAccent.withOpacity(0.6), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.greenAccent.withOpacity(0.3),
                blurRadius: 30,
                spreadRadius: 5,
              )
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎁', style: TextStyle(fontSize: 52)),
              const SizedBox(height: 12),
              const Text('캐릭터 획득!',
                  style: TextStyle(
                      color: Colors.greenAccent,
                      fontSize: 24,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('새로운 캐릭터를 획득했어요!',
                  style: TextStyle(color: Colors.white70, fontSize: 14)),
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  result.droppedCharacterName ?? '',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              const Text('캐릭터 화면에서 확인해보세요',
                  style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('확인',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rewardRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          Text(value,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: highlight ? Colors.amber : Colors.deepPurple)),
        ],
      ),
    );
  }

  // 서버 턴 상한(50턴)에 걸려 패배 — 내 체력이 남아 있는데 패배인 경우
  bool get _isTimeoutLose => _battle.status == 'LOSE' && _battle.playerHp > 0;

  Future<void> _askLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('모험 중단'),
        content: const Text('지금 나가면 이 모험은 끝나고\n보상을 받을 수 없습니다.\n나가시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('계속하기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    if (!_isPreview) {
      // 직접 나가면 서버에서 배틀 포기 처리 (튕긴 경우만 다음에 이어서 하기)
      // 전송이 실패하면 배틀이 남아 다음 행성 진입 때 "이전 배틀" 팝업으로 처리됨
      context.read<AdventureProvider>().abandonBattle(_battle.battleId);
    }
    Navigator.pop(context);
  }

  // ── 화면 (시안 holyhabit_battle.zip 01·02·04, 2026-12-29) ──────────────

  /// 카드 고르는 창이 떠 있는지 (고른 뒤 장면이 재생될 때는 닫힘)
  bool get _showCards =>
      _cards.isNotEmpty &&
      (_threeAttacks ||
          _phase == _Phase.spinning ||
          _phase == _Phase.picking ||
          _phase == _Phase.sending ||
          _phase == _Phase.failed ||
          (_phase == _Phase.playing && _picked == null));

  /// 컷인 그림: 지금은 모든 캐릭터가 홀리 만세 그림 (나중에 서버 이미지 키로 캐릭터마다)
  static String _cutInImage(String? imageKey) =>
      'assets/images/n2/meerkat_cheer.png';

  /// 착용한 공격 이펙트 이름 (가방). 없으면 불꽃 베기
  String get _attackName =>
      _animConfig?.slashEffect(_battle.playerAttackEffect)?.name ??
      _animConfig?.effect(_playerEffectKey)?.name ??
      '불꽃 베기';

  @override
  Widget build(BuildContext context) {
    final activeChar = context.watch<AdventureProvider>().activeCharacter;
    final isHoly =
        _isPreview || (activeChar?.imageKey ?? '').startsWith('char_holy');
    final charEmoji =
        switch (activeChar?.imageKey?.replaceFirst(RegExp(r'_evo\d+$'), '')) {
      'char_manly' => '👊',
      'char_smart' => '🤓',
      'char_builder' => '📐',
      _ => '🐻',
    };
    final monsterAsset = _animConfig?.resolveMonster(_battle.monsterImageKey);
    final Widget? monsterIcon = monsterAsset == null
        ? null
        : Image.asset(
            BattleAnimAsset.monsterPaths(monsterAsset.key,
                    frames: monsterAsset.frames)
                .first,
            width: 22,
            errorBuilder: (_, __, ___) =>
                const Text('👾', style: TextStyle(fontSize: 16)),
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askLeave();
      },
      child: Scaffold(
        backgroundColor: N2.bg,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.2),
              radius: 1.0,
              colors: [Color(0xFFFFF6E8), Color(0xFFF5EEE3)],
              stops: [0, .7],
            ),
          ),
          child: Stack(
            children: [
              // 카드를 고를 때 판만 빼고 전부 어둡게 (판 뒤 바탕까지)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _showCards ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const ColoredBox(color: _dimColor),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          Column(
                            children: [
                              _hpRow(activeChar?.characterName, isHoly,
                                  charEmoji, monsterIcon),
                              Expanded(child: _stage()),
                              _logLine(),
                            ],
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              ignoring: !_showCards,
                              child: AnimatedOpacity(
                                opacity: _showCards ? 1 : 0,
                                duration: const Duration(milliseconds: 220),
                                child: _cards.isEmpty
                                    ? const SizedBox.shrink()
                                    : _cardsOverlay(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _mapArea(isHoly, charEmoji),
                  ],
                ),
              ),
              // 몬스터에게 맞을 때 화면 전체 가장자리가 빨갛게 번쩍
              if (_animConfig != null)
                Positioned.fill(
                    child: IgnorePointer(
                        child: _ScreenFlash(
                            config: _animConfig!, controller: _anim))),
              if (_cutIn)
                Positioned.fill(child: _cutInView(activeChar?.imageKey)),
            ],
          ),
        ),
      ),
    );
  }

  // 위: 내 체력 카드 · 턴 · 몬스터 체력 카드
  Widget _hpRow(
      String? charName, bool isHoly, String charEmoji, Widget? monsterIcon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation:
                    Listenable.merge([_playerShakeCtrl, _playerFlashCtrl]),
                builder: (_, child) => Transform.translate(
                  offset: Offset(_playerShakeAnim.value, 0),
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      Colors.white
                          .withValues(alpha: _playerFlashCtrl.value * 0.4),
                      BlendMode.srcATop,
                    ),
                    child: child,
                  ),
                ),
                child: _HpCard(
                  name: _isPreview ? '나 (홀리)' : '나 (${charName ?? '홀리'})',
                  icon: isHoly
                      ? Image.asset('assets/images/n2/nav_character_face.png',
                          width: 24)
                      : Text(charEmoji, style: const TextStyle(fontSize: 18)),
                  currentHp: _playerHp,
                  maxHp: _battle.playerMaxHp,
                  atk: _battle.playerAtk,
                  def: _battle.playerDef,
                  effects: _effects.where((x) => x.onPlayer).toList(),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 46,
                height: 46,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF4A3220), N2.ink],
                    stops: [0, .6],
                  ),
                  border: Border.all(color: N2.line),
                ),
                child: _turn == 0
                    ? const Center(
                        child: Text('VS',
                            style: TextStyle(
                                color: N2.cream,
                                fontSize: 15,
                                fontWeight: FontWeight.w900)))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('$_turn',
                              style: const TextStyle(
                                  color: N2.cream,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  height: 1)),
                          const Text('턴',
                              style: TextStyle(
                                  color: N2.cream,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2)),
                        ],
                      ),
              ),
            ),
            Expanded(
              child: _HpCard(
                name: _battle.monsterName,
                icon: monsterIcon ??
                    const Text('👾', style: TextStyle(fontSize: 16)),
                currentHp: _monsterHp,
                maxHp: _battle.monsterMaxHp,
                atk: _battle.monsterAtk,
                def: _battle.monsterDef,
                isMonster: true,
                effects: _effects.where((x) => !x.onPlayer).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 몬스터가 다음 턴에 그냥 때리는 양 (공격력 강화 버프 포함, 표시용)
  int get _nextAttack =>
      _battle.monsterAtk +
      _effects
          .where((x) => x.type == 'POWER')
          .fold(0, (sum, x) => sum + x.power);

  Color get _actionColor => switch (_action) {
        'FLIP' => N2.line,
        'BUFF' => N2.orange,
        'POISON' || 'ZONE' => _poisonColor,
        _ => N2.red,
      };

  // 가운데: 몬스터 무대 (크림 상자, 땅, '다음: 공격 N' / 스킬 예고)
  Widget _stage() {
    final danger = _action != null;
    final showTop = !_hitting;
    // 상자(땅·붉은 기운)만 둥글게 자르고, 몬스터·이펙트·숫자는 상자 밖까지 그려짐
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: LayoutBuilder(builder: (_, box) {
        final config = _animConfig;
        // 무대(360×640)에서 몬스터·이펙트가 있는 가운데 약 330만큼이 상자 높이에 다 들어오게
        final k = config == null
            ? 1.0
            : math.min(math.min(box.maxWidth, 460.0) / config.stageWidth,
                box.maxHeight / 330);
        final w = config == null ? box.maxWidth : config.stageWidth * k;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const RadialGradient(
                    center: Alignment(0, -0.3),
                    radius: 0.9,
                    colors: [Color(0xFFFFF8EC), Color(0xFFF6EAD6)],
                    stops: [0, .7],
                  ),
                  border: Border.all(color: const Color(0xFFE3D2B6)),
                ),
                child: Stack(children: [
                  Positioned.fill(
                      child: CustomPaint(painter: _GroundPainter())),
                  if (danger)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            radius: .85,
                            colors: [
                              Colors.transparent,
                              _actionColor.withValues(alpha: .22)
                            ],
                            stops: const [.45, 1],
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            if (config != null && _animFrames != null)
              OverflowBox(
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: SizedBox(
                  width: box.maxWidth +
                      24, // 화면 폭 전체 (크기는 높이 기준 k 그대로, 연출이 옆에서 안 잘림)
                  height: w * config.stageHeight / config.stageWidth,
                  child: BattleAnimStage(
                    config: config,
                    view: config.views[BattleAnimController.idleView]!,
                    frames: _animFrames!,
                    controller: _anim,
                    background: Colors.transparent,
                    edgeFlash: false, // 가장자리 빨간 번쩍임은 화면 전체에 (_ScreenFlash)
                  ),
                ),
              )
            else if (_animLoading)
              const CircularProgressIndicator(color: N2.ink)
            else
              const Text('👾', style: TextStyle(fontSize: 90)),
            if (showTop && _phase != _Phase.finished)
              Positioned(
                top: 12,
                child: AnimatedBuilder(
                  animation: _bobCtrl,
                  builder: (_, child) => Transform.translate(
                      offset:
                          Offset(0, -4 * math.sin(math.pi * _bobCtrl.value)),
                      child: child),
                  child: danger ? _skillChip() : _nextChip(),
                ),
              ),
            if (showTop && danger && _phase != _Phase.finished)
              Positioned(
                  left: 14, right: 14, bottom: 12, child: _dangerBanner()),
            AnimatedBuilder(
                animation: _bigTextCtrl, builder: (_, __) => _bigTextView()),
            // 끝나면 무대 아래에 보상 버튼 (판을 가리지 않게)
            if (_phase == _Phase.finished)
              Positioned(
                left: 24,
                right: 24,
                bottom: 16,
                child: N2Button(
                  label: _battle.isWin ? '🎉 보상 받기' : '💀 결과 확인',
                  kind: _battle.isWin ? N2ButtonKind.orange : N2ButtonKind.dark,
                  height: 56,
                  onPressed: _isConfirming ? null : _confirm,
                  child: _isConfirming
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _battle.isWin ? N2.ink : N2.cream))
                      : null,
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _nextChip() => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8EC),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: N2.line),
          boxShadow: const [
            BoxShadow(color: Color(0x4D5A3A20), offset: Offset(0, 2))
          ],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/n2/icon_sword.png', width: 16, height: 16),
          const SizedBox(width: 4),
          Text('다음: 공격 $_nextAttack',
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: N2.ink)),
        ]),
      );

  Widget _skillChip() {
    final text = switch (_action) {
      'FLIP' => '판 뒤집기 준비',
      'BUFF' => '${BattleEffect.label(_actionEffect)} 준비',
      'POISON' => '독 던지기 준비',
      'ZONE' => '독 장판 준비',
      _ =>
        '스킬 준비 · -${_battle.monsterSkillDamage}${_actionEffect == 'POISON' ? ' + 독' : ''}',
    };
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(_actionColor, Colors.white, .3)!, _actionColor],
          stops: const [0, .55],
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: N2.line),
        boxShadow: const [
          BoxShadow(color: Color(0x4D5A3A20), offset: Offset(0, 2))
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _actionIcon(16),
        const SizedBox(width: 5),
        Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFF6E8))),
      ]),
    );
  }

  Widget _actionIcon(double size) => switch (_action) {
        'FLIP' => Icon(Icons.swap_vert_rounded,
            size: size, color: const Color(0xFFFFF6E8)),
        'BUFF' => Icon(Icons.auto_awesome_rounded,
            size: size, color: const Color(0xFFFFF6E8)),
        'POISON' || 'ZONE' => Icon(Icons.bubble_chart_rounded,
            size: size, color: const Color(0xFFFFF6E8)),
        _ => SvgPicture.string(N2.flameSvg, width: size, height: size),
      };

  Widget _dangerBanner() {
    final text = switch (_action) {
      'FLIP' => '판 뒤집기! 곧 뒷줄로 밀려나요',
      'BUFF' =>
        '${_battle.monsterName}이(가) ${BattleEffect.label(_actionEffect)}을(를) 써요',
      'POISON' => '피할 수 없어요! 회복 카드로 풀 수 있어요',
      'ZONE' => '초록 칸을 피하세요! 독 장판이 깔려요',
      _ => _actionEffect == 'POISON'
          ? '불 칸을 피하세요! 맞으면 독까지 걸려요'
          : '불 칸을 피하세요! 다음 턴에 터져요',
    };
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(_actionColor, Colors.white, .3)!, _actionColor],
          stops: const [0, .55],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: N2.line),
        boxShadow: const [
          BoxShadow(color: Color(0x4D5A3A20), offset: Offset(0, 2))
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _actionIcon(16),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFFFF6E8))),
        ]),
      ),
    );
  }

  Widget _bigTextView() {
    final t = _bigTextCtrl.value;
    if (t == 0 || t == 1) return const SizedBox.shrink();
    final scale = t < .14
        ? .4 + t / .14 * .85
        : t < .26
            ? 1.25 - (t - .14) / .12 * .25
            : 1.0;
    const base = TextStyle(fontSize: 52, fontWeight: FontWeight.w900);
    return Opacity(
      opacity: t > .8 ? (1 - t) / .2 : 1.0,
      child: Transform.scale(
        scale: scale,
        child: Stack(children: [
          Text(_bigText,
              style: base.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 9
                    ..strokeJoin = StrokeJoin.round
                    ..color = Colors.white)),
          Text(_bigText, style: base.copyWith(color: _bigTextColor)),
        ]),
      ),
    );
  }

  // 무대 아래 한 줄: [자동 공격] 메시지
  Widget _logLine() {
    final label = switch (_phase) {
      _Phase.finished => '결과',
      _Phase.picking || _Phase.sending || _Phase.spinning => '카드',
      _ => '자동 공격',
    };
    return Container(
      height: 48,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 24,
            padding: const EdgeInsets.fromLTRB(6, 0, 9, 0),
            decoration: BoxDecoration(
                color: N2.ink, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(
                animation: _bobCtrl,
                builder: (_, child) => Transform.rotate(
                    angle: (_hitting ? .21 : .0) *
                        math.sin(2 * math.pi * _bobCtrl.value * 3),
                    child: child),
                child: Image.asset('assets/images/n2/icon_sword.png',
                    width: 15, height: 15),
              ),
              const SizedBox(width: 3),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: N2.cream)),
            ]),
          ),
          const SizedBox(width: 8),
          Flexible(child: _MessageText(_message)),
        ],
      ),
    );
  }

  // 카드 고르기 창 (시안 03 모양). 아래 맵은 가리지 않아서 불 칸·이동 번호를 보며 고름
  Widget _cardsOverlay() {
    final (pill, title) = _threeAttacks
        ? ('공격 카드 3장 모음 · 필살기!', '카드가 하나로 모여요')
        : _phase == _Phase.spinning
            ? (
                _skillComing(_action, _actionEffect).split('\n').first,
                '카드를 섞는 중…'
              )
            : (
                _skillComing(_action, _actionEffect).split('\n').first,
                '카드 한 장을 골라요'
              );
    return AnimatedBuilder(
      animation: Listenable.merge([_cardInCtrl, _mergeCtrl]),
      builder: (_, __) => LayoutBuilder(builder: (_, box) {
        // 위 알약·제목·아래 안내(약 200)를 빼고 남는 높이에 카드가 들어가게
        final cardW = math
            .min(
                104.0,
                math.min(
                    (box.maxWidth - 84) / 3, (box.maxHeight - 200) / 1.5 - 8))
            .clamp(64.0, 104.0);
        final m = Curves.easeInBack.transform(_mergeCtrl.value);
        return Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: _dimColor)),
            Positioned.fill(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 30,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: _threeAttacks ? N2.orangeGradient : null,
                      color: _threeAttacks ? null : _actionColor,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: N2.line),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x595A3A20), offset: Offset(0, 2))
                      ],
                    ),
                    child: Text(pill,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _threeAttacks
                                ? N2.ink
                                : const Color(0xFFFFF6E8))),
                  ),
                  const SizedBox(height: 10),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.5,
                          color: N2.cream,
                          shadows: [
                            Shadow(
                                color: Color(0x802B1A10), offset: Offset(0, 2))
                          ])),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: BattleCardTile.heightFor(cardW) + 30,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _cards.length; i++)
                          _cardAt(i, cardW, m),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_phase == _Phase.failed)
                    N2Button(
                      label: '다시 연결',
                      kind: N2ButtonKind.orange,
                      height: 48,
                      onPressed: () => _pick(_picked!),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: const Color(0xD92B1A10),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(
                          _threeAttacks
                              ? '필살기가 나가요!'
                              : _phase == _Phase.sending
                                  ? '고른 카드로 움직여요'
                                  : '랜덤으로 나온 3장 중 1장',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: N2.cream)),
                    ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  // 카드 한 장: 날아 들어옴(시안 hhCardIn) → 기울어진 부채꼴 → 공격 3장이면 가운데로 모임
  Widget _cardAt(int i, double cardW, double merge) {
    final n = _cards.length;
    final side = i - (n - 1) / 2; // -1, 0, 1
    final inT = ((_cardInCtrl.value * 1.06 - i * .18) / .7).clamp(0.0, 1.0);
    final e = Curves.easeOutBack.transform(inT);
    final lift = side == 0 ? 0.0 : 14.0;
    final angle = side * 10 * math.pi / 180;
    final spinning = _spinFaces != null && i >= _spinStopped;
    final card = BattleCardTile(
      card: spinning ? _spinFaces![i] : _cards[i],
      index: i,
      battle: _battle,
      row: _cardsFrom.$1,
      col: _cardsFrom.$2,
      width: cardW,
      danger: _danger,
      dangerIsZone: _action == 'ZONE',
      spinning: spinning,
      picked: _picked == i,
      win: _threeAttacks,
      onTap: _phase == _Phase.picking ? () => _pick(i) : null,
    );
    final dimmed = _picked != null && _picked != i && _phase == _Phase.sending;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Opacity(
        opacity: (inT.clamp(0.0, 1.0) *
                (dimmed ? .45 : 1) *
                (merge > .85 ? (1 - merge) / .15 : 1))
            .clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 1 / 800)
            ..translate(-side * (cardW + 10) * merge,
                60 * (1 - e) + lift * (1 - merge) - 20 * merge)
            ..rotateY(math.pi * (1 - e))
            ..rotateZ(angle * (1 - merge))
            ..scale(
                (.7 + .3 * e) * (1 + .12 * merge) * (_picked == i ? 1.08 : 1)),
          child: card,
        ),
      ),
    );
  }

  // 필살기 컷인 (시안 04): 어두워짐 → 기울어진 주황 띠 + 캐릭터가 왼쪽에서, 글씨가 오른쪽에서 → 번쩍
  Widget _cutInView(String? imageKey) {
    return AnimatedBuilder(
      animation: _cutCtrl,
      builder: (_, __) {
        final t = _cutCtrl.value;
        double seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
        // 어두운 배경 hhDim
        final dim = t < .1 ? t / .1 : (t > .85 ? (1 - t) / .15 : 1.0);
        // 띠 세로 크기 hhBand
        final band = t < .12
            ? 1.08 * seg(0, .12)
            : t < .2
                ? 1.08 - .08 * seg(.12, .2)
                : t < .85
                    ? 1.0
                    : 1 - seg(.85, 1);
        // 캐릭터 hhInL, 글씨 hhInR (화면 폭 비율)
        final inL = t < .18
            ? -1.3 + 1.34 * Curves.easeOut.transform(seg(0, .18))
            : t < .26
                ? .04 - .04 * seg(.18, .26)
                : t < .8
                    ? 0.0
                    : .4 * seg(.8, 1);
        final inR = t < .22
            ? 1.3 - 1.34 * Curves.easeOut.transform(seg(0, .22))
            : t < .3
                ? -.04 + .04 * seg(.22, .3)
                : t < .8
                    ? 0.0
                    : -.4 * seg(.8, 1);
        final outFade = t < .8 ? 1.0 : 1 - seg(.8, 1);
        final flash = t < .08
            ? .9 * seg(0, .08)
            : (t < .3 ? .9 * (1 - seg(.08, .3)) : 0.0);
        return IgnorePointer(
          child: LayoutBuilder(builder: (_, box) {
            final w = box.maxWidth;
            final bandH = math.min(250.0, box.maxHeight * .32);
            return Stack(
              children: [
                Positioned.fill(
                    child: ColoredBox(
                        color: Color.fromRGBO(43, 26, 16, .78 * dim))),
                Positioned(
                  left: -40,
                  right: -40,
                  top: box.maxHeight * .3,
                  height: bandH,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..rotateZ(-10 * math.pi / 180)
                      ..scale(1.0, band),
                    child: Container(
                      clipBehavior: Clip.hardEdge,
                      decoration: const BoxDecoration(
                        border: Border.symmetric(
                            horizontal:
                                BorderSide(color: Color(0xFFFFF6E8), width: 4)),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            N2.orangeLight,
                            Color(0xFFF3AC51),
                            Color(0xFFE8873A)
                          ],
                          stops: [0, .45, 1],
                        ),
                      ),
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          // 흐르는 줄 hhLines (0.35초에 480px)
                          Positioned.fill(
                              child: CustomPaint(
                                  painter: _SpeedLines(t * 1500 / 350 * 480))),
                          const Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(-.4, .1),
                                  radius: .8,
                                  colors: [
                                    Color(0xA6FFF6E8),
                                    Color(0x00FFF6E8)
                                  ],
                                  stops: [0, .55],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 74 + inL * w,
                            top: 8,
                            child: Opacity(
                              opacity: outFade,
                              child: Transform.rotate(
                                angle: 10 * math.pi / 180,
                                child: Image.asset(
                                  _cutInImage(imageKey),
                                  height: bandH * 1.2,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 64 - inR * w,
                            top: bandH * .34,
                            child: Opacity(
                              opacity: outFade,
                              child: Transform.rotate(
                                angle: 10 * math.pi / 180,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      height: 26,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                          color: N2.ink,
                                          borderRadius:
                                              BorderRadius.circular(13)),
                                      child: const Text('필살기 발동',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1,
                                              color: N2.orangeLight)),
                                    ),
                                    const SizedBox(height: 6),
                                    _strokeText('$_attackName!', 32),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                    child: ColoredBox(
                        color: Colors.white.withValues(alpha: flash))),
              ],
            );
          }),
        );
      },
    );
  }

  static Widget _strokeText(String text, double size) {
    final base =
        TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.05);
    return Stack(children: [
      Transform.translate(
        offset: const Offset(0, 4),
        child: Text(text,
            style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 6
                  ..strokeJoin = StrokeJoin.round
                  ..color = N2.line)),
      ),
      Text(text,
          style: base.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 6
                ..strokeJoin = StrokeJoin.round
                ..color = N2.line)),
      Text(text, style: base.copyWith(color: const Color(0xFFFFF6E8))),
    ]);
  }

  // 아래: 나무 판 맵 (+ 끝나면 보상 버튼)
  Widget _mapArea(bool isHoly, String emoji) {
    return LayoutBuilder(builder: (_, box) {
      final cols = _battle.cols, rows = _battle.rows;
      final cell = math
          .min(60.0, (box.maxWidth - 24 - BattleMap.widthFor(cols, 0)) / cols)
          .clamp(34.0, 60.0);
      final boardH = rows * (cell + BattleMap.gap) - BattleMap.gap + 32;
      final face = isHoly
          ? Image.asset('assets/images/n2/nav_character_face.png',
              fit: BoxFit.contain)
          : FittedBox(
              child: Padding(
                  padding: const EdgeInsets.all(4), child: Text(emoji)));
      return SizedBox(
        height: boardH * .95 + 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_boomCtrl, _flipCtrl, _hopCtrl]),
              builder: (_, __) => Transform.scale(
                scaleY:
                    math.max(.02, math.cos(math.pi * _flipCtrl.value).abs()),
                child: BattleMap(
                  battle: _battle,
                  row: _row,
                  col: _col,
                  guard: _guard,
                  danger: _danger,
                  cards: _phase == _Phase.picking || _phase == _Phase.failed
                      ? _cards
                      : const [],
                  face: face,
                  cell: cell,
                  hop: _hopCtrl.value,
                  boom: _boomCtrl.isAnimating ? _boomCtrl.value : 0,
                  dodged: _dodged,
                  zone: _zone,
                  dangerIsZone: _action == 'ZONE',
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// 화면 전체 가장자리 번쩍임 (연출 설정의 edgeFlash 값·시간 그대로)
class _ScreenFlash extends StatefulWidget {
  final BattleAnimConfig config;
  final BattleAnimController controller;
  const _ScreenFlash({required this.config, required this.controller});

  @override
  State<_ScreenFlash> createState() => _ScreenFlashState();
}

class _ScreenFlashState extends State<_ScreenFlash>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  (Color, double)? _now;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      final now = widget.controller.edgeFlashNow(widget.config);
      if (now?.$2 != _now?.$2) setState(() => _now = now);
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    if (now == null || now.$2 <= 0) return const SizedBox.shrink();
    // 네 가장자리에서 안쪽으로 짧게 (가운데는 그대로 보임)
    final c = now.$1;
    Widget edge(Alignment from, Alignment to) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: from,
              end: to,
              colors: [c.withValues(alpha: now.$2), c.withValues(alpha: 0)],
            ),
          ),
        );
    const d = 90.0;
    return Stack(children: [
      Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: d,
          child: edge(Alignment.topCenter, Alignment.bottomCenter)),
      Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: d,
          child: edge(Alignment.bottomCenter, Alignment.topCenter)),
      Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: d * .7,
          child: edge(Alignment.centerLeft, Alignment.centerRight)),
      Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          width: d * .7,
          child: edge(Alignment.centerRight, Alignment.centerLeft)),
    ]);
  }
}

/// 무대 땅 (시안 svg: 곡선 땅 + 몬스터 그림자)
class _GroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final y = h * .7;
    final path = Path()
      ..moveTo(0, y)
      ..cubicTo(w * .27, y - h * .06, w * .73, y - h * .06, w, y)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFE9D9BE));
    canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(w * .27, y - h * .06, w * .73, y - h * .06, w, y),
        Paint()
          ..color = const Color(0xFFD9C3A0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w / 2, y + h * .05), width: w * .52, height: h * .1),
        Paint()..color = const Color(0x2E5A3A20));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 컷인 띠 안에 흐르는 세로 줄 (시안 hhLines)
class _SpeedLines extends CustomPainter {
  final double shift;
  _SpeedLines(this.shift);

  @override
  void paint(Canvas canvas, Size size) {
    final strong = Paint()..color = const Color(0x8CFFF6E8);
    final soft = Paint()..color = const Color(0x4DFFF6E8);
    final s = shift % 120;
    for (double x = -s; x < size.width + 120; x += 120) {
      canvas.drawRect(Rect.fromLTWH(x + 22, 0, 4, size.height), strong);
      canvas.drawRect(Rect.fromLTWH(x + 60, 0, 2, size.height), soft);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedLines old) => old.shift != shift;
}

/// 메시지: 숫자 부분만 빨갛게 (시안: 내가 7 데미지를 줬어요)
class _MessageText extends StatelessWidget {
  final String text;
  const _MessageText(this.text);

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Color(0xFF7A5A3A),
        height: 1.35);
    const red = TextStyle(color: N2.red, fontWeight: FontWeight.w800);
    final m = RegExp(r'\d+(?= 데미지)').firstMatch(text);
    if (m == null) {
      return Text(text,
          style: base,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis);
    }
    return Text.rich(
      TextSpan(style: base, children: [
        TextSpan(text: text.substring(0, m.start)),
        TextSpan(text: m.group(0), style: red),
        TextSpan(text: text.substring(m.end)),
      ]),
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

// ── 체력 카드 (시안: 이름 / 큰 숫자 / 막대 / 공격·방어 알약) ──
class _HpCard extends StatelessWidget {
  final String name;
  final Widget icon;
  final int currentHp;
  final int maxHp;
  final int atk;
  final int def;
  final bool isMonster;
  final List<BattleEffect> effects; // 독·버프 (남은 턴)

  const _HpCard({
    required this.name,
    required this.icon,
    required this.currentHp,
    required this.maxHp,
    required this.atk,
    required this.def,
    this.isMonster = false,
    this.effects = const [],
  });

  @override
  Widget build(BuildContext context) {
    final ratio = maxHp <= 0 ? 0.0 : (currentHp / maxHp).clamp(0.0, 1.0);
    final align = isMonster ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final main = isMonster ? MainAxisAlignment.end : MainAxisAlignment.start;

    Widget chip(String img, String value) => Container(
          height: 26,
          padding: const EdgeInsets.fromLTRB(5, 0, 8, 0),
          decoration: BoxDecoration(
              color: const Color(0xFFF5EBDB),
              borderRadius: BorderRadius.circular(13)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset(img, width: 18, height: 18),
            const SizedBox(width: 3),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: N2.ink)),
          ]),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: N2.line),
        boxShadow: const [
          BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Row(
            mainAxisAlignment: main,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: N2.line)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // 숫자가 길면(예: 1200 / 1200) 칸에 맞게 작아짐
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: isMonster ? Alignment.centerRight : Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('$currentHp',
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        letterSpacing: -.5,
                        color: N2.ink)),
                const SizedBox(width: 3),
                Text('/ $maxHp',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9A7A5A))),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 10,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: const Color(0xFFEDE0CB),
                borderRadius: BorderRadius.circular(5)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: ratio),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOut,
              builder: (_, value, __) => Align(
                alignment:
                    isMonster ? Alignment.centerRight : Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isMonster
                            ? const [Color(0xFFF08A7A), N2.red]
                            : const [Color(0xFF8DB858), Color(0xFF5F8A30)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: isMonster ? WrapAlignment.end : WrapAlignment.start,
            spacing: 6,
            runSpacing: 4,
            children: [
              chip('assets/images/n2/icon_sword.png', '$atk'),
              chip('assets/images/n2/icon_leaf_medal.png', '$def'),
              for (final x in effects)
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: x.onPlayer
                        ? const Color(0xFFD5EDC8)
                        : const Color(0xFFFFE3C2),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: N2.line.withValues(alpha: .4)),
                  ),
                  child: Text('${x.icon}${x.left}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: N2.ink)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
