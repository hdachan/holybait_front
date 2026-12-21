// 탐험 구역 (기존 StageModel과 동일하게 매핑)
class PlanetStageModel {
  final int id;
  final String name;
  final String description;
  final int minLevel;
  final int maxLevel;
  final int shoeCoinCost;
  final int requiredSteps;
  final String? imageKey;
  final int sortOrder;
  final String? code; // 1-1 (예전 구역이면 null)
  final bool unlocked; // 앞 스테이지를 이겨서 들어갈 수 있음
  final bool cleared; // 한 번이라도 이김
  final String? monsterName;
  // 이기면 받는 것
  final int expReward;
  final int goldReward;
  final int materialReward;

  String get label => code ?? '구역 $sortOrder';

  PlanetStageModel({
    required this.id,
    required this.name,
    required this.description,
    required this.minLevel,
    required this.maxLevel,
    required this.shoeCoinCost,
    this.requiredSteps = 0,
    this.imageKey,
    required this.sortOrder,
    this.code,
    this.unlocked = true,
    this.cleared = false,
    this.monsterName,
    this.expReward = 0,
    this.goldReward = 0,
    this.materialReward = 0,
  });

  factory PlanetStageModel.fromJson(Map<String, dynamic> json) =>
      PlanetStageModel(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        minLevel: json['minLevel'],
        maxLevel: json['maxLevel'],
        shoeCoinCost: json['shoeCoinCost'],
        requiredSteps: json['requiredSteps'] ?? 0,
        imageKey: json['imageKey'],
        sortOrder: json['sortOrder'] ?? 1,
        code: json['code'],
        unlocked: json['unlocked'] ?? true,
        cleared: json['cleared'] ?? false,
        monsterName: json['monsterName'],
        expReward: json['expReward'] ?? 0,
        goldReward: json['goldReward'] ?? 0,
        materialReward: json['materialReward'] ?? 0,
      );
}

// 행성 모델
class PlanetModel {
  final int id;
  final String name;
  final String? description;
  final String? imageKey;
  final String? theme;
  final List<PlanetStageModel> stages;

  /// 첫 스테이지가 열렸으면 들어갈 수 있음
  bool get unlocked => stages.isEmpty || stages.first.unlocked;
  int get clearedCount => stages.where((s) => s.cleared).length;

  PlanetModel({
    required this.id,
    required this.name,
    this.description,
    this.imageKey,
    this.theme,
    required this.stages,
  });

  factory PlanetModel.fromJson(Map<String, dynamic> json) => PlanetModel(
    id: json['id'],
    name: json['name'],
    description: json['description'],
    imageKey: json['imageKey'],
    theme: json['theme'],
    stages: (json['stages'] as List? ?? [])
        .map((e) => PlanetStageModel.fromJson(e))
        .toList(),
  );
}