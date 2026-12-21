import '../datasources/adventure_remote_ds.dart';
import '../models/adventure_model.dart';
import '../models/battle_model.dart';

class AdventureRepository {
  final _remote = AdventureRemoteDataSource();

  Future<List<StageModel>> getStages() => _remote.getStages();
  Future<List<CharacterStatModel>> getMyCharacters() =>
      _remote.getMyCharacters();
  Future<CharacterStatModel> getActiveCharacter() =>
      _remote.getActiveCharacter();
  Future<CharacterStatModel> selectCharacter(int statId) =>
      _remote.selectCharacter(statId);
  Future<int> getSlotCount() => _remote.getSlotCount();
  Future<ShopPricesModel> getPrices() => _remote.getPrices();
  Future<SlotExpandModel> expandSlot() => _remote.expandSlot();
  Future<RerollResult> reroll(int statId, int materialId, String stat) =>
      _remote.reroll(statId, materialId, stat);
  Future<EvolutionInfo> getEvolutions(int statId) => _remote.getEvolutions(statId);
  Future<CharacterStatModel> evolve(int statId, int characterId) =>
      _remote.evolve(statId, characterId);
  Future<void> exchangePiece(int pieceId, int count) =>
      _remote.exchangePiece(pieceId, count);
  Future<BattleModel?> getPendingBattle() =>
      _remote.getPendingBattle();
  Future<void> abandonBattle(int battleId) =>
      _remote.abandonBattle(battleId);
  Future<BattleModel> startBattle(int stageId) =>
      _remote.startBattle(stageId);
  Future<BattleModel> pickCard(int battleId, int turn, int card) =>
      _remote.pickCard(battleId, turn, card);
  Future<BattleConfirmResult> confirmRewards(int battleId) =>
      _remote.confirmRewards(battleId);
}