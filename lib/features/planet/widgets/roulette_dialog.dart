// 구역 룰렛 (시안 holyhabit_defeat_roulette.zip roulette_helm, 2026-12-30)
// ⚠️ 테스트용: 기획 전이라 보상·코인 없음, 무제한으로 돌려 볼 수 있음. 서버를 부르지 않음
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/widgets/n2.dart';
import 'roulette_svgs.dart';

Future<void> showRouletteDialog(BuildContext context) => showDialog(
      context: context,
      barrierColor: const Color(0x8C2B1A10),
      builder: (_) => const _RouletteDialog(),
    );

// 칸 8개 (맨 위부터 시계 방향)
const _names = ['열매', '조약돌', '경험치 물약', '홀리 얼굴', '열매', '조약돌', '경험치 물약', '홀리 얼굴'];

const _fruitSvg =
    '<svg viewBox="0 0 24 24"><path d="M12 6.4 C12.2 4.6 13.2 3.2 14.8 2.6" fill="none" stroke="#5A3A20" stroke-width="1.6" stroke-linecap="round"/><path d="M12.8 5.6 C14.6 3.6 17.8 3.8 18.8 5 C17.4 6.9 14.6 7.2 12.8 5.6 Z" fill="#5F8A30" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M12 6.6 C7.2 6.2 3.6 9.6 3.6 14 C3.6 18.6 7.4 21.6 12 21.6 C16.6 21.6 20.4 18.6 20.4 14 C20.4 9.6 16.8 6.2 12 6.6 Z" fill="#F39A4C" stroke="#5A3A20" stroke-width="1.6" stroke-linejoin="round"/><path d="M12 6.8 C13.4 9.8 13.4 18 12 21.4 C16.4 21.4 20.2 18.4 20.2 14 C20.2 9.8 16.6 6.6 12 6.8 Z" fill="#DE7A32"/><path d="M12 7 C11.1 10.6 11.1 17.4 12 21.4" fill="none" stroke="#5A3A20" stroke-width="1" stroke-linecap="round"/><ellipse cx="7.6" cy="11.4" rx="1.6" ry="2.2" transform="rotate(25 7.6 11.4)" fill="#FFFFFF" fill-opacity="0.7"/></svg>';
const _pebbleSvg =
    '<svg viewBox="0 0 24 24"><path d="M3.4 14.2 C3.2 10.2 7.6 7.4 12.6 7.6 C17.8 7.8 21 10.6 20.7 14 C20.4 17.6 16.4 19.4 11.8 19.2 C7 19 3.6 17.6 3.4 14.2 Z" fill="#A3B1B4" stroke="#5A3A20" stroke-width="1.6" stroke-linejoin="round"/><path d="M4.4 15.6 C6 17.8 9 18.4 11.8 18.4 C15.6 18.5 19 17.2 19.8 15 C17.6 16.4 14.8 16.8 11.8 16.7 C8.8 16.6 6.2 16.3 4.4 15.6 Z" fill="#83959A"/><path d="M7.4 10.6 C9 9.6 11.2 9.2 13.2 9.3" fill="none" stroke="#FFFFFF" stroke-opacity="0.85" stroke-width="1.5" stroke-linecap="round"/><path d="M17.4 4.2 C16.6 5.4 16.2 6.1 16.2 6.6 a1.2 1.2 0 0 0 2.4 0 C18.6 6.1 18.2 5.4 17.4 4.2 Z" fill="#7FC4E0" stroke="#5A3A20" stroke-width="1"/></svg>';
const _potionSvg =
    '<svg viewBox="0 0 24 24"><path d="M9.5 3h5v2h-1v3.2c3 1 5 3.6 5 6.8a6.5 6.5 0 0 1-13 0c0-3.2 2-5.8 5-6.8V5h-1z" fill="#9BD25C" stroke="#5A3A20" stroke-width="1.2" stroke-linejoin="round"/></svg>';
const _postSvg =
    '<svg viewBox="0 0 70 80"><ellipse cx="35" cy="68" rx="28" ry="11" fill="#5A3A20" opacity=".25"/><path d="M13 64 L35 72 L57 64 L57 58 L35 66 L13 58 Z" fill="#7A5432" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M13 58 L35 50 L57 58 L35 66 Z" fill="#B07E4E" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M27 60 L27 20 L35 16 L35 62 Z" fill="#C88A55" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M35 62 L35 16 L44 20 L44 59 Z" fill="#8C6A4A" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M30 56 L30 24" stroke="#E3B27A" stroke-width="1.6" stroke-linecap="round"/><path d="M24 18 L35 12 L47 18 L35 23 Z" fill="#B07E4E" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/></svg>';
const _rimSvg =
    '<svg viewBox="0 0 320 220"><ellipse cx="160" cy="129" rx="154" ry="81" fill="#2B1A10" opacity="0.18"/><path d="M10 95 L10 121 A150 75 0 0 0 310 121 L310 95 Z" fill="#8C6A4A" stroke="#5A3A20" stroke-width="1.4"/><path d="M10 106.7 A150 75 0 0 0 310 106.7" fill="none" stroke="#5A3A20" stroke-width="1" opacity="0.6"/><path d="M16 99 A144 72 0 0 0 304 99" fill="none" stroke="#FFFFFF" stroke-opacity="0.25" stroke-width="2"/></svg>';

class _RouletteDialog extends StatefulWidget {
  const _RouletteDialog();
  @override
  State<_RouletteDialog> createState() => _RouletteDialogState();
}

// 시안 설정값 그대로
const _spinMs = 4000; // 도는 시간
const _wheelTurns = 5; // 판이 도는 바퀴 수
const _ballTurns = 4; // 구슬이 반대로 도는 바퀴 수
const _helmTurns = 3; // 조타륜이 도는 바퀴 수
const _dragToSpin = 40; // 이만큼(도) 이상 잡고 돌리면 출발

double _easeOut(double t) => 1 - math.pow(1 - t, 3.2).toDouble();

class _RouletteDialogState extends State<_RouletteDialog> with TickerProviderStateMixin {
  final _rand = math.Random();
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: _spinMs))
    ..addListener(_frame)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _onDone();
    });
  // 쉬는 동안 조타륜이 살짝 흔들림 (2.4초, 가운데에서 -8도)
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  // 바늘 톡 (120ms, -16도 → 0)
  late final AnimationController _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));
  // 결과 빛남 (1.2초 × 2번)
  late final AnimationController _win = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  double _wheelAngle = 0, _ballAngle = 180, _ballR = 122, _helmAngle = 0;
  double _w0 = 0, _w1 = 0, _b0 = 0, _b1 = 0, _h0 = 0, _h1 = 0;
  int _lastTick = 0;
  int? _result;
  int _count = 0;

  // 잡고 돌리기
  Offset? _dragCenter;
  double _dragLast = 0, _dragTotal = 0;
  DateTime _dragT0 = DateTime.now();

  bool get _spinning => _spin.isAnimating;
  bool get _idleOn => !_spinning && _dragCenter == null;

  /// dir: 1 = 시계 방향, -1 = 반대. 결과 칸은 무작위 (보상 확률은 기획 뒤에)
  void _start(int dir) {
    if (_spinning) return;
    final index = _rand.nextInt(_names.length);
    // 고른 칸의 가운데가 앞(180도, 바늘 위치)에 오도록
    final target = 180 - (index * 45 + 22.5);
    _w0 = _wheelAngle;
    final base = ((_w0 % 360) + 360) % 360;
    _w1 = _w0 + (((target - base) % 360) + 360) % 360 + 360 * _wheelTurns;
    // 구슬은 반대로 돌다가 앞(180도)에서 멈춤
    _b0 = _ballAngle;
    _b1 = _b0 - 360 * _ballTurns - ((((_b0 - 180) % 360) + 360) % 360);
    _h0 = _helmAngle;
    _h1 = _h0 + dir * 360 * _helmTurns;
    _lastTick = (_w0 / 15).floor();
    setState(() {
      _result = index;
      _count++;
    });
    _win.stop();
    _win.value = 0;
    HapticFeedback.lightImpact();
    _spin.forward(from: 0);
  }

  void _frame() {
    final t = _spin.value;
    _wheelAngle = _w0 + (_w1 - _w0) * _easeOut(t);
    _ballAngle = _b0 + (_b1 - _b0) * _easeOut(math.min(1, t * 1.05));
    _helmAngle = _h0 + (_h1 - _h0) * _easeOut(math.min(1, t * 1.3));
    // 구슬: 마지막 20%에서 바깥 홈(128) → 칸 쪽(118)으로 톡 떨어졌다가 살짝 튐
    _ballR = t < 0.8 ? 128 : 118 + 4 * math.sin(math.min(1, (t - 0.8) / 0.2) * math.pi) * (1 - (t - 0.8) / 0.2);
    // 판이 15도(작은 칸 하나) 지날 때마다 바늘 톡 + 진동
    final k = (_wheelAngle / 15).floor();
    if (k != _lastTick) {
      _lastTick = k;
      _bump.forward(from: 0);
      HapticFeedback.selectionClick();
    }
  }

  void _onDone() {
    HapticFeedback.mediumImpact();
    setState(() {});
    _win.forward(from: 0);
  }

  double _angleOf(Offset p) => math.atan2(p.dy - _dragCenter!.dy, p.dx - _dragCenter!.dx) * 180 / math.pi;

  @override
  void dispose() {
    _spin.dispose();
    _idle.dispose();
    _bump.dispose();
    _win.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = !_spinning && _result != null;
    final msg = _spinning
        ? '돌아가는 중…'
        : done
            ? '${_names[_result!]} 칸에 멈췄어요!'
            : '조타륜을 잡고 휙 돌려요';
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF4E4),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: N2.line),
            boxShadow: const [BoxShadow(color: Color(0x4D2B1A10), blurRadius: 30, offset: Offset(0, 12))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFE3EFCF),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFF49711D)),
              ),
              child: const Text('테스트 · 기획 중',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF3E6317))),
            ),
            const SizedBox(height: 10),
            const Text('구역 룰렛',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -.5, color: N2.ink)),
            const SizedBox(height: 6),
            const Text('보상은 아직 없어요. 돌아가는 모습만 미리 봐요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF7A5A3A))),
            const SizedBox(height: 10),
            Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8EC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: N2.line),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('무제한 테스트',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: N2.ink)),
                Text(' · 돌린 횟수 $_count번',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF7A5A3A))),
              ]),
            ),
            const SizedBox(height: 56),
            FittedBox(child: _board()),
            const SizedBox(height: 10),
            AnimatedBuilder(
              animation: _win,
              builder: (_, child) {
                final g = done ? math.sin(_win.value * 2 * math.pi).abs() : 0.0;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      if (done) BoxShadow(color: const Color(0xFFF3AC51).withOpacity(.35 * g), spreadRadius: 6 * g),
                    ],
                    color: done ? const Color(0xFFFFF8EC) : Colors.transparent,
                  ),
                  child: child,
                );
              },
              child: Text(msg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: done ? 16 : 18,
                      fontWeight: FontWeight.w800,
                      color: done ? const Color(0xFFB5701F) : const Color(0xFF7A5A3A))),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFF6E6), Color(0xFFFDE8C5)]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: N2.line),
                  boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
                ),
                child: const Text('닫기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: N2.ink)),
              ),
            ),
            const SizedBox(height: 10),
            Text(done ? '테스트라 보상은 없어요 · 다시 돌려 볼 수 있어요' : '룰렛 보상은 기획 중이에요',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF9A7A5A))),
          ]),
        ),
      ),
    );
  }

  // 룰렛 전체 (시안 .roulette 320 × 200)
  Widget _board() {
    return SizedBox(
      width: 320,
      height: 200,
      child: AnimatedBuilder(
        animation: Listenable.merge([_spin, _idle, _bump]),
        builder: (_, __) {
          // 쉬는 흔들림: 0 → -8 → 0 도 (ease-in-out)
          final wob = _idleOn ? -8 * Curves.easeInOut.transform(1 - (2 * _idle.value - 1).abs()) : 0.0;
          final bump = _bump.isAnimating ? -16 * (1 - Curves.easeOut.transform(_bump.value)) : 0.0;
          final ba = (_ballAngle - 90) * math.pi / 180;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, top: 0, child: SvgPicture.string(_rimSvg, width: 320, height: 220)),
            // 비스듬히 눕힌 판 (perspective 1200, rotateX 60deg — Flutter는 부호 반대)
            Positioned(
              left: 10,
              top: -55,
              width: 300,
              height: 300,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / 1200)
                  ..rotateX(-60 * math.pi / 180),
                child: Stack(clipBehavior: Clip.none, children: [
                  Transform.rotate(angle: _wheelAngle * math.pi / 180, child: const _Face()),
                  // 판 위에 세운 구슬
                  Positioned(
                    left: 150 + _ballR * math.cos(ba) - 8,
                    top: 150 + _ballR * math.sin(ba) - 8,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..translate(0.0, 0.0, -8.0)
                        ..rotateX(60 * math.pi / 180),
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(
                            center: Alignment(-0.3, -0.4),
                            colors: [Colors.white, Color(0xFFF4EADB), Color(0xFFCDB89A)],
                            stops: [0, .55, 1],
                          ),
                          border: Border.all(color: N2.line),
                          boxShadow: const [BoxShadow(color: Color(0x592B1A10), blurRadius: 2, offset: Offset(0, 2))],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            Positioned(left: 124, top: 34, child: SvgPicture.string(_postSvg, width: 70, height: 80)),
            // 조타륜 (perspective 520, rotateX 42 rotateY -10, 두께 = 어두운 판 4장 + 위 판)
            Positioned(
              left: 100,
              top: -44,
              width: 120,
              height: 120,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: wob * math.pi / 180,
                  child: Stack(children: [
                    for (final z in const [-6.0, -4.5, -3.0, -1.5, 0.0])
                      Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 1 / 520)
                          ..rotateX(-42 * math.pi / 180)
                          ..rotateY(10 * math.pi / 180)
                          ..rotateZ(_helmAngle * math.pi / 180)
                          ..translate(0.0, 0.0, -z),
                        // 손잡이가 120칸 밖으로 살짝 나가서 그림을 140칸으로 (가운데는 같음)
                        child: OverflowBox(
                          minWidth: 140,
                          maxWidth: 140,
                          minHeight: 140,
                          maxHeight: 140,
                          child: SvgPicture.string(z == 0 ? helmTopSvg : helmDarkSvg, width: 140, height: 140),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            // 앞쪽 빨간 바늘 (기준점 15,30)
            Positioned(
              left: 145,
              top: 164,
              child: Transform.rotate(
                angle: bump * math.pi / 180,
                origin: const Offset(0, 13), // 30×34 가운데(15,17) 기준 → (15,30)
                child: SvgPicture.string(pointerSvg, width: 30, height: 34),
              ),
            ),
            // 잡는 곳 (시안 .helm-hit 140 × 160)
            Positioned(
              left: 90,
              top: -54,
              width: 140,
              height: 160,
              child: LayoutBuilder(builder: (ctx, _) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (d) {
                    if (_spinning) return;
                    final box = ctx.findRenderObject() as RenderBox;
                    _dragCenter = box.localToGlobal(const Offset(70, 64));
                    _dragLast = _angleOf(d.globalPosition);
                    _dragTotal = 0;
                    _dragT0 = DateTime.now();
                    setState(() {});
                  },
                  onPanUpdate: (d) {
                    if (_dragCenter == null) return;
                    final a = _angleOf(d.globalPosition);
                    var dd = a - _dragLast;
                    if (dd > 180) dd -= 360;
                    if (dd < -180) dd += 360;
                    _dragLast = a;
                    _dragTotal += dd;
                    setState(() => _helmAngle += dd); // 손을 따라 조타륜이 돎
                  },
                  onPanEnd: (_) => _release(),
                  onPanCancel: _release,
                );
              }),
            ),
          ]);
        },
      ),
    );
  }

  void _release() {
    if (_dragCenter == null) return;
    _dragCenter = null;
    final tap = _dragTotal.abs() < 8 && DateTime.now().difference(_dragT0).inMilliseconds < 400;
    if (_dragTotal.abs() >= _dragToSpin || tap) {
      _start(_dragTotal > 0 ? 1 : -1);
    } else {
      setState(() {});
    }
  }
}

/// 룰렛 판 위 면 (시안 그림 그대로 + 칸 그림 8개)
class _Face extends StatelessWidget {
  const _Face();
  @override
  Widget build(BuildContext context) {
    Widget icon(int i) {
      final a = (i * 45 + 22.5) * math.pi / 180;
      const r = 75.0;
      final x = 150 + r * math.sin(a), y = 150 - r * math.cos(a);
      final kind = i % 4;
      final child = kind == 3
          ? Image.asset('assets/images/n2/nav_character_face.png', width: 34)
          : SvgPicture.string(kind == 0 ? _fruitSvg : (kind == 1 ? _pebbleSvg : _potionSvg),
              width: kind == 2 ? 30 : 32, height: kind == 2 ? 30 : 32);
      return Positioned(
        left: x - 18,
        top: y - 18,
        width: 36,
        height: 36,
        child: Transform.rotate(angle: a, child: Center(child: child)),
      );
    }

    return SizedBox(
      width: 300,
      height: 300,
      child: Stack(children: [
        SvgPicture.string(rouletteFaceSvg, width: 300, height: 300),
        for (var i = 0; i < 8; i++) icon(i),
      ]),
    );
  }
}
