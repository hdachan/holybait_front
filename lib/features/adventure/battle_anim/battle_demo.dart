import '../../../data/models/battle_model.dart';

/// 개발용 모의 배틀 (서버 없이 배틀 화면 연출 확인)
/// 진짜 규칙은 서버 BattleEngine 에 있음. 여기는 정해 둔 순서로 스킬·카드를 보여 주기만 함
class BattleDemo {
  BattleDemo({
    required this.monsterName,
    this.monsterImageKey,
    this.monsterAttackEffect,
    this.playerAttackEffect,
  });

  final String monsterName;
  final String? monsterImageKey;
  final String? monsterAttackEffect;
  final String? playerAttackEffect;

  static const _atk = 15, _def = 5, _maxHp = 200; // 여러 장면을 보려고 넉넉하게
  static const _mAtk = 9, _mDef = 8, _mSkill = 30, _mMaxHp = 150;

  static const _a = BattleCard(BattleCardType.attack);
  static const _x2 = BattleCard(BattleCardType.doubleAttack);
  static const _shield = BattleCard(BattleCardType.shield);
  static const _heal = BattleCard(BattleCardType.heal);

  int _round = 0, _turn = 0, _row = 2, _col = 1, _hp = _maxHp, _mHp = _mMaxHp;
  bool _guard = false;
  String? _action;
  List<BattleCell> _danger = const [];
  List<BattleCard> _cards = const [];
  String _status = 'PICK';
  final List<BattleEvent> _events = [];

  BattleModel start() {
    _advance();
    return _model();
  }

  BattleModel pick(int index) {
    _events.clear();
    final card = _cards[index];
    var hits = 0;
    switch (card.type) {
      case BattleCardType.move:
        _row = card.row!;
        _col = card.col!;
        _add('MOVE');
      case BattleCardType.shield:
        _guard = true;
        _add('SHIELD');
      case BattleCardType.heal:
        final v = (_maxHp - _hp).clamp(0, 30);
        _hp += v;
        _add('HEAL', damage: v);
      case BattleCardType.attack:
        hits = 1;
      case BattleCardType.doubleAttack:
        hits = 2;
    }
    for (var i = 0; i < hits && _mHp > 0; i++) {
      _playerHit();
    }
    if (_status == 'PICK') _skill();
    if (_status == 'PICK') _advance();
    return _model();
  }

  void _advance() {
    while (_status == 'PICK') {
      _action = null;
      _danger = const [];
      _cards = const [];
      for (var i = 0; i < 2; i++) {
        _turn++;
        _playerHit();
        if (_status != 'PICK') return;
        _hurt('MONSTER_HIT', _mAtk);
        if (_status != 'PICK') return;
      }
      _turn++;
      _prepare();
      _events.add(BattleEvent(
          type: 'ROULETTE',
          turn: _turn,
          playerHp: _hp,
          monsterHp: _mHp,
          row: _row,
          col: _col,
          guard: _guard,
          action: _action,
          dangerCells: _danger,
          cards: _cards));
      if (!_cards.every((c) => c.isAttack)) return;
      _damageMonster(45);
      _add('HOLY_SKILL', damage: 45);
      if (_status == 'PICK') _skill();
    }
  }

  // 순서: 십자 → 모서리 → 공격 3장 → 판 뒤집기 → 다시
  void _prepare() {
    final n = _round++ % 4;
    _action = const ['CROSS_PLAYER', 'CORNERS', 'CROSS_CENTER', 'FLIP'][n];
    _danger = [
      for (var r = 0; r < 3; r++)
        for (var c = 0; c < 3; c++)
          if (switch (n) {
            0 => r == _row || c == _col,
            1 => r != 1 && c != 1,
            2 => r == 1 || c == 1,
            _ => false,
          })
            (r, c)
    ];
    BattleCard move(int dr, int dc) {
      final r = (_row + dr).clamp(0, 2), c = (_col + dc).clamp(0, 2);
      return r == _row && c == _col
          ? BattleCard(BattleCardType.move, row: _row, col: c == 0 ? 1 : c - 1)
          : BattleCard(BattleCardType.move, row: r, col: c);
    }

    _cards = switch (n) {
      0 => [move(-1, -1), _shield, _a],
      1 => [move(-1, 0), _heal, move(0, 1)],
      2 => const [_a, _x2, _a],
      _ => [_x2, _shield, _heal],
    };
  }

  void _playerHit() {
    final damage = _atk - (_mDef * _row / 2).round();
    _damageMonster(damage);
    _add('PLAYER_HIT', damage: damage);
  }

  void _damageMonster(int damage) {
    _mHp = (_mHp - damage).clamp(0, _mMaxHp);
    if (_mHp == 0) _status = 'WIN';
  }

  void _skill() {
    if (_action == 'FLIP') {
      _row = 2;
      _add('FLIP');
    } else if (_danger.contains((_row, _col))) {
      _hurt('SKILL', _mSkill);
    } else {
      _add('SKILL', dodged: true);
    }
  }

  void _hurt(String type, int power) {
    final damage = power - (_guard ? _def : 0);
    _guard = false;
    _hp = (_hp - damage).clamp(0, _maxHp);
    if (_hp == 0) _status = 'LOSE';
    _add(type, damage: damage, blocked: power - damage);
  }

  void _add(String type, {int damage = 0, int blocked = 0, bool dodged = false}) =>
      _events.add(BattleEvent(
          type: type,
          turn: _turn,
          damage: damage,
          blocked: blocked,
          dodged: dodged,
          playerHp: _hp,
          monsterHp: _mHp,
          row: _row,
          col: _col,
          guard: _guard));

  BattleModel _model() => BattleModel(
        battleId: -1,
        status: _status,
        monsterName: monsterName,
        monsterLevel: 1,
        monsterMaxHp: _mMaxHp,
        monsterAtk: _mAtk,
        monsterDef: _mDef,
        monsterSkillDamage: _mSkill,
        monsterImageKey: monsterImageKey,
        monsterAttackEffect: monsterAttackEffect,
        playerAttackEffect: playerAttackEffect,
        playerMaxHp: _maxHp,
        playerAtk: _atk,
        playerDef: _def,
        turn: _turn,
        row: _row,
        col: _col,
        playerHp: _hp,
        monsterHp: _mHp,
        guard: _guard,
        action: _action,
        dangerCells: _danger,
        cards: _cards,
        events: List.of(_events),
      );
}
