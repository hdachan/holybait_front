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
  /// 레벨업마다 오른 양 [레벨, 공격, 방어, 체력] (다시 돌리기). 예전 규칙으로 오른 레벨은 없음
  final List<List<int>> gains;
  /// 전직한 캐릭터면 전직 전 캐릭터 번호, 아니면 null
  final int? baseCharacterId;

  CharacterStatModel({
    required this.statId, required this.characterId,
    required this.characterName, this.imageKey,
    required this.isActive, required this.level,
    required this.exp, required this.requiredExp,
    required this.atk, required this.def,
    required this.hp, required this.maxHp,
    this.doubleAttackChance,
    this.baseAtk, this.baseDef, this.baseHp, this.growth, this.maxLevel,
    this.gains = const [],
    this.baseCharacterId,
  });

  bool get isEvolved => baseCharacterId != null;

  CharacterStatModel withActive(bool active) => CharacterStatModel(
        statId: statId, characterId: characterId,
        characterName: characterName, imageKey: imageKey,
        isActive: active, level: level, exp: exp, requiredExp: requiredExp,
        atk: atk, def: def, hp: hp, maxHp: maxHp,
        doubleAttackChance: doubleAttackChance,
        baseAtk: baseAtk, baseDef: baseDef, baseHp: baseHp,
        growth: growth, maxLevel: maxLevel, gains: gains,
        baseCharacterId: baseCharacterId,
      );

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
        gains: ((json['gains'] as List?) ?? const [])
            .map((e) => (e as List).map((n) => n as int).toList())
            .toList(),
        baseCharacterId: json['baseCharacterId'],
      );
}

// 전직 창 (서버 GET /adventures/character/{statId}/evolutions)
class EvolutionInfo {
  final int minLevel;
  final int cost; // 이번 전직에 필요한 조각
  final bool firstDone; // 첫 전직을 했는지 (했으면 흔한 재료를 조각으로 바꿀 수 있음)
  final int common; // 가진 흔한 재료
  final int exchangeCost; // 흔한 재료 몇 개 = 조각 1개
  final List<EvolutionOption> options;

  const EvolutionInfo({
    required this.minLevel, required this.cost, required this.firstDone,
    required this.common, required this.exchangeCost, required this.options,
  });

  factory EvolutionInfo.fromJson(Map<String, dynamic> json) => EvolutionInfo(
        minLevel: json['minLevel'],
        cost: json['cost'],
        firstDone: json['firstDone'] == true,
        common: json['common'] ?? 0,
        exchangeCost: json['exchangeCost'] ?? 10,
        options: ((json['options'] as List?) ?? const [])
            .map((e) => EvolutionOption.fromJson(e))
            .toList(),
      );
}

class EvolutionOption {
  final int characterId;
  final String name;
  final String? description;
  final String? imageKey;
  final int skillDamage;
  final int maxLevel;
  final int pieceId;
  final String pieceName;
  final int pieceOwned;

  const EvolutionOption({
    required this.characterId, required this.name, this.description, this.imageKey,
    required this.skillDamage, required this.maxLevel,
    required this.pieceId, required this.pieceName, required this.pieceOwned,
  });

  factory EvolutionOption.fromJson(Map<String, dynamic> json) => EvolutionOption(
        characterId: json['characterId'],
        name: json['name'],
        description: json['description'],
        imageKey: json['imageKey'],
        skillDamage: json['skillDamage'] ?? 45,
        maxLevel: json['maxLevel'] ?? 20,
        pieceId: json['pieceId'],
        pieceName: json['pieceName'],
        pieceOwned: json['pieceOwned'] ?? 0,
      );
}

// 다시 돌리기 결과: level 레벨업 때 오른 양이 before → after
class RerollResult {
  final int level;
  final int before;
  final int after;
  const RerollResult({required this.level, required this.before, required this.after});

  factory RerollResult.fromJson(Map<String, dynamic> json) => RerollResult(
      level: json['level'], before: json['before'], after: json['after']);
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
  final int materialGained; // 흔한 재료 (졌을 때도 조금)
  final String? openedStage; // 새로 열린 스테이지 (예: 1-2)
  final String? pieceGained; // 나온 조각 이름 (없으면 null)

  BattleConfirmResult({
    required this.result, required this.expGained, required this.goldGained,
    required this.levelsGained, required this.newLevel, required this.newExp,
    required this.requiredExp, required this.newAtk, required this.newDef,
    required this.newMaxHp,
    this.prevLevel, this.prevAtk, this.prevDef, this.prevMaxHp,
    this.droppedCharacterName,
    this.droppedCharacterImageKey,
    this.materialGained = 0,
    this.openedStage,
    this.pieceGained,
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
        materialGained: json['materialGained'] ?? 0,
        openedStage: json['openedStage'],
        pieceGained: json['pieceGained'],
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

  final int extraSlotCost; // 11칸부터 한 칸 가격 (-1 = 예전 서버, 더 못 엶)

  ShopPricesModel(
      {required this.gachaCost, required this.slotCosts, this.extraSlotCost = -1});

  factory ShopPricesModel.fromJson(Map<String, dynamic> json) =>
      ShopPricesModel(
        gachaCost: json['gachaCost'],
        slotCosts: (json['slotCosts'] as List).map((e) => e as int).toList(),
        extraSlotCost: json['extraSlotCost'] ?? -1,
      );
}