// 새 배틀 (3×3 맵 · 룰렛 카드) — 서버 battle/BattleState, BattleResponse 와 같은 모양
// 계산은 모두 서버가 하고, 앱은 events 를 순서대로 보여 준 뒤 카드만 고름

enum BattleCardType { move, attack, doubleAttack, shield, heal }

class BattleCard {
  final BattleCardType type;
  final int? row; // 이동 카드일 때 도착 칸
  final int? col;
  const BattleCard(this.type, {this.row, this.col});

  bool get isAttack =>
      type == BattleCardType.attack || type == BattleCardType.doubleAttack;

  factory BattleCard.fromJson(Map<String, dynamic> j) => BattleCard(
        switch (j['type']) {
          'MOVE' => BattleCardType.move,
          'DOUBLE' => BattleCardType.doubleAttack,
          'SHIELD' => BattleCardType.shield,
          'HEAL' => BattleCardType.heal,
          _ => BattleCardType.attack,
        },
        row: j['row'],
        col: j['col'],
      );
}

/// 맵의 칸 하나 (줄 0 = 앞줄)
typedef BattleCell = (int row, int col);

List<BattleCell> _cells(dynamic v) => ((v as List?) ?? const [])
    .map((e) => ((e as List)[0] as int, e[1] as int))
    .toList();

List<BattleCard> _cards(dynamic v) => ((v as List?) ?? const [])
    .map((e) => BattleCard.fromJson(e as Map<String, dynamic>))
    .toList();

/// 걸려 있는 효과 하나 (POISON = 홀리 독 / THORNS 가시갑옷 · ARMOR 단단해지기 · POWER 공격력 강화 = 몬스터)
class BattleEffect {
  final String type;
  final int power;
  final int left; // 남은 턴
  const BattleEffect(this.type, this.power, this.left);

  bool get onPlayer => type == 'POISON';

  String get icon => switch (type) {
        'POISON' => '🟢',
        'THORNS' => '🌵',
        'ARMOR' => '🛡',
        'POWER' => '⚔',
        _ => '✨',
      };

  static String label(String? type) => switch (type) {
        'POISON' => '독',
        'THORNS' => '가시갑옷',
        'ARMOR' => '단단해지기',
        'POWER' => '공격력 강화',
        _ => '버프',
      };
}

List<BattleEffect> _effects(dynamic v) => ((v as List?) ?? const [])
    .map((e) => BattleEffect(e['type'] ?? '', e['power'] ?? 0, e['left'] ?? 0))
    .toList();

/// 장면 하나. 체력·자리는 그 장면이 끝난 뒤 값
class BattleEvent {
  /// PLAYER_HIT / MONSTER_HIT / ROULETTE / HOLY_SKILL / MOVE / SHIELD / HEAL / SKILL / FLIP
  /// + BUFF / POISONED / POISON_TICK / THORNS / ZONE (2026-12-24)
  final String type;
  final int turn;
  final int damage;
  final int blocked;
  final bool dodged;
  final int playerHp;
  final int monsterHp;
  final int row;
  final int col;
  final bool guard;
  final String? action; // ROULETTE: 예고된 스킬
  final List<BattleCell> dangerCells;
  final List<BattleCard> cards;
  final String? effect; // ROULETTE·BUFF·POISONED
  final bool cured; // HEAL: 독도 풀림
  final List<BattleEffect> effects; // 이 장면 뒤 걸려 있는 효과
  final List<BattleCell> zoneCells; // 이 장면 뒤 남아 있는 독 장판

  const BattleEvent({
    required this.type,
    required this.turn,
    this.damage = 0,
    this.blocked = 0,
    this.dodged = false,
    required this.playerHp,
    required this.monsterHp,
    required this.row,
    required this.col,
    this.guard = false,
    this.action,
    this.dangerCells = const [],
    this.cards = const [],
    this.effect,
    this.cured = false,
    this.effects = const [],
    this.zoneCells = const [],
  });

  factory BattleEvent.fromJson(Map<String, dynamic> j) => BattleEvent(
        type: j['type'],
        turn: j['turn'] ?? 0,
        damage: j['damage'] ?? 0,
        blocked: j['blocked'] ?? 0,
        dodged: j['dodged'] ?? false,
        playerHp: j['playerHp'],
        monsterHp: j['monsterHp'],
        row: j['row'],
        col: j['col'],
        guard: j['guard'] ?? false,
        action: j['action'],
        dangerCells: _cells(j['dangerCells']),
        cards: _cards(j['cards']),
        effect: j['effect'],
        cured: j['cured'] ?? false,
        effects: _effects(j['effects']),
        zoneCells: _cells(j['zoneCells']),
      );
}

/// 배틀 시작 · 카드 고르기 · 이어하기 공통 응답
class BattleModel {
  final int battleId;
  final String status; // PICK(카드 고르기) / WIN / LOSE
  final String monsterName;
  final int monsterLevel;
  final int monsterMaxHp;
  final int monsterAtk;
  final int monsterDef;
  final int monsterSkillDamage;
  final String? monsterImageKey;
  final String? monsterAttackEffect; // null = 앱 기본 발톱 3줄
  final String? playerAttackEffect; // null = 앱 기본 불꽃 베기
  final int playerMaxHp;
  final int playerAtk;
  final int playerDef;
  final int rows;
  final int cols;

  // 지금 상태 (events 를 다 보여 준 뒤 값)
  final int turn;
  final int row;
  final int col;
  final int playerHp;
  final int monsterHp;
  final bool guard;
  final String? action;
  final List<BattleCell> dangerCells;
  final List<BattleCard> cards;
  final String? actionEffect; // 예고된 스킬의 효과
  final int actionPower;
  final List<BattleEffect> effects;
  final List<BattleCell> zoneCells;

  final List<BattleEvent> events;

  const BattleModel({
    required this.battleId,
    required this.status,
    required this.monsterName,
    required this.monsterLevel,
    required this.monsterMaxHp,
    required this.monsterAtk,
    required this.monsterDef,
    required this.monsterSkillDamage,
    this.monsterImageKey,
    this.monsterAttackEffect,
    this.playerAttackEffect,
    required this.playerMaxHp,
    required this.playerAtk,
    required this.playerDef,
    this.rows = 3,
    this.cols = 3,
    required this.turn,
    required this.row,
    required this.col,
    required this.playerHp,
    required this.monsterHp,
    this.guard = false,
    this.action,
    this.dangerCells = const [],
    this.cards = const [],
    this.actionEffect,
    this.actionPower = 0,
    this.effects = const [],
    this.zoneCells = const [],
    this.events = const [],
  });

  bool get isWin => status == 'WIN';
  bool get isFinished => status != 'PICK';

  factory BattleModel.fromJson(Map<String, dynamic> j) => BattleModel(
        battleId: j['battleId'],
        status: j['status'],
        monsterName: j['monsterName'],
        monsterLevel: j['monsterLevel'],
        monsterMaxHp: j['monsterMaxHp'],
        monsterAtk: j['monsterAtk'],
        monsterDef: j['monsterDef'],
        monsterSkillDamage: j['monsterSkillDamage'],
        monsterImageKey: j['monsterImageKey'],
        monsterAttackEffect: j['monsterAttackEffect'],
        playerAttackEffect: j['playerAttackEffect'],
        playerMaxHp: j['playerMaxHp'],
        playerAtk: j['playerAtk'],
        playerDef: j['playerDef'],
        rows: j['rows'],
        cols: j['cols'],
        turn: j['turn'],
        row: j['row'],
        col: j['col'],
        playerHp: j['playerHp'],
        monsterHp: j['monsterHp'],
        guard: j['guard'] ?? false,
        action: j['action'],
        dangerCells: _cells(j['dangerCells']),
        cards: _cards(j['cards']),
        actionEffect: j['actionEffect'],
        actionPower: j['actionPower'] ?? 0,
        effects: _effects(j['effects']),
        zoneCells: _cells(j['zoneCells']),
        events: ((j['events'] as List?) ?? const [])
            .map((e) => BattleEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
