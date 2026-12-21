import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:holyhabit/data/models/adventure_model.dart';
import 'package:holyhabit/data/models/battle_model.dart';
import 'package:holyhabit/features/adventure/battle_anim/battle_demo.dart';

// 서버 응답(JSON)을 모델로 바꾸는 부분 확인
void main() {
  test('배틀 응답을 읽음 (서버가 실제로 만든 JSON)', () {
    final b = BattleModel.fromJson(jsonDecode(_battleJson));
    expect(b.isFinished, false);
    expect(b.dangerCells, contains((1, 1)));
    expect(b.cards.first.type, BattleCardType.move);
    expect((b.cards.first.row, b.cards.first.col), (1, 1));
    expect(b.events.first.type, 'PLAYER_HIT');
    expect(b.events.first.cards, isEmpty);
    expect(b.events.last.cards.length, 3);
  });

  test('모의 배틀은 어떤 카드를 골라도 끝남', () {
    for (var card = 0; card < 3; card++) {
      final demo = BattleDemo(monsterName: '분홍 뱀');
      var b = demo.start();
      for (var i = 0; i < 50 && !b.isFinished; i++) {
        b = demo.pick(card);
      }
      expect(b.isFinished, true);
    }
  });

  test('가격 정보 응답을 읽음', () {
    final prices = ShopPricesModel.fromJson({
      'gachaCost': 1400,
      'slotCosts': [0, 0, 0, 0, 500, 1000, 1500, 2500, 3500, 5000],
    });
    expect(prices.gachaCost, 1400);
    expect(prices.slotCosts[4], 500);
  });

  test('캐릭터 더블어택 확률 — 새 서버는 값, 예전 서버는 null', () {
    final base = {
      'statId': 1, 'characterId': 16, 'characterName': '홀리',
      'imageKey': 'char_holy', 'isActive': true, 'level': 1, 'exp': 0,
      'requiredExp': 100, 'atk': 10, 'def': 5, 'hp': 100, 'maxHp': 100,
    };
    expect(
      CharacterStatModel.fromJson({...base, 'doubleAttackChance': 0.15})
          .doubleAttackChance,
      0.15,
    );
    expect(CharacterStatModel.fromJson(base).doubleAttackChance, isNull);
  });
}

const _battleJson = r'''
{"battleId":7,"status":"PICK","monsterName":"불덩이 몬스터","monsterLevel":1,"monsterMaxHp":400,"monsterAtk":3,"monsterDef":8,"monsterSkillDamage":18,"monsterImageKey":"monster_fire_blob","monsterAttackEffect":null,"playerAttackEffect":null,"playerMaxHp":100,"playerAtk":15,"playerDef":5,"rows":3,"cols":3,"turn":5,"row":2,"col":1,"playerHp":88,"monsterHp":372,"guard":false,"action":"CROSS_CENTER","dangerCells":[[0,1],[1,0],[1,1],[1,2],[2,1]],"cards":[{"type":"MOVE","row":1,"col":1},{"type":"MOVE","row":1,"col":0},{"type":"MOVE","row":2,"col":2}],"events":[{"type":"PLAYER_HIT","turn":1,"damage":7,"blocked":0,"dodged":false,"playerHp":100,"monsterHp":393,"row":2,"col":1,"guard":false,"action":null,"dangerCells":null,"cards":null},{"type":"ROULETTE","turn":5,"damage":0,"blocked":0,"dodged":false,"playerHp":88,"monsterHp":372,"row":2,"col":1,"guard":false,"action":"CROSS_CENTER","dangerCells":[[0,1],[1,0],[1,1],[1,2],[2,1]],"cards":[{"type":"MOVE","row":1,"col":1},{"type":"MOVE","row":1,"col":0},{"type":"MOVE","row":2,"col":2}]}]}
''';
