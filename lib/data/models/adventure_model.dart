// 스테이지 모델
class StageModel {
  final int id;
  final String name;
  final String description;
  final int minLevel;
  final int maxLevel;
  final int shoeCoinCost;
  final String? imageKey;

  StageModel({
    required this.id, required this.name, required this.description,
    required this.minLevel, required this.maxLevel,
    required this.shoeCoinCost, this.imageKey,
  });

  factory StageModel.fromJson(Map<String, dynamic> json) => StageModel(
    id: json['id'], name: json['name'], description: json['description'] ?? '',
    minLevel: json['minLevel'], maxLevel: json['maxLevel'],
    shoeCoinCost: json['shoeCoinCost'], imageKey: json['imageKey'],
  );
}

// 캐릭터 스탯 (유저별 인스턴스)
class CharacterStatModel {
  final int statId;
  final int characterId;
  final String characterName;
  final String? imageKey;
  final bool isActive;
  final int level;
  final int exp;
  final int requiredExp;
  final int atk;
  final int def;
  final int hp;
  final int maxHp;
  final double? doubleAttackChance; // 더블어택 확률 (0.1 = 10%), 예전 서버면 null

  // 세부 스탯용 (예전 서버면 null → 화면에서 '-')
  final int? baseAtk;
  final int? baseDef;
  final int? baseHp;
  final List<int>? growth; // {atkMin, atkMax, defMin, defMax, hpMin, hpMax}
  final int? maxLevel;

  CharacterStatModel({
    required this.statId, required this.characterId,
    required this.characterName, this.imageKey,
    required this.isActive, required this.level,
    required this.exp, required this.requiredExp,
    required this.atk, required this.def,
    required this.hp, required this.maxHp,
    this.doubleAttackChance,
    this.baseAtk, this.baseDef, this.baseHp, this.growth, this.maxLevel,
  });

  double get expProgress => (exp / requiredExp).clamp(0.0, 1.0);

  bool get hasGrowthInfo =>
      baseAtk != null && baseDef != null && baseHp != null &&
      growth != null && growth!.length == 6 && maxLevel != null;
  factory CharacterStatModel.fromJson(Map<String, dynamic> json) =>
      CharacterStatModel(
        statId: json['statId'],
        characterId: json['characterId'],
        characterName: json['characterName'],
        imageKey: json['imageKey'],
        isActive: json['isActive'] ?? false,
        level: json['level'],
        exp: json['exp'],
        requiredExp: json['requiredExp'],
        atk: json['atk'],
        def: json['def'],
        hp: json['hp'],
        maxHp: json['maxHp'],
        doubleAttackChance: (json['doubleAttackChance'] as num?)?.toDouble(),
        baseAtk: json['baseAtk'],
        baseDef: json['baseDef'],
        baseHp: json['baseHp'],
        growth: (json['growth'] as List?)?.map((e) => (e as num).toInt()).toList(),
        maxLevel: json['maxLevel'],
      );
}

// 배틀 턴 로그
class TurnLog {
  final int turn;
  final String actor;
  final int damage;
  final bool isDoubleAttack;
  final int playerHpAfter;
  final int monsterHpAfter;

  TurnLog({
    required this.turn, required this.actor, required this.damage,
    required this.isDoubleAttack, required this.playerHpAfter,
    required this.monsterHpAfter,
  });

  bool get isPlayer => actor == 'PLAYER';

  factory TurnLog.fromJson(Map<String, dynamic> json) => TurnLog(
    turn: json['turn'], actor: json['actor'], damage: json['damage'],
    isDoubleAttack: json['isDoubleAttack'] ?? false,
    playerHpAfter: json['playerHpAfter'],
    monsterHpAfter: json['monsterHpAfter'],
  );
}

// 배틀 시작 응답
class BattleStartResult {
  final int battleId;
  final String result;
  final String monsterName;
  final int monsterLevel;
  final int monsterHp;
  final int monsterAtk;
  final int monsterDef;
  final String? monsterImageKey;
  final String? monsterAttackEffect; // 몬스터 공격 이펙트 이름 (null = 앱 기본 발톱 3줄)
  final String? playerAttackEffect; // 내 공격 이펙트 = 가방에서 착용한 것 (null = 앱 기본 불꽃 베기)
  final int playerMaxHp;
  final int playerAtk;
  final int playerDef;
  final List<TurnLog> logs;

  BattleStartResult({
    required this.battleId, required this.result,
    required this.monsterName, required this.monsterLevel,
    required this.monsterHp, required this.monsterAtk,
    required this.monsterDef, this.monsterImageKey, this.monsterAttackEffect,
    this.playerAttackEffect,
    required this.playerMaxHp, required this.playerAtk,
    required this.playerDef, required this.logs,
  });

  bool get isWin => result == 'WIN';

  factory BattleStartResult.fromJson(Map<String, dynamic> json) =>
      BattleStartResult(
        battleId: json['battleId'], result: json['result'],
        monsterName: json['monsterName'], monsterLevel: json['monsterLevel'],
        monsterHp: json['monsterHp'], monsterAtk: json['monsterAtk'],
        monsterDef: json['monsterDef'], monsterImageKey: json['monsterImageKey'],
        monsterAttackEffect: json['monsterAttackEffect'],
        playerAttackEffect: json['playerAttackEffect'],
        playerMaxHp: json['playerMaxHp'], playerAtk: json['playerAtk'],
        playerDef: json['playerDef'],
        logs: (json['logs'] as List).map((e) => TurnLog.fromJson(e)).toList(),
      );
}

// 보상 확인 응답
class BattleConfirmResult {
  final String result;
  final int expGained;
  final int goldGained;
  final int levelsGained;
  final int newLevel;
  final int newExp;
  final int requiredExp;
  final int newAtk;
  final int newDef;
  final int newMaxHp;
  // 레벨업 전 값 (예전 서버면 null → 팝업에 +얼마 없이 새 값만)
  final int? prevLevel;
  final int? prevAtk;
  final int? prevDef;
  final int? prevMaxHp;
  final String? droppedCharacterName;
  final String? droppedCharacterImageKey;

  BattleConfirmResult({
    required this.result, required this.expGained, required this.goldGained,
    required this.levelsGained, required this.newLevel, required this.newExp,
    required this.requiredExp, required this.newAtk, required this.newDef,
    required this.newMaxHp,
    this.prevLevel, this.prevAtk, this.prevDef, this.prevMaxHp,
    this.droppedCharacterName,
    this.droppedCharacterImageKey,
  });

  bool get isWin => result == 'WIN';
  bool get hasDroppedCharacter => droppedCharacterName != null;

  factory BattleConfirmResult.fromJson(Map<String, dynamic> json) =>
      BattleConfirmResult(
        result: json['result'], expGained: json['expGained'] ?? 0,
        goldGained: json['goldGained'] ?? 0,
        levelsGained: json['levelsGained'] ?? 0,
        newLevel: json['newLevel'], newExp: json['newExp'],
        requiredExp: json['requiredExp'], newAtk: json['newAtk'],
        newDef: json['newDef'], newMaxHp: json['newMaxHp'],
        prevLevel: json['prevLevel'], prevAtk: json['prevAtk'],
        prevDef: json['prevDef'], prevMaxHp: json['prevMaxHp'],
        droppedCharacterName: json['droppedCharacterName'],
        droppedCharacterImageKey: json['droppedCharacterImageKey'],
      );
}

// 슬롯 확장 응답
class SlotExpandModel {
  final int slotCount;      // 확장 후 슬롯 수
  final int remainingGold;  // 남은 골드
  final int nextSlotCost;   // 다음 슬롯 비용 (-1이면 최대)

  SlotExpandModel({
    required this.slotCount,
    required this.remainingGold,
    required this.nextSlotCost,
  });

  bool get isMaxSlot => nextSlotCost == -1;

  factory SlotExpandModel.fromJson(Map<String, dynamic> json) =>
      SlotExpandModel(
        slotCount: json['slotCount'] ?? 4,
        remainingGold: json['remainingGold'] ?? 0,
        nextSlotCost: json['nextSlotCost'] ?? -1,
      );
}

// 가격 정보 (GET /shop/prices) — 서버 가격이 바뀌면 앱 업데이트 없이 반영
class ShopPricesModel {
  final int gachaCost;        // 뽑기 1회 비용
  final List<int> slotCosts;  // 슬롯 확장 가격표 (인덱스 = 현재 슬롯 수)

  ShopPricesModel({required this.gachaCost, required this.slotCosts});

  factory ShopPricesModel.fromJson(Map<String, dynamic> json) =>
      ShopPricesModel(
        gachaCost: json['gachaCost'],
        slotCosts: (json['slotCosts'] as List).map((e) => e as int).toList(),
      );
}