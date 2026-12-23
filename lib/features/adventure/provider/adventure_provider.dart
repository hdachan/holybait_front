import 'package:flutter/material.dart';
import '../../../core/analytics/analytics.dart';
import '../../../data/models/adventure_model.dart';
import '../../../data/models/battle_model.dart';
import '../../../data/repositories/adventure_repository.dart';
import '../../../core/error/server_error.dart';

class AdventureProvider extends ChangeNotifier {
  final _repository = AdventureRepository();

  List<StageModel> stages = [];
  List<CharacterStatModel> myCharacters = [];
  CharacterStatModel? activeCharacter;
  BattleModel? currentBattle;
  BattleModel? pendingBattle;
  BattleConfirmResult? confirmResult;
  int slotCount = 4; // 기본 슬롯 수

  // 가격 — 서버(GET /shop/prices) 값으로 덮어씀. 불러오기 실패 시 아래 기본값 사용
  int gachaCost = 1400;
  List<int> slotCosts = const [0, 0, 0, 0, 500, 1000, 1500, 2500, 3500, 5000];

  // 다음 슬롯 확장 비용 (-1이면 최대)
  int extraSlotCost = -1; // 11칸부터 한 칸 가격 (서버가 알려 줌, -1 = 더 못 엶)

  int get nextSlotCost =>
      slotCount < slotCosts.length ? slotCosts[slotCount] : extraSlotCost;

  bool isLoading = false;
  bool isCheckingPending = false;
  String? error;

  // 로그아웃 시 이전 계정 정보 비우기
  void reset() {
    stages = [];
    myCharacters = [];
    activeCharacter = null;
    currentBattle = null;
    pendingBattle = null;
    confirmResult = null;
    slotCount = 4;
    isLoading = false;
    isCheckingPending = false;
    error = null;
    notifyListeners();
  }

  Future<void> loadStages() async {
    isLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.getStages(),
        _repository.getMyCharacters(),
        _repository.getSlotCount(),
      ]);
      stages = results[0] as List<StageModel>;
      myCharacters = results[1] as List<CharacterStatModel>;
      slotCount = results[2] as int;
      activeCharacter = myCharacters.where((c) => c.isActive).firstOrNull
          ?? (myCharacters.isNotEmpty ? myCharacters.first : null);
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
    await _loadPrices();
  }

  // 가격은 실패해도 화면은 그대로 (기본값 사용)
  Future<void> _loadPrices() async {
    try {
      final prices = await _repository.getPrices();
      gachaCost = prices.gachaCost;
      slotCosts = prices.slotCosts;
      extraSlotCost = prices.extraSlotCost;
      notifyListeners();
    } catch (_) {}
  }

  // 미수령 배틀 체크
  Future<BattleModel?> checkPendingBattle() async {
    isCheckingPending = true;
    notifyListeners();
    try {
      pendingBattle = await _repository.getPendingBattle();
      return pendingBattle;
    } catch (_) {
      return null;
    } finally {
      isCheckingPending = false;
      notifyListeners();
    }
  }

  // 배틀 포기
  Future<void> abandonBattle(int battleId) async {
    try {
      await _repository.abandonBattle(battleId);
      pendingBattle = null;
      notifyListeners();
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  // 캐릭터 착용 — 성공하면 true
  Future<bool> selectCharacter(int statId) async {
    try {
      final updated = await _repository.selectCharacter(statId);
      myCharacters =
          myCharacters.map((c) => c.withActive(c.statId == statId)).toList();
      activeCharacter = updated;
      notifyListeners();
      return true;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  int? _battleStageId; // 통계용: 이 앱에서 시작한 배틀의 스테이지

  Future<BattleModel?> startBattle(int stageId) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      currentBattle = await _repository.startBattle(stageId);
      Analytics.battleStart(stageId);
      _battleStageId = stageId;
      return currentBattle;
    } catch (e) {
      // 서버 사유("신발코인이 부족합니다." 등). 없으면 화면의 기본 문구
      error = serverErrorMessage(e);
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // 룰렛 카드 고르기 — 실패하면 null (배틀 화면이 "다시 연결"로 다시 보냄)
  Future<BattleModel?> pickCard(int battleId, int turn, int card) async {
    try {
      return await _repository.pickCard(battleId, turn, card);
    } catch (_) {
      return null;
    }
  }

  Future<BattleConfirmResult?> confirmRewards() async {
    if (currentBattle == null) return null;
    isLoading = true;
    notifyListeners();
    try {
      confirmResult =
      await _repository.confirmRewards(currentBattle!.battleId);
      Analytics.battleEnd(confirmResult!.isWin, _battleStageId ?? 0); // 이어하기 배틀이면 0
      await loadStages();
      return confirmResult;
    } catch (e) {
      error = e.toString();
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // 다시 돌리기 (stat: ATK / DEF / HP) — 실패하면 null, 사유는 error
  Future<RerollResult?> reroll(int statId, int materialId, String stat) async {
    try {
      final result = await _repository.reroll(statId, materialId, stat);
      await loadStages(); // 재료로 쓴 캐릭터가 사라진 목록으로
      return result;
    } catch (e) {
      error = serverErrorMessage(e);
      return null;
    }
  }

  // 전직 창에 보여 줄 것 — 실패하면 null, 사유는 error
  Future<EvolutionInfo?> getEvolutions(int statId) async {
    try {
      return await _repository.getEvolutions(statId);
    } catch (e) {
      error = serverErrorMessage(e);
      return null;
    }
  }

  // 전직 — 성공하면 새 캐릭터
  Future<CharacterStatModel?> evolve(int statId, int characterId) async {
    try {
      final result = await _repository.evolve(statId, characterId);
      Analytics.evolve();
      await loadStages();
      return result;
    } catch (e) {
      error = serverErrorMessage(e);
      return null;
    }
  }

  // 흔한 재료를 조각으로 바꾸기
  Future<bool> exchangePiece(int pieceId, int count) async {
    try {
      await _repository.exchangePiece(pieceId, count);
      return true;
    } catch (e) {
      error = serverErrorMessage(e);
      return false;
    }
  }

  // 슬롯 확장
  Future<SlotExpandModel?> expandSlot() async {
    try {
      final result = await _repository.expandSlot();
      slotCount = result.slotCount;
      notifyListeners();
      return result;
    } catch (e) {
      // 서버 사유("골드가 부족합니다." 등) — 캐릭터 화면이 이 문구로 안내
      error = serverErrorMessage(e) ?? e.toString();
      notifyListeners();
      return null;
    }
  }

  void clearBattle() {
    currentBattle = null;
    confirmResult = null;
    pendingBattle = null;
    notifyListeners();
  }
}