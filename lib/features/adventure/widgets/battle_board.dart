import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../data/models/battle_model.dart';

// 배틀 시안 (holyhabit_battle.zip, 2026-12-29) 색
const _blue = Color(0xFF2F6FB0);
const _fireLine = Color(0xFFD9483B);
const _poison = Color(0xFF3E8E5A); // 독 장판
const _wood = Color(0xFF8C6A4A);
const _labelInk = Color(0xFF7A5A3A);

/// 맵을 뒤로 눕히는 각도 (시안 rotateX 26deg)
const battleTilt = 26 * math.pi / 180;

/// 줄 이름 (3줄이 아닌 맵이면 가운데 줄들은 모두 '가운데')
String battleRowName(int row, int rows) =>
    row == 0 ? '앞줄' : (row == rows - 1 ? '뒷줄' : '가운데');

/// 그 줄에서 내 공격 데미지 (서버 BattleEngine.attackDamage 와 같은 계산, 표시용)
int battleRowDamage(BattleModel b, int row) {
  final far = b.rows <= 1 ? 0.0 : row / (b.rows - 1);
  return math.max(1, b.playerAtk - (b.monsterDef * far).round());
}

/// 원근감 + 뒤로 눕히기 (Flutter는 웹 rotateX와 부호가 반대라 음수 = 위쪽이 멀어짐)
Matrix4 _boardTilt() => Matrix4.identity()
  ..setEntry(3, 2, 1 / 900)
  ..rotateX(-battleTilt);

/// 판 위에 다시 세우기 (말·불꽃)
Matrix4 _standUp() => Matrix4.identity()..rotateX(battleTilt);

/// 아래 나무 판 맵 (시안: 입체 판, 왼쪽에 줄마다 내 데미지)
class BattleMap extends StatelessWidget {
  final BattleModel battle;
  final int row;
  final int col;
  final bool guard;
  final List<BattleCell> danger;
  final List<BattleCard> cards; // 비어 있으면 이동 번호 표시 안 함
  final Widget face; // 말 동그라미 안 얼굴
  final double hop; // 0~1 폴짝
  final double boom; // 0 = 없음, 0~1 = 불길이 터지는 중
  final bool dodged; // 방금 피함 → 내 칸이 초록
  final double cell;
  final List<BattleCell> zone; // 남아 있는 독 장판 (초록)
  final bool dangerIsZone; // 예고된 칸이 독 장판 (불 대신 초록)
  final double pulse; // 0~1 예고 칸·줄 깜빡임
  final double hit; // 0 = 없음, 0~1 = 내 말이 스킬에 맞음 (1.1초)

  const BattleMap({
    super.key,
    required this.battle,
    required this.row,
    required this.col,
    required this.guard,
    required this.danger,
    required this.cards,
    required this.face,
    required this.cell,
    this.hop = 0,
    this.boom = 0,
    this.dodged = false,
    this.zone = const [],
    this.dangerIsZone = false,
    this.pulse = 0,
    this.hit = 0,
  });

  static const labelWidth = 44.0;
  static const gap = 10.0;
  static const padH = 14.0;

  /// 판 전체 폭 (칸 크기를 정할 때 씀)
  static double widthFor(int cols, double cell) =>
      padH * 2 + labelWidth + gap + cols * cell + (cols - 1) * gap;

  @override
  Widget build(BuildContext context) {
    final step = cell + gap;
    final gridW = labelWidth + gap + battle.cols * step - gap;
    final gridH = battle.rows * step - gap;
    return Transform(
      alignment: const Alignment(0, .4), // 시안 transform-origin 50% 70%
      transform: _boardTilt(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(padH, 14, padH, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD9A46C), Color(0xFFC88A55)],
          ),
          border: Border.all(color: N2.line),
          boxShadow: const [
            BoxShadow(
                color: Color(0x402B1A10),
                offset: Offset(0, 26),
                blurRadius: 24),
            BoxShadow(color: N2.line, offset: Offset(0, 15)),
            BoxShadow(color: _wood, offset: Offset(0, 14)),
          ],
        ),
        child: CustomPaint(
          painter: _WoodLines(),
          child: SizedBox(
            width: gridW,
            height: gridH,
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
                      left: labelWidth + gap + c * step,
                      top: r * step,
                      width: cell,
                      height: cell,
                      child: _cell(r, c),
                    ),
                ],
                // 내 말 (칸을 옮길 때 미끄러지듯 이동, 판 위에 서 있게 다시 세움)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeInOutBack,
                  left: labelWidth + gap + col * step,
                  top: row * step,
                  width: cell,
                  height: cell,
                  child: _token(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rowLabel(int r) {
    final warn = boom == 0 && !dangerIsZone && danger.any((d) => d.$1 == r);
    final now = r == row || warn;
    return Container(
      decoration: BoxDecoration(
        color: warn
            ? _fireLine.withValues(alpha: 1 - .55 * pulse)
            : now
                ? N2.ink
                : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(battleRowName(r, battle.rows),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: now ? N2.cream : _labelInk)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/images/n2/icon_sword.png',
                  width: 13, height: 13),
              const SizedBox(width: 1),
              Text('${battleRowDamage(battle, r)}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: warn
                          ? N2.cream
                          : now
                              ? N2.orangeLight
                              : N2.ink)),
            ]),
          ],
        ),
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
        if (cards[i].type == BattleCardType.move &&
            cards[i].row == r &&
            cards[i].col == c)
          i + 1
    ].join('·');

    final BoxDecoration deco;
    if (safe) {
      deco = _tile(
          const LinearGradient(colors: [Color(0xFFD8EEBE), Color(0xFFBFE09A)]),
          N2.green,
          const Color(0xFF6E9A3A),
          2);
    } else if (fireHot && boom > 0) {
      deco = BoxDecoration(
        color: const Color(0xFF4A3220),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2B1A10), width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0xCCFFAA3C), blurRadius: 18),
          BoxShadow(color: N2.line, offset: Offset(0, 8)),
          BoxShadow(color: Color(0xFF2B1A10), offset: Offset(0, 7)),
        ],
      );
    } else if (fireHot) {
      deco = BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: RadialGradient(
          center: const Alignment(0, .24),
          colors: [
            Color.lerp(
                const Color(0xFFF6B48A), const Color(0xFFEE8E78), pulse)!,
            Color.lerp(
                const Color(0xFFF2A07A), const Color(0xFFE47A62), pulse)!,
            Color.lerp(
                const Color(0xFFE9876A), const Color(0xFFD9624C), pulse)!,
          ],
          stops: const [0, .35, .75],
        ),
        border: Border.all(
            color: Color.lerp(_fireLine, const Color(0xFFA8281B), pulse)!,
            width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x8CE8603A), blurRadius: 14),
          BoxShadow(color: N2.line, offset: Offset(0, 8)),
          BoxShadow(color: Color(0xFFB8432F), offset: Offset(0, 7)),
        ],
      );
    } else if (poisonCell) {
      deco = _tile(
          const LinearGradient(colors: [Color(0xFFDDF0D0), Color(0xFFC2E3AE)]),
          _poison,
          const Color(0xFF5E8F4A),
          2);
    } else if (me) {
      deco = _tile(
          const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [N2.orangeLight, Color(0xFFF3AC51)],
              stops: [0, .5]),
          N2.line,
          const Color(0xFFB5701F),
          2);
    } else {
      deco = BoxDecoration(
        color: r == row ? const Color(0xFFFFF3DD) : const Color(0xFFFFF8EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: N2.line),
        boxShadow: const [
          BoxShadow(color: Color(0xFFC9A97C), offset: Offset(0, 8)),
          BoxShadow(color: Color(0xFFE3C79C), offset: Offset(0, 7)),
        ],
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: DecoratedBox(decoration: deco)),
        if (fireHot && !me && boom == 0) ...[
          // 그을음 자국 (시안 hh-fire-scorch)
          Positioned(
            left: cell * .05,
            right: cell * .05,
            top: cell * .58 - cell * .15,
            height: cell * .3,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    Color(0x8C5A1E0A),
                    Color(0x405A1E0A),
                    Color(0x005A1E0A)
                  ],
                  stops: [0, .55, .75],
                ),
              ),
            ),
          ),
          Positioned(
            left: cell * .05,
            right: cell * .05,
            bottom: cell * .27,
            height: cell * .95,
            child: const _StandingFlame(),
          ),
          Positioned.fill(child: _Embers(cell: cell)),
        ],
        if (poisonCell)
          Positioned(
            right: 3,
            top: 3,
            child: Icon(Icons.bubble_chart_rounded,
                size: cell * (me ? .32 : .5), color: _poison),
          ),
        if (fireHot && boom > 0) ...[
          // 칸이 달아오름 (시안 hh-heat)
          Positioned.fill(
            child: Opacity(
              opacity:
                  _keys(boom, const [0, .12, .7, 1], const [0, 1, .85, .15]),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                  gradient: RadialGradient(
                    colors: [
                      Color(0xFFFFFBE6),
                      Color(0xFFFFD27A),
                      Color(0xFFF3AC51),
                      Color(0xFFE8603A)
                    ],
                    stops: [0, .35, .65, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                        color: Color(0xD9FFAA3C),
                        blurRadius: 16,
                        spreadRadius: 4)
                  ],
                ),
              ),
            ),
          ),
          // 원통형 불기둥 (시안 hh-beam, 판 위에 서서 위로 솟음)
          Positioned(
            left: -cell * .2,
            right: -cell * .2,
            bottom: -2,
            height: cell * 164 / 60,
            child: IgnorePointer(
              child: Opacity(
                opacity:
                    _keys(boom, const [0, .08, .62, 1], const [0, 1, 1, 0]),
                child: CustomPaint(painter: _PillarPainter(boom)),
              ),
            ),
          ),
        ],
        if (fireHot && boom == 0)
          Positioned(
            right: -6,
            bottom: -6,
            child: Container(
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _fireLine,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0xFFFFF6E8), width: 1.5),
                boxShadow: const [
                  BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))
                ],
              ),
              child: const Text('1턴',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFFF6E8),
                      height: 1.1)),
            ),
          ),
        if (numbers.isNotEmpty)
          Positioned(
            left: 3,
            top: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: _blue,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white, width: 1.2),
              ),
              child: Text(numbers,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      height: 1.2)),
            ),
          ),
      ],
    );
  }

  static BoxDecoration _tile(
          Gradient g, Color line, Color side, double width) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: g,
        border: Border.all(color: line, width: width),
        boxShadow: [
          const BoxShadow(color: N2.line, offset: Offset(0, 8)),
          BoxShadow(color: side, offset: const Offset(0, 7)),
        ],
      );

  // 동그라미 얼굴 + 막대 (판 위에 세워서)
  Widget _token() {
    final size = cell * .9;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // 바닥 그림자
        Positioned(
          bottom: cell * .13,
          child: Container(
            width: cell * .56,
            height: cell * .16,
            decoration: const BoxDecoration(
              color: Color(0x4D5A3A20),
              borderRadius: BorderRadius.all(Radius.elliptical(40, 12)),
            ),
          ),
        ),
        Positioned(
          bottom: cell * .23 + 20 * math.sin(math.pi * hop),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: _standUp(),
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: _knock(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: size,
                        height: size,
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.bottomCenter,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFFF6E6),
                          border: Border.all(color: N2.line, width: 2),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x595A3A20), offset: Offset(0, 3))
                          ],
                        ),
                        child: hit > 0
                            ? Stack(fit: StackFit.expand, children: [
                                face,
                                // 하얗게 번쩍 + 붉게 탐 (시안 hurtL·burn)
                                ColoredBox(
                                    color: Colors.white.withValues(
                                        alpha: _keys(
                                            hit,
                                            const [0, .07, .2, .33, .45, 1],
                                            const [0, .75, .05, .55, 0, 0]))),
                                Opacity(
                                  opacity: _keys(hit, const [0, .2, .7, 1],
                                      const [0, 1, 1, 0]),
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: Alignment(0, .4),
                                        colors: [
                                          Color(0x00E8481E),
                                          Color(0x8CE8481E)
                                        ],
                                        stops: [.2, 1],
                                      ),
                                    ),
                                  ),
                                ),
                              ])
                            : face,
                      ),
                      if (hit > 0 && hit < .6)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: OverflowBox(
                              maxWidth: size * 2.6,
                              maxHeight: size * 2.6,
                              child: CustomPaint(
                                size: Size.square(size * 2.6),
                                painter: _HitBurstPainter(hit / .6, size),
                              ),
                            ),
                          ),
                        ),
                      if (guard)
                        Positioned(
                          right: -8,
                          bottom: -4,
                          child: Icon(Icons.shield_rounded,
                              size: size * .48,
                              color: const Color(0xFF7FB2DE),
                              shadows: const [
                                Shadow(color: N2.line, blurRadius: 2)
                              ]),
                        ),
                    ],
                  ),
                  Container(
                    width: cell * .17,
                    height: cell * .17,
                    margin: const EdgeInsets.only(top: 0),
                    decoration: const BoxDecoration(
                      color: _wood,
                      border: Border(
                        left: BorderSide(color: N2.line),
                        right: BorderSide(color: N2.line),
                        bottom: BorderSide(color: N2.line),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 스킬에 맞아 튕김 (시안 knock 0.9초, 칸 60px 기준 값을 칸 크기에 맞춤)
  Matrix4 _knock() {
    if (hit <= 0) return Matrix4.identity();
    final k = math.min(1.0, hit * 1100 / 900);
    const at = [0.0, .12, .28, .40, .52, .64, .76, 1.0];
    final u = cell / 60;
    final tx = _keys(k, at, const [0, 0, 0, 0, -4, 4, -2, 0]) * u;
    final ty = _keys(k, at, const [0, -22, 0, -6, 0, 0, 0, 0]) * u;
    final rot =
        _keys(k, at, const [0, -14, 6, -6, 4, -3, 0, 0]) * math.pi / 180;
    final sx = _keys(k, at, const [1, 1.05, 1.18, .95, 1, 1, 1, 1]);
    final sy = _keys(k, at, const [1, 1.05, .8, 1.06, 1, 1, 1, 1]);
    return Matrix4.identity()
      ..translate(tx, ty)
      ..rotateZ(rot)
      ..scale(sx, sy);
  }
}

/// 판 흔들림 (시안 shakeS 0.3초 = 피함 / shakeL 0.6초 = 맞음), t 0~1
Matrix4 battleBoardShake(double t, bool big) {
  if (t <= 0 || t >= 1) return Matrix4.identity();
  final List<double> at, x, y, r;
  if (big) {
    at = const [0, .10, .25, .40, .55, .70, .85, 1];
    x = const [0, -11, 10, -8, 6, -4, 2, 0];
    y = const [0, 4, -5, 3, -2, 1, 0, 0];
    r = const [0, -1, 1, 0, 0, 0, 0, 0];
  } else {
    at = const [0, .25, .5, .75, 1];
    x = const [0, -3, 3, -2, 0];
    y = const [0, 1, -1, 0, 0];
    r = const [0, 0, 0, 0, 0];
  }
  return Matrix4.identity()
    ..translate(_lin(t, at, x), _lin(t, at, y))
    ..rotateZ(_lin(t, at, r) * math.pi / 180);
}

double _lin(double t, List<double> at, List<double> v) {
  for (var i = 1; i < at.length; i++) {
    if (t <= at[i])
      return v[i - 1] +
          (v[i] - v[i - 1]) * (t - at[i - 1]) / (at[i] - at[i - 1]);
  }
  return v.last;
}

/// 맞을 때 별 모양 + 하얀 고리 (시안 hstar 0.5초 · ring 0.6초)
class _HitBurstPainter extends CustomPainter {
  final double t; // 0~1 (0.6초)
  final double head; // 얼굴 동그라미 지름
  _HitBurstPainter(this.t, this.head);

  static const _star = [
    38.0,
    2,
    46,
    26,
    70,
    14,
    54,
    34,
    74,
    44,
    50,
    46,
    56,
    72,
    38,
    54,
    20,
    72,
    26,
    46,
    2,
    44,
    22,
    34,
    6,
    14,
    30,
    26
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final u = head / 54; // 시안 얼굴 54px 기준
    canvas.drawCircle(
      c,
      30 * u * (.2 + 1.8 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * u
        ..color =
            const Color(0xFFFFF6E8).withValues(alpha: (1 - t).clamp(0.0, 1.0)),
    );
    final s = t * .6 / .5;
    if (s >= 1) return;
    final sc = _keys(s, const [0, .3, 1], const [0, 1.2, 1.3]);
    final op = _keys(s, const [0, .3, 1], const [1, 1, 0]);
    final rot = _keys(s, const [0, .3, 1], const [0, 15, 30]) * math.pi / 180;
    final path = Path()..moveTo(_star[0] - 38, _star[1] - 38);
    for (var i = 2; i < _star.length; i += 2) {
      path.lineTo(_star[i] - 38, _star[i + 1] - 38);
    }
    path.close();
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rot);
    canvas.scale(sc * 68 / 76 * u);
    canvas.drawPath(
        path, Paint()..color = const Color(0xFFFFF6E8).withValues(alpha: op));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round
          ..color = _fireLine.withValues(alpha: op));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HitBurstPainter old) => old.t != t;
}

/// 키프레임 사이를 부드럽게 (시안 cubic-bezier 대신 easeOut)
double _keys(double t, List<double> at, List<double> v) {
  if (t <= at.first) return v.first;
  for (var i = 1; i < at.length; i++) {
    if (t <= at[i]) {
      final k = Curves.easeOut.transform((t - at[i - 1]) / (at[i] - at[i - 1]));
      return v[i - 1] + (v[i] - v[i - 1]) * k;
    }
  }
  return v.last;
}

/// 원통형 불기둥 (holyhabit_hit_effect.zip hit_effect_cylinder.html, viewBox 80×164 그대로)
class _PillarPainter extends CustomPainter {
  final double t; // 0~1 (1.4초)
  _PillarPainter(this.t);

  static const _ms = 1400.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sy = _keys(t, const [0, .22, .34, .46, .62, 1],
        const [.38, 1.04, .95, 1.02, .98, 1]);
    canvas.save();
    canvas.translate(0, size.height);
    canvas.scale(1, sy);
    canvas.translate(0, -size.height);
    canvas.scale(size.width / 80, size.height / 164);

    const c = Offset(40, 134.5);
    // 바닥 빛
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 75, height: 69),
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFFBE6), Color(0xFFFFD27A), Color(0x00E8603A)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCenter(center: c, width: 75, height: 69)),
    );
    canvas.drawOval(Rect.fromCenter(center: c, width: 59, height: 57),
        Paint()..color = const Color(0x8C8C2A14));

    // 기둥 몸통 (위로 갈수록 투명)
    const layer = Rect.fromLTWH(0, -20, 80, 204);
    canvas.saveLayer(layer, Paint());
    final body = Path()
      ..moveTo(10.5, 0)
      ..lineTo(10.5, 134.5)
      ..arcTo(Rect.fromCenter(center: c, width: 59, height: 57), math.pi,
          -math.pi, false)
      ..lineTo(69.5, 0)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xEBA8281B),
            Color(0xEBE0552E),
            Color(0xEBFFC56A),
            Color(0xEBFFF1C2),
            Color(0xEBF08A3C),
            Color(0xEBA8281B),
          ],
          stops: [0, .18, .42, .55, .75, 1],
        ).createShader(const Rect.fromLTRB(10.5, 0, 69.5, 163)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(34, 6, 12, 134.5), const Radius.circular(6)),
      Paint()
        ..color = const Color(0xFFFFFBE6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    final side = Paint()
      ..color = const Color(0xFF7A2210)
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(10.5, 134.5), const Offset(10.5, 0), side);
    canvas.drawLine(const Offset(69.5, 134.5), const Offset(69.5, 0), side);
    // 위로 올라가는 고리 2개 (0.7초마다, 두 번째는 0.35초 늦게)
    final now = t * _ms;
    for (final (delay, color, w, a) in [
      (0.0, const Color(0xFFFFF6E8), 2.0, .9),
      (350.0, const Color(0xFFFFE59A), 1.5, 1.0),
    ]) {
      if (now < delay) continue;
      final p = ((now - delay) % 700) / 700;
      final op = (p < .15 ? p / .15 : 1 - (p - .15) / .85) * a;
      canvas.drawOval(
        Rect.fromCenter(
            center: c.translate(0, -130 * p), width: 59, height: 57),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = color.withValues(alpha: op.clamp(0.0, 1.0)),
      );
    }
    canvas.drawRect(
      layer,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.white, Color(0xE6FFFFFF), Color(0x00FFFFFF)],
          stops: [0, .55, 1],
        ).createShader(const Rect.fromLTRB(0, 0, 80, 163)),
    );
    canvas.restore();

    // 바닥 테두리
    canvas.drawArc(
        Rect.fromCenter(center: c, width: 59, height: 57),
        math.pi,
        -math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF7A2210));
    canvas.drawArc(
        Rect.fromCenter(center: const Offset(40, 133.5), width: 55, height: 53),
        math.pi,
        -math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xCCFFF1C2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PillarPainter old) => old.t != t;
}

// 나무 판 세로 결 (시안 46px 마다 한 줄)
class _WoodLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x2E5A3A20)
      ..strokeWidth = 1;
    for (double x = 32; x < size.width + 6; x += 47) {
      canvas.drawLine(Offset(x, -14), Offset(x, size.height + 18), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 시안 판 불꽃 (세 겹: 바깥 빨강 · 가운데 주황 · 안쪽 노랑)
const _fireSvg = '<svg viewBox="0 0 40 52" preserveAspectRatio="none"><defs>'
    '<linearGradient id="fireA" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#C8321E"/><stop offset="0.55" stop-color="#E8603A"/><stop offset="1" stop-color="#F08A4A"/></linearGradient>'
    '<linearGradient id="fireB" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#F3AC51"/><stop offset="1" stop-color="#FFD27A"/></linearGradient>'
    '<radialGradient id="fireC" cx="0.5" cy="0.7" r="0.6"><stop offset="0" stop-color="#FFFBE6"/><stop offset="1" stop-color="#FFE59A"/></radialGradient></defs>'
    '<path d="M20 1c2 6 9 10 12 16 3 6 4 12 2 18-2 9-8 15-14 15S8 44 6 35c-2-6 0-13 4-17 0 4 2 7 4 8-1-9 2-18 6-25z" fill="url(#fireA)" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/>'
    '<path d="M10 22c-2 3-3 7-2 11" fill="none" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="2" stroke-linecap="round"/>'
    '<path d="M21 16c1 5 7 8 8 14 1 4 0 9-2 12-2 3-4 5-7 5s-6-2-7-6c-1-4 0-8 3-10 0 3 1 5 3 5-1-6 0-14 2-20z" fill="url(#fireB)"/>'
    '<path d="M20 30c1 3 4 5 4 9a4 4 0 0 1-8 0c0-2 1-3 2-4 0 1.4.6 2 1.2 2.2-.4-2.4 0-5 .8-7.2z" fill="url(#fireC)"/></svg>';

/// 불티 2개가 올라가며 사라짐 (시안 hh-ember)
class _Embers extends StatefulWidget {
  final double cell;
  const _Embers({required this.cell});

  @override
  State<_Embers> createState() => _EmbersState();
}

class _EmbersState extends State<_Embers> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    Widget ember(double x, double y, double size, Color color, double delay) {
      final t = (_c.value - delay) % 1.0;
      final a = t < .3 ? t / .3 : 1 - (t - .3) / .7;
      return Positioned(
        left: cell * x,
        top: cell * y + 8 - 24 * t,
        child: Opacity(
          opacity: a.clamp(0.0, 1.0),
          child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
      );
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(clipBehavior: Clip.none, children: [
          ember(.3, .23, 4, const Color(0xFFFFD27A), 0),
          ember(.66, .37, 3, const Color(0xFFFFB35A), .42),
        ]),
      ),
    );
  }
}

/// 판 위에 서 있는 불꽃 (흔들림)
class _StandingFlame extends StatefulWidget {
  const _StandingFlame();

  @override
  State<_StandingFlame> createState() => _StandingFlameState();
}

class _StandingFlameState extends State<_StandingFlame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = _c.value * 2 * math.pi;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: _standUp()
            ..scale(1 + .05 * math.sin(t), 1 - .06 * math.sin(t))
            ..setEntry(0, 1, .05 * math.cos(t)),
          child: child,
        );
      },
      // 불꽃 모양을 따라 빛 (시안 drop-shadow 0 0 6px rgba(255,170,60,.85))
      child: Stack(fit: StackFit.expand, children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          child: SvgPicture.string(_fireSvg,
              fit: BoxFit.fill,
              colorFilter:
                  const ColorFilter.mode(Color(0xD9FFAA3C), BlendMode.srcIn)),
        ),
        SvgPicture.string(_fireSvg, fit: BoxFit.fill),
      ]),
    );
  }
}

/// 룰렛 카드 한 장 (시안 03 카드 모양: 위 꼬리표 · 동그라미 그림 · 이름 · 설명)
class BattleCardTile extends StatelessWidget {
  final BattleCard card;
  final int index;
  final BattleModel battle;
  final int row; // 카드가 나왔을 때 내 자리
  final int col;
  final double width;
  final List<BattleCell> danger; // 불 칸 (이동 카드에 위험·안전 표시)
  final bool dangerIsZone;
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
    required this.width,
    this.danger = const [],
    this.dangerIsZone = false,
    this.spinning = false,
    this.picked = false,
    this.win = false,
    this.onTap,
  });

  static double heightFor(double width) => width * 1.5;

  // (꼬리표, 꼬리표 색, 그림, 이름, 설명)
  (String, Color, Widget, String, String) _face(double iconSize) {
    final here = battleRowDamage(battle, row);
    switch (card.type) {
      case BattleCardType.move:
        final dr = card.row! - row, dc = card.col! - col;
        final side = dc < 0 ? '왼쪽' : (dc > 0 ? '오른쪽' : '');
        final fb = dr < 0 ? '앞' : (dr > 0 ? '뒤' : '');
        final name = side.isEmpty
            ? '$fb으로'.replaceFirst('뒤으로', '뒤로')
            : '$side $fb'.trim();
        final into = danger.contains((card.row!, card.col!));
        final where =
            '${battleRowName(card.row!, battle.rows)} · ${battleRowDamage(battle, card.row!)} 데미지';
        return (
          '이동',
          _blue,
          Transform.rotate(
            angle: math.atan2(dc.toDouble(), -dr.toDouble()),
            child:
                Icon(Icons.arrow_upward_rounded, color: _blue, size: iconSize),
          ),
          name,
          danger.isEmpty
              ? where
              : (into
                  ? '$where\n${dangerIsZone ? '독 칸이에요!' : '불 칸이에요!'}'
                  : '$where\n안전해요'),
        );
      case BattleCardType.attack:
        return (
          '공격',
          _fireLine,
          _img('assets/images/n2/icon_sword.png', iconSize),
          '공격',
          '지금 자리에서\n$here 데미지'
        );
      case BattleCardType.doubleAttack:
        return (
          '더블어택',
          const Color(0xFFB5701F),
          SizedBox(
            width: iconSize * 1.3,
            height: iconSize,
            child: Stack(children: [
              _img('assets/images/n2/icon_sword.png', iconSize),
              Positioned(
                  left: iconSize * .3,
                  child: _img('assets/images/n2/icon_sword.png', iconSize)),
            ]),
          ),
          '더블어택',
          '$here 데미지 × 2번'
        );
      case BattleCardType.shield:
        return (
          '방패',
          const Color(0xFF5E93C4),
          Icon(Icons.shield_rounded,
              color: const Color(0xFF5E93C4), size: iconSize),
          '방패',
          '다음 공격을\n${battle.playerDef} 막아요'
        );
      case BattleCardType.heal:
        return (
          '회복',
          N2.green,
          _img('assets/images/n2/heart.png', iconSize),
          '회복',
          '체력을 채우고\n독도 풀어요'
        );
    }
  }

  static Widget _img(String path, double size) =>
      Image.asset(path, width: size, height: size, fit: BoxFit.contain);

  @override
  Widget build(BuildContext context) {
    final s = width / 104; // 시안 104px 기준
    final (tag, tagColor, icon, name, desc) = _face(40 * s);
    final gold = win || card.type == BattleCardType.doubleAttack;
    final h = heightFor(width);

    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: width,
      height: h,
      padding: EdgeInsets.fromLTRB(7 * s, 10 * s, 7 * s, 8 * s),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14 * s),
        gradient: gold
            ? N2.orangeGradient
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF6E6), N2.cream],
                stops: [0, .55]),
        border: Border.all(
            color: picked ? N2.orange : N2.line, width: picked || win ? 3 : 2),
        boxShadow: picked
            ? const [BoxShadow(color: Color(0x99F3AC51), blurRadius: 14)]
            : null,
      ),
      child: Column(
        children: [
          Container(
            height: 18 * s,
            padding: EdgeInsets.symmetric(horizontal: 7 * s),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                  tagColor.withValues(alpha: .14), const Color(0xFFFFF8EC)),
              borderRadius: BorderRadius.circular(9 * s),
              border: Border.all(color: tagColor),
            ),
            child: Text(tag,
                style: TextStyle(
                    fontSize: 10 * s,
                    fontWeight: FontWeight.w800,
                    color: tagColor,
                    height: 1.1)),
          ),
          SizedBox(height: 5 * s),
          Container(
            width: 58 * s,
            height: 58 * s,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFF8EC),
              border: Border.all(color: N2.line),
            ),
            child: icon,
          ),
          SizedBox(height: 5 * s),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name,
                style: TextStyle(
                    fontSize: 14 * s,
                    fontWeight: FontWeight.w800,
                    color: N2.ink,
                    height: 1.2)),
          ),
          SizedBox(height: 3 * s),
          Expanded(
            child: Text(desc,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.clip,
                style: TextStyle(
                    fontSize: 10 * s,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: desc.contains('칸이에요!') ? _fireLine : _labelInk)),
          ),
        ],
      ),
    );

    final tile = SizedBox(
      width: width,
      height: h + 6 * s,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 카드 두께 (뒤에 깔린 갈색)
          Positioned(
            left: 0,
            right: 0,
            top: 6 * s,
            height: h,
            child: DecoratedBox(
              decoration: BoxDecoration(
                  color: _wood, borderRadius: BorderRadius.circular(14 * s)),
            ),
          ),
          Positioned(left: 0, top: 0, child: face),
          if (card.type == BattleCardType.move && !spinning)
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                width: 24 * s,
                height: 24 * s,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text('${index + 1}',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13 * s,
                        fontWeight: FontWeight.w900,
                        height: 1)),
              ),
            ),
        ],
      ),
    );

    return Opacity(
      opacity: spinning ? .55 : 1,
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
