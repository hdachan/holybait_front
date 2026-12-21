import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../models/adventure_model.dart';
import '../models/battle_model.dart';

class AdventureRemoteDataSource {
  final Dio _dio = ApiClient.dio;

  Future<List<StageModel>> getStages() async {
    final res = await _dio.get('/adventures/stages');
    return (res.data as List).map((e) => StageModel.fromJson(e)).toList();
  }

  Future<List<CharacterStatModel>> getMyCharacters() async {
    final res = await _dio.get('/adventures/characters');
    return (res.data as List)
        .map((e) => CharacterStatModel.fromJson(e))
        .toList();
  }

  Future<CharacterStatModel> getActiveCharacter() async {
    final res = await _dio.get('/adventures/character');
    return CharacterStatModel.fromJson(res.data);
  }

  Future<CharacterStatModel> selectCharacter(int statId) async {
    final res = await _dio.post('/adventures/character/select',
        queryParameters: {'statId': statId});
    return CharacterStatModel.fromJson(res.data);
  }

  // 가격 정보 조회 (뽑기·슬롯 확장)
  Future<ShopPricesModel> getPrices() async {
    final res = await _dio.get('/shop/prices');
    return ShopPricesModel.fromJson(res.data);
  }

  // 슬롯 수 조회
  Future<int> getSlotCount() async {
    final res = await _dio.get('/adventures/slots');
    return res.data as int;
  }

  Future<EvolutionInfo> getEvolutions(int statId) async {
    final res = await _dio.get('/adventures/character/$statId/evolutions');
    return EvolutionInfo.fromJson(res.data);
  }

  Future<CharacterStatModel> evolve(int statId, int characterId) async {
    final res = await _dio.post('/adventures/character/$statId/evolve',
        queryParameters: {'characterId': characterId});
    return CharacterStatModel.fromJson(res.data);
  }

  // 흔한 재료 → 조각
  Future<void> exchangePiece(int pieceId, int count) async {
    await _dio.post('/items/$pieceId/exchange', queryParameters: {'count': count});
  }

  // 다시 돌리기
  Future<RerollResult> reroll(int statId, int materialId, String stat) async {
    final res = await _dio.post('/adventures/character/$statId/reroll',
        queryParameters: {'materialId': materialId, 'stat': stat});
    return RerollResult.fromJson(res.data);
  }

  // 슬롯 확장 구매
  Future<SlotExpandModel> expandSlot() async {
    final res = await _dio.post('/adventures/slots/expand');
    return SlotExpandModel.fromJson(res.data);
  }

  // 끝내지 않은 배틀 조회 — 없으면 null 반환 (204 No Content)
  Future<BattleModel?> getPendingBattle() async {
    try {
      final res = await _dio.get('/adventures/pending');
      if (res.statusCode == 204 || res.data == null) return null;
      return BattleModel.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  // 배틀 포기
  Future<void> abandonBattle(int battleId) async {
    await _dio.delete('/adventures/$battleId/abandon');
  }

  Future<BattleModel> startBattle(int stageId) async {
    final res = await _dio.post('/adventures/start',
        queryParameters: {'stageId': stageId});
    return BattleModel.fromJson(res.data);
  }

  // 룰렛 카드 고르기 (turn = 룰렛이 나온 턴). 같은 요청을 다시 보내도 한 번만 처리됨
  Future<BattleModel> pickCard(int battleId, int turn, int card) async {
    final res = await _dio.post('/adventures/$battleId/pick',
        queryParameters: {'turn': turn, 'card': card});
    return BattleModel.fromJson(res.data);
  }

  Future<BattleConfirmResult> confirmRewards(int battleId) async {
    final res = await _dio.post('/adventures/$battleId/confirm');
    return BattleConfirmResult.fromJson(res.data);
  }
}