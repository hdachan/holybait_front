import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../data/models/battle_model.dart';

const _blue = Color(0xFF2F6FB0);
const _fire = Color(0xFFE4572E);
const _poison = Color(0xFF3E8E5A); // 독 장판
const _poisonBg = Color(0xFFD5EDC8);

/// 줄 이름 (3줄이 아닌 맵이면 가운데 줄들은 모두 '가운데')
String battleRowName(int row, int rows) =>
    row == 0 ? '앞줄' : (row == rows - 1 ? '뒷줄' : '가운데');

/// 그 줄에서 내 공격 데미지 (서버 BattleEngine.attackDamage 와 같은 계산, 표시용)
int battleRowDamage(BattleModel b, int row) {
  final far = b.rows <= 1 ? 0.0 : row / (b.rows - 1);
  return math.max(1, b.playerAtk - (b.monsterDef * far).round());
}

/// 왼쪽 맵: 내 자리, 불길이 올 칸, 이동 카드 번호, 줄마다 내 데미지
class BattleMap extends StatelessWidget {
  final BattleModel battle;
  final int row;
  final int col;
  final bool guard;
  final List<BattleCell> danger;
  final List<BattleCard> cards; // 비어 있으면 번호 표시 안 함
  final Widget player;
  final double boom; // 0 = 없음, 0~1 = 불길이 터지는 중
  final bool dodged; // 방금 피함 → 내 칸이 초록
  final double cell;
  final List<BattleCell> zone; // 남아 있는 독 장판 (초록)
  final bool dangerIsZone; // 예고된 칸이 독 장판 (불 대신 초록)

  const BattleMap({
    super.key,
    required this.battle,
    required this.row,
    required this.col,
    required this.guard,
    required this.danger,
    required this.cards,
    required this.player,
    required this.cell,
    this.boom = 0,
    this.dodged = false,
    this.zone = const [],
    this.dangerIsZone = false,
  });

  static const labelWidth = 38.0;
  static const gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final step = cell + gap;
    return SizedBox(
      width: labelWidth + step * battle.cols,
      height: step * battle.rows,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var r = 0; r < battle.rows; r++) ...[
            Positioned(
              left: 0,
              top: r * step,
              width: labelWidth,
              height: cell,
              child: _rowLabel(r),
            ),
            for (var c = 0; c < battle.cols; c++)
              Positioned(
                left: labelWidth + c * step,
                top: r * step,
                width: cell,
                height: cell,
                child: _cell(r, c),
              ),
          ],
          // 내 캐릭터 (칸을 옮길 때 미끄러지듯 이동)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInOutBack,
            left: labelWidth + col * step,
            top: row * step,
            width: cell,
            height: cell,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Padding(padding: EdgeInsets.all(cell * .1), child: player),
                ),
                if (guard)
                  Positioned(
                    right: -5,
                    bottom: -5,
                    child: Icon(Icons.shield_rounded,
                        size: cell * .42,
                        color: const Color(0xFF7FB2DE),
                        shadows: const [Shadow(color: N2.line, blurRadius: 2)]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowLabel(int r) {
    final now = r == row;
    // 맵이 커서 칸이 작으면 글씨도 같이 작아짐
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(battleRowName(r, battle.rows),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: now ? N2.ink : N2.inkSub)),
          Text('⚔${battleRowDamage(battle, r)}',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: now ? N2.red : N2.inkSub)),
        ],
      ),
    );
  }

  Widget _cell(int r, int c) {
    final me = r == row && c == col;
    final hot = danger.contains((r, c));
    final poisonCell = zone.contains((r, c)) || (hot && dangerIsZone);
    final fireHot = hot && !dangerIsZone;
    final safe = me && dodged;
    final numbers = [
      for (var i = 0; i < cards.length; i++)
        if (cards[i].type == BattleCardType.move && cards[i].row == r && cards[i].col == c) i + 1
    ].join('·');
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: safe
                  ? const Color(0xFFCFE8AF)
                  : fireHot
                      ? const Color(0xFFF9C9B6)
                      : poisonCell
                          ? _poisonBg
                      : me
                          ? N2.cream
                          : N2.creamLight,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: safe
                      ? N2.green
                      : fireHot
                          ? _fire
                          : poisonCell
                              ? _poison
                              : N2.line,
                  width: hot || poisonCell || safe || me ? 2 : 1),
            ),
          ),
        ),
        if (poisonCell)
          Positioned(
            right: 2,
            top: 2,
            child: Icon(Icons.bubble_chart_rounded, size: cell * (me ? .34 : .5), color: _poison),
          ),
        if (fireHot && !me)
          Center(
            child: Icon(Icons.local_fire_department_rounded, size: cell * .55, color: _fire),
          ),
        if (fireHot && me && !safe)
          Positioned(
            right: 1,
            top: 1,
            child: Icon(Icons.local_fire_department_rounded, size: cell * .34, color: _fire),
          ),
        if (fireHot && boom > 0)
          Positioned.fill(
            child: Opacity(
              opacity: (1 - boom).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: .5 + boom * .8,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                        colors: [Color(0xFFFFF1B8), Color(0xFFFFA63D), Color(0x00E4572E)],
                        stops: [.1, .6, 1]),
                  ),
                ),
              ),
            ),
          ),
        if (numbers.isNotEmpty)
          Positioned(
            left: 3,
            top: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(9)),
              child: Text(numbers,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, height: 1.2)),
            ),
          ),
      ],
    );
  }
}

/// 룰렛 카드 한 장
class BattleCardTile extends StatelessWidget {
  final BattleCard card;
  final int index;
  final BattleModel battle;
  final int row;
  final int col;
  final bool spinning;
  final bool picked;
  final bool win; // 공격 3장
  final VoidCallback? onTap;

  const BattleCardTile({
    super.key,
    required this.card,
    required this.index,
    required this.battle,
    required this.row,
    required this.col,
    this.spinning = false,
    this.picked = false,
    this.win = false,
    this.onTap,
  });

  (String, Widget) _face() {
    switch (card.type) {
      case BattleCardType.move:
        final dr = card.row! - row, dc = card.col! - col;
        final side = dc < 0 ? '왼쪽' : (dc > 0 ? '오른쪽' : '');
        final fb = dr < 0 ? '앞' : (dr > 0 ? '뒤' : '');
        final name = side.isEmpty ? '$fb으로'.replaceFirst('뒤으로', '뒤로') : '$side $fb'.trim();
        return (
          name,
          Transform.rotate(
            angle: math.atan2(dc.toDouble(), -dr.toDouble()),
            child: const Icon(Icons.arrow_upward_rounded, color: _blue, size: 28),
          )
        );
      case BattleCardType.attack:
        return ('공격', _img('assets/images/n2/icon_sword.png'));
      case BattleCardType.doubleAttack:
        return (
          '더블어택',
          SizedBox(
            width: 34,
            child: Stack(children: [
              _img('assets/images/n2/icon_sword.png'),
              Positioned(left: 10, child: _img('assets/images/n2/icon_sword.png')),
            ]),
          )
        );
      case BattleCardType.shield:
        return (
          '방패 ${battle.playerDef}',
          const Icon(Icons.shield_rounded, color: Color(0xFF5E93C4), size: 28)
        );
      case BattleCardType.heal:
        return ('회복', _img('assets/images/n2/heart.png'));
    }
  }

  static Widget _img(String path) => Image.asset(path, width: 26, height: 26, fit: BoxFit.contain);

  @override
  Widget build(BuildContext context) {
    final (name, icon) = _face();
    final gold = win || card.type == BattleCardType.doubleAttack;
    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        gradient: gold || picked ? N2.orangeGradient : N2.creamGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: N2.line, width: picked || win ? 2.5 : 1.2),
        boxShadow: spinning ? null : N2.softShadow,
      ),
      child: Row(
        children: [
          SizedBox(width: 36, child: Center(child: icon)),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w900, color: N2.ink)),
            ),
          ),
          if (card.type == BattleCardType.move && !spinning)
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: _blue, shape: BoxShape.circle),
              child: Text('${index + 1}',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, height: 1)),
            ),
        ],
      ),
    );
    return Opacity(
      opacity: spinning ? .5 : 1,
      child: onTap == null
          ? tile
          : PressBounce(
              style: PressStyles.reward,
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque, onTap: onTap, child: tile),
            ),
    );
  }
}
