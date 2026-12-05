import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'save_fx_config.dart';

// 운동 저장 이펙트 그리기 — '운동 저장 이펙트 실험실'의 render()를 그대로 옮김
// 실험실 좌표(폭 360, 저장 버튼 윗선 y=580)로 그리고, 화면에는 버튼 위치에 맞춰 키워서 붙임
// 빛 번짐은 흐림(blur) 대신 넓고 옅은 선을 한 겹 더 그려서 표현 (가벼움)

const double labWidth = 360;
const double labButtonTop = 580;
const double _tau = math.pi * 2;

double _cl(double x) => x < 0 ? 0 : (x > 1 ? 1 : x);
double _ease(double x) => 1 - math.pow(1 - _cl(x), 3).toDouble();

/// 실험실과 같은 무작위 수 (seed가 같으면 모양도 같음)
class _Rng {
  late int _s;
  _Rng(int seed) {
    _s = seed % 2147483647;
    if (_s <= 0) _s += 2147483646;
  }
  double call() {
    _s = (_s * 16807) % 2147483647;
    return _s / 2147483647;
  }
}

class _Branch {
  final List<Offset> pts;
  final double t0;
  _Branch(this.pts, this.t0);
}

class _Star {
  final double x, y, s, d, rot, spin;
  final bool gold;
  _Star(this.x, this.y, this.gold, this.s, this.d, this.rot, this.spin);
}

class _Spark {
  final double a, v, len, d;
  final bool fromHit;
  final int bi;
  _Spark(this.a, this.v, this.len, this.d, this.fromHit, this.bi);
}

class _Ray {
  final double a, w, l;
  final bool purple;
  _Ray(this.a, this.w, this.l, this.purple);
}

class _Part {
  final double rx, ra, rv, rs, r, spin, rd;
  final int j;
  _Part(this.rx, this.ra, this.rv, this.rs, this.r, this.spin, this.rd, this.j);
}

/// 번개 모양·별·반짝이·빛줄기·튀는 조각 위치 (재생할 때 한 번 만듦)
class SaveFxShape {
  final List<Offset> main, alt;
  final List<_Branch> branches;
  final List<_Star> stars;
  final List<_Spark> sparks;
  final List<_Ray> rays;
  final List<_Part> parts;

  SaveFxShape._(this.main, this.alt, this.branches, this.stars, this.sparks,
      this.rays, this.parts);

  /// topLab = 화면 맨 위의 실험실 y (화면이 길면 번개가 맨 위에서 시작하도록)
  factory SaveFxShape.build(SaveFxParams p, double topLab) {
    final r = _Rng(p.i('seed', 7) * 9973 + 17);
    final segs = math.max(1, p.i('segments', 16));
    final boltX = p.n('boltX', 185),
        hitX = p.n('hitX', 180),
        hitY = p.n('hitY', 600);
    final jitter = p.n('jitter', 46);
    final y0 = topLab - 30;
    List<Offset> mk() {
      final pts = [Offset(boltX + (r() - 0.5) * 20, y0)];
      for (var j = 1; j < segs; j++) {
        final t = j / segs;
        final x = boltX +
            (hitX - boltX) * t +
            (r() - 0.5) * 2 * jitter * (1 - t * 0.5);
        final y = y0 + (hitY - y0) * t + (r() - 0.5) * 14;
        pts.add(Offset(x, y));
      }
      pts.add(Offset(hitX, hitY));
      return pts;
    }

    final main = mk(), alt = mk();
    final branches = <_Branch>[];
    for (var k = 0; k < p.i('branches'); k++) {
      final at = (segs * (0.25 + 0.45 * r())).floor();
      final sp = main[math.min(at, main.length - 1)];
      final dir = r() > 0.5 ? 1 : -1;
      final pts = [sp];
      var x = sp.dx, y = sp.dy;
      for (var j = 0; j < 4; j++) {
        x += dir * (14 + r() * 22);
        y += 22 + r() * 26;
        pts.add(Offset(x, y));
      }
      branches.add(_Branch(pts, at / segs));
    }
    final stars = <_Star>[];
    void place(bool gold, int n) {
      for (var i = 0; i < n; i++) {
        double x, y;
        var tries = 0;
        do {
          x = 30 + r() * (labWidth - 60);
          y = 230 + r() * (640 - 300);
          tries++;
        } while ((x - hitX).abs() < 50 && tries < 20);
        stars.add(_Star(x, y, gold, p.n('starSize', 16) * (0.6 + r() * 0.8),
            r() * 260, r() * _tau, (r() - 0.5) * 1.4));
      }
    }

    place(true, p.i('goldStars'));
    place(false, p.i('purpleStars'));
    final sparks = List.generate(p.i('sparks'), (_) {
      final a = -math.pi / 2 + (r() - 0.5) * math.pi * 1.5;
      final v = 140 + r() * 260, len = 10 + r() * 14, d = r() * 120;
      final fromHit = r() < 0.7;
      final bi = (r() * (main.length - 2)).floor() + 1;
      return _Spark(a, v, len, d, fromHit, bi);
    });
    final rc = p.i('rayCount', 16);
    final rays = List.generate(rc, (i) {
      final a = -math.pi + (i + 0.5) / rc * math.pi + (r() - 0.5) * 0.12;
      return _Ray(a, 0.03 + r() * 0.05, 0.6 + r() * 0.5, r() < 0.55);
    });
    // 튀는 조각 (실험실 partsOf와 같은 seed)
    final k = p.key;
    final pr = _Rng(k.length * 7919 +
        k.codeUnitAt(0) * 31 +
        (k.length > 1 ? k.codeUnitAt(1) : 0) +
        p.i('seed', 7) * 131);
    final parts = List.generate(
        p.i('pCount'),
        (j) => _Part(
            pr(), pr(), pr(), pr(), pr() * _tau, (pr() - 0.5) * 8, pr(), j));
    return SaveFxShape._(main, alt, branches, stars, sparks, rays, parts);
  }
}

/// 실험실 render() 그대로. 버튼 바깥에만 그리고, 마지막에 버튼 테두리 빛·누른 순간 번쩍을 버튼 위에
class SaveFxPainter extends CustomPainter {
  final SaveFxParams p;
  final SaveFxShape shape;
  final Rect button; // 이 그림판 기준 저장 버튼 자리
  final List<ui.Image> frames; // 배틀 그림 모드일 때만
  final double Function() ms;

  SaveFxPainter({
    required Listenable repaint,
    required this.p,
    required this.shape,
    required this.button,
    required this.frames,
    required this.ms,
  }) : super(repaint: repaint);

  static const _starCols = [
    Color(0xFFFFE066),
    Color(0xFFFF9AD5),
    Color(0xFF8FE3FF),
    Color(0xFFB6FF8F),
    Color(0xFFFFC38A),
    Color(0xFFC9A7FF),
  ];
  static const _heartCols = [
    Color(0xFFFF5C8A),
    Color(0xFFFF8FB1),
    Color(0xFFFF3D6E),
    Color(0xFFFFB3C9),
    Color(0xFFFF6FA0),
  ];

  /// 버튼이 눌린 정도 0~1 (0→60ms 눌림, 220ms까지 돌아옴)
  static double press(double t) =>
      t <= 0 ? 0 : (t < 60 ? t / 60 : _cl(1 - (t - 60) / 160));

  /// 화면 흔들림 (실험실 단위)
  static Offset shakeAt(SaveFxParams p, double t) {
    final hit = p.hitMs, sh = p.n('shake');
    if (sh <= 0 || t <= hit || t >= hit + 260) return Offset.zero;
    final k = 1 - (t - hit) / 260;
    return Offset(math.sin(t * 0.9) * sh * k, math.cos(t * 1.3) * sh * 0.6 * k);
  }

  Color _a(Color c, double a) => c.withValues(alpha: _cl(a));

  @override
  void paint(Canvas canvas, Size size) {
    final t = ms();
    final end = p.totalMs;
    if (t <= 0 || t >= end || size.width <= 0) return;
    final c = p.theme;
    final isBolt = p.isBolt, isPress = p.kind == 'press';
    final hit = p.hitMs;
    final fadeStart = p.n('fadeStartMs', 900);
    final out = t < fadeStart
        ? 1.0
        : _cl(1 - (t - fadeStart) / math.max(1, end - fadeStart));

    // 실험실 좌표로 바꾸기: 폭 360 = 화면 폭, 버튼 윗선 = 580
    final s = size.width / labWidth;
    canvas.save();
    canvas.translate(0, button.top - labButtonTop * s);
    canvas.scale(s);
    final sh = shakeAt(p, t);
    canvas.translate(sh.dx, sh.dy);
    final topLab = labButtonTop - button.top / s;
    final hLab = size.height / s;
    final bx = button.left / s, bw = button.width / s, bh = button.height / s;
    const by = labButtonTop;
    final bCx = bx + bw / 2, bCy = by + bh / 2;
    final bRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, by, bw, bh), const Radius.circular(12));
    final full = Rect.fromLTWH(-40, topLab - 40, labWidth + 80, hLab + 80);
    final hx = isBolt ? p.n('hitX', 180) : p.n('gX', 180);
    final hy = isBolt ? p.n('hitY', 600) : p.n('gY', 595);

    // 이펙트는 버튼 바깥에만 (버튼 테두리선에서 딱 멈춤)
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(full)
      ..addRRect(bRRect));

    // 화면 어둡게 + 아래쪽 색 빛
    final dimA = (p.n('dim') / 100) * _cl(t / 120) * out;
    if (dimA > 0) {
      canvas.drawRect(full, Paint()..color = Color.fromRGBO(8, 4, 20, dimA));
      canvas.drawRect(
          full,
          Paint()
            ..shader = ui.Gradient.radial(Offset(hx, hy + 40), 520,
                [_a(c.tint, 0.75 * dimA), _a(c.tint, 0)]));
    }

    // 저장 버튼 손맛: 테두리에서 빛 고리가 퍼짐
    final ringMs = p.n('ringMs', 520);
    if (p.b('pressRing') && t < ringMs) {
      final q = t / ringMs, pad = 4 + 34 * _ease(q);
      final rr = RRect.fromRectAndRadius(
          Rect.fromLTWH(bx - pad, by - pad, bw + pad * 2, bh + pad * 2),
          Radius.circular(12 + pad));
      canvas.drawRRect(
          rr,
          _stroke(_a(c.outer, 0.3 * (1 - q) * out), 14 * (1 - q) + 4,
              plus: true));
      canvas.drawRRect(
          rr, _stroke(_a(c.mid, (1 - q) * out), 5 * (1 - q) + 1.5, plus: true));
    }

    // 바닥 빛줄기 (부채꼴)
    if (p.b('rays') && t > hit) {
      final q = (t - hit) / 700,
          a = _cl(q / 0.12) * out,
          grow = _ease(q / 0.35);
      if (a > 0) {
        for (final r in shape.rays) {
          final len = p.n('rayLength', 420) * r.l * grow;
          if (len <= 0.5) continue;
          final col = (r.purple && isBolt) ? const Color(0xFFAA78FF) : c.glow;
          final tip =
              Offset(hx + math.cos(r.a) * len, hy + math.sin(r.a) * len);
          final paint = Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.linear(Offset(hx, hy), tip, [
              Color.fromRGBO(255, 245, 220, 0.55 * a),
              _a(col, 0.32 * a),
              _a(col, 0)
            ], [
              0,
              0.35,
              1
            ]);
          canvas.drawPath(
              Path()
                ..moveTo(hx, hy)
                ..lineTo(hx + math.cos(r.a - r.w) * len,
                    hy + math.sin(r.a - r.w) * len)
                ..lineTo(hx + math.cos(r.a + r.w) * len,
                    hy + math.sin(r.a + r.w) * len)
                ..close(),
              paint);
        }
      }
    }

    // 바닥 빛 (닿는 곳)
    final gg = p.n('groundGlow', 70);
    if (t > hit - 20 && gg > 0) {
      final q = (t - hit) / 500;
      final a = (gg / 100) *
          (q < 0.1 ? _cl(q / 0.1 + 0.3) : 1 - 0.45 * _cl((q - 0.1) / 0.9)) *
          out;
      canvas.save();
      canvas.translate(hx, hy);
      canvas.scale(1.9, 0.55);
      canvas.drawCircle(
          Offset.zero,
          130,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(Offset.zero, 130, [
              Color.fromRGBO(255, 255, 240, _cl(a)),
              _a(c.glow, 0.8 * a),
              _a(c.glow, 0)
            ], [
              0,
              0.3,
              1
            ]));
      canvas.restore();
    }

    // 번개
    final boltStart = p.n('boltStartMs', 60);
    if (isBolt && t > boltStart) {
      final grow = _cl((t - boltStart) / p.n('boltGrowMs', 130));
      var a = out;
      if (p.b('flicker') && t > hit && ((t - hit) ~/ 45).isOdd) a *= 0.55;
      final pts = (p.b('restrike') && t > hit + 110 && t < hit + 190)
          ? shape.alt
          : shape.main;
      final w = p.n('boltWidth', 11);
      _glowStroke(canvas, _polyPart(pts, grow), w, c, a);
      for (final b in shape.branches) {
        if (grow <= b.t0) continue;
        _glowStroke(
            canvas,
            _polyPart(b.pts, _cl((grow - b.t0) / (1 - b.t0) * 1.4)),
            w * 0.45,
            c,
            a);
      }
    }

    // 버튼용 모양 / 배틀 그림
    if (isPress && t > boltStart) {
      _drawPress(canvas, t - boltStart, c, out, bx, bw, by, bCx, bCy);
    } else if (!isBolt && t > boltStart && frames.isNotEmpty) {
      final q = (t - boltStart) / p.n('fxMs', 600);
      if (q <= 1) {
        final img =
            frames[math.min(frames.length - 1, (q * frames.length).floor())];
        final sz = p.n('fxSize', 380);
        canvas.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromCenter(
                center: Offset(p.n('fxX', 180), p.n('fxY', 560)),
                width: sz,
                height: sz),
            Paint()
              ..blendMode = BlendMode.screen
              ..filterQuality = FilterQuality.medium
              ..color = Color.fromRGBO(255, 255, 255, out));
      }
    }

    // 반짝이 (나뭇잎 모양 빛)
    if (t > hit) {
      for (final sp in shape.sparks) {
        final q = (t - hit - sp.d) / 650;
        if (q <= 0 || q >= 1) continue;
        final o = (sp.fromHit || !isBolt) ? Offset(hx, hy) : shape.main[sp.bi];
        final d = sp.v * _ease(q);
        canvas.save();
        canvas.translate(
            o.dx + math.cos(sp.a) * d, o.dy + math.sin(sp.a) * d + 40 * q * q);
        canvas.rotate(sp.a);
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset.zero, width: sp.len * 2, height: sp.len * 0.44),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = _a(c.mid, (1 - q) * out));
        canvas.restore();
      }
    }

    // 별
    if (t > hit) {
      for (final st in shape.stars) {
        final q = t - hit - st.d;
        if (q <= 0) continue;
        final pop = q < 160
            ? _ease(q / 160) * 1.25
            : (q < 260 ? 1.25 - 0.25 * ((q - 160) / 100) : 1.0);
        final tw = 0.85 + 0.15 * math.sin(q / 90 + st.rot * 3);
        final Color fill, glow;
        if (!isBolt) {
          fill = st.gold ? c.mid : Colors.white;
          glow = c.outer;
        } else {
          fill = st.gold ? const Color(0xFFFFD96B) : const Color(0xFFA98BFF);
          glow = st.gold ? const Color(0xFFFFB02E) : const Color(0xFF7A4DFF);
        }
        _star(canvas, st.x, st.y - q * 0.015, st.s * pop * tw,
            st.rot + st.spin * q / 1000, fill, glow, out);
      }
    }

    // 번쩍 (화면 전체)
    final fl = p.n('flash');
    if (fl > 0 && t > hit && t < hit + 220) {
      canvas.drawRect(
          full,
          Paint()
            ..color = Color.fromRGBO(
                255, 246, 225, _cl((fl / 100) * (1 - (t - hit) / 220))));
    }
    canvas.restore(); // 버튼 바깥 자르기 끝

    // 버튼은 맨 앞: 누른 순간 하얗게 번쩍, 이펙트가 도는 동안 테두리선이 이펙트 색으로 빛남
    final ring = p.b('pressRing');
    final bs = 1 - (p.n('pressDepth', 6) / 100) * press(t);
    canvas.save();
    canvas.translate(bCx, bCy);
    canvas.scale(bs, bs);
    canvas.translate(-bCx, -bCy);
    if (ring && t < 160)
      canvas.drawRRect(bRRect,
          Paint()..color = Color.fromRGBO(255, 255, 255, 0.55 * (1 - t / 160)));
    final glowA = out * (ring ? 1 : 0.6);
    canvas.drawRRect(bRRect, _stroke(_a(c.outer, glowA * 0.3), 8));
    canvas.drawRRect(bRRect, _stroke(_a(c.mid, glowA), 2.5));
    canvas.restore();

    canvas.restore();
  }

  // ---------- 버튼용 모양 (실험실 drawPress) ----------
  void _drawPress(Canvas canvas, double ms, SaveFxTheme c, double out,
      double bx, double bw, double by, double bCx, double bCy) {
    final sig = p.s('sig'), motif = p.s('motif');
    // 1) 버튼에서 일어나는 일
    if (sig == 'slice') {
      final n = p.i('sCuts', 1);
      for (var i = 0; i < n; i++) {
        final q = (ms - i * p.n('sGapMs')) / p.n('sMs', 300);
        if (q <= 0 || q >= 1) continue;
        final ang =
            (p.b('sAlt') && i.isOdd ? -1 : 1) * p.n('sAngle') * math.pi / 180;
        final oy = (i - (n - 1) / 2) * p.n('sYGap');
        final grow = _ease(q / 0.3), fade = q < 0.4 ? 1.0 : 1 - (q - 0.4) / 0.6;
        final len = bw * p.n('sLen', 124) / 200,
            x0 = -len,
            x1 = -len + 2 * len * grow;
        final th = p.n('sThick', 16) * math.sin(math.pi * _cl(q / 0.8)) + 2,
            mx = (x0 + x1) / 2;
        canvas.save();
        canvas.translate(bCx, by - p.n('sY') + oy);
        canvas.rotate(ang);
        for (final l in [
          (3.0, c.outer, 0.25),
          (1.8, c.outer, 1.0),
          (1.0, c.mid, 1.0),
          (0.4, c.core, 1.0)
        ]) {
          canvas.drawPath(
              Path()
                ..moveTo(x0, 0)
                ..quadraticBezierTo(mx, -th * l.$1, x1, 0)
                ..quadraticBezierTo(mx, th * l.$1 * 0.3, x0, 0),
              Paint()
                ..blendMode = BlendMode.plus
                ..color = _a(l.$2, fade * out * l.$3));
        }
        canvas.restore();
      }
    }
    if (sig == 'shock') {
      for (var i = 0; i < p.i('kRings', 3); i++) {
        final q = (ms - i * p.n('kGapMs')) / p.n('kMs', 360);
        if (q <= 0 || q >= 1) continue;
        final rx = 40 + (p.n('kSize', 300) - 40) * _ease(q);
        final rect = Rect.fromCenter(
            center: Offset(bCx, bCy),
            width: rx * 2,
            height: rx * p.n('kFlat', 0.32) * 2);
        final w = p.n('kThick', 10) * (1 - q) + 2;
        canvas.drawOval(rect,
            _stroke(_a(c.outer, 0.3 * (1 - q) * out), w * 2.6, plus: true));
        canvas.drawOval(rect, _stroke(_a(c.mid, (1 - q) * out), w, plus: true));
      }
    }
    if (sig == 'pillar') {
      final q = ms / p.n('lMs', 600);
      if (q < 1) {
        final grow = _ease(q / 0.3),
            a = (q < 0.5 ? 1 : 1 - (q - 0.5) / 0.5) * out;
        final w = p.n('lWidth', 40) * (0.45 + math.sin(math.pi * _cl(q / 0.8)));
        final top = by - p.n('lHeight', 600) * grow;
        canvas.drawPath(
            Path()
              ..moveTo(bCx - w, by)
              ..quadraticBezierTo(bCx - w * 0.6, (by + top) / 2, bCx, top)
              ..quadraticBezierTo(bCx + w * 0.6, (by + top) / 2, bCx + w, by)
              ..close(),
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.linear(
                  Offset(bCx - w, 0), Offset(bCx + w, 0), [
                _a(c.glow, 0),
                Color.fromRGBO(255, 255, 240, _cl(a)),
                _a(c.glow, 0)
              ], [
                0,
                0.5,
                1
              ]));
      }
    }
    if (sig == 'circle') {
      final q = ms / p.n('cMs', 600);
      if (q < 1) {
        final a = _cl(q / 0.15) * (q < 0.6 ? 1 : 1 - (q - 0.6) / 0.4) * out;
        final k = (0.7 + 0.3 * _ease(q / 0.25)) * p.n('cSize', 190);
        final paint = _stroke(_a(c.mid, a), 5, plus: true);
        canvas.save();
        canvas.translate(bCx, bCy - p.n('cRise', 30) * q);
        canvas.scale(1, p.n('cFlat', 0.32));
        canvas.drawCircle(Offset.zero, k, paint);
        canvas.drawCircle(Offset.zero, k * 0.84, paint);
        canvas.rotate(q * p.n('cSpin', 3));
        for (var j = 0; j < 20; j++) {
          final an = j * _tau / 20;
          canvas.drawLine(
              Offset(math.cos(an) * 0.86 * k, math.sin(an) * 0.86 * k),
              Offset(math.cos(an) * 0.98 * k, math.sin(an) * 0.98 * k),
              paint);
        }
        for (final o in [0.0, math.pi]) {
          final path = Path();
          for (var j = 0; j < 3; j++) {
            final an = o + j * _tau / 3;
            final pt = Offset(math.cos(an) * 0.79 * k, math.sin(an) * 0.79 * k);
            j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(path..close(), paint);
        }
        canvas.restore();
      }
    }
    // 2) 조각: 버튼에서 위로 튐 (불꽃놀이는 하늘로 쏘아 올려 터짐)
    double size(_Part o) => p.n('pSize', 11) * (0.6 + 0.8 * o.rs);
    final parts = shape.parts;
    if (sig == 'firework') {
      final up = p.n('fUpMs', 240), topY = p.n('fTop', 230);
      if (ms < up) {
        final y = by - (by - topY) * _ease(ms / up);
        canvas.drawLine(
            Offset(bCx, y),
            Offset(bCx, math.min(by, y + 120)),
            Paint()
              ..blendMode = BlendMode.plus
              ..strokeWidth = 8
              ..strokeCap = StrokeCap.round
              ..shader = ui.Gradient.linear(Offset(bCx, y),
                  Offset(bCx, y + 120), [_a(c.core, out), _a(c.glow, 0)]));
        canvas.drawCircle(
            Offset(bCx, y),
            18,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = _a(c.outer, 0.35 * out));
        canvas.drawCircle(
            Offset(bCx, y),
            9,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = _a(c.core, out));
      } else {
        final q = (ms - up) / p.n('fMs', 540);
        if (q < 1) {
          final fr = math.max(1.0, p.n('fRadius', 170) * 1.05 * (1 - q));
          canvas.drawCircle(
              Offset(bCx, topY),
              fr,
              Paint()
                ..blendMode = BlendMode.plus
                ..shader = ui.Gradient.radial(Offset(bCx, topY), fr,
                    [Color.fromRGBO(255, 255, 240, out), _a(c.glow, 0)]));
          for (var j = 0; j < parts.length; j++) {
            final o = parts[j];
            final an = j * _tau / parts.length;
            final dd = p.n('fRadius', 170) * _ease(q) * (0.7 + 0.3 * o.rv);
            canvas.save();
            canvas.translate(bCx + math.cos(an) * dd,
                topY + math.sin(an) * dd + p.n('pGravity', 420) * 0.15 * q * q);
            _motif(canvas, motif, size(o), c, j, (1 - q) * out, plus: true);
            canvas.restore();
          }
        }
      }
    } else {
      final life = p.n('pLife', 660);
      for (final o in parts) {
        final q = (ms - o.rd * p.n('pDelay', 90)) / life;
        if (q <= 0 || q >= 1) continue;
        final sec = q * life / 1000;
        final a =
            -math.pi / 2 + (o.ra - 0.5) * p.n('pSpread', 103) * math.pi / 180;
        final v = p.n('pSpeed', 430) * (0.65 + 0.7 * o.rv);
        final x = bCx +
            (o.rx - 0.5) * bw * p.n('pWidth', 80) / 100 +
            math.cos(a) * v * sec;
        final y =
            by - 2 + math.sin(a) * v * sec + p.n('pGravity', 420) * sec * sec;
        canvas.save();
        canvas.translate(x, y);
        if (motif != 'flame' && motif != 'smoke')
          canvas.rotate(o.r + o.spin * sec);
        _motif(canvas, motif, size(o) * (sig == 'pop' ? 1.5 : 1), c, o.j,
            (q < 0.7 ? 1 : 1 - (q - 0.7) / 0.3) * out);
        canvas.restore();
      }
    }
    // 3) 팡: 버튼 위로 큰 별/하트가 튀어나옴
    if (sig == 'pop') {
      final q = ms / p.n('oMs', 420);
      if (q < 1) {
        final pop = p.n('oPop', 1.25);
        final sc = q < 0.3
            ? _ease(q / 0.3) * pop
            : pop - (pop - 1) * _cl((q - 0.3) / 0.2);
        canvas.save();
        canvas.translate(bCx, by - p.n('oY', 40) - 40 * q);
        canvas.scale(sc, sc);
        _motif(canvas, motif, p.n('oSize', 34), c, 0,
            (q < 0.6 ? 1 : 1 - (q - 0.6) / 0.4) * out);
        canvas.restore();
      }
    }
  }

  // ---------- 조각 모양 (실험실 MOTIF) ----------
  void _motif(Canvas canvas, String m, double s, SaveFxTheme c, int j, double a,
      {bool plus = false}) {
    if (a <= 0 || s <= 0) return;
    Paint fill(Color col) => Paint()
      ..color = _a(col, a)
      ..blendMode = plus ? BlendMode.plus : BlendMode.srcOver;
    switch (m) {
      case 'flame':
        canvas.drawPath(
            Path()
              ..moveTo(0, -s * 1.4)
              ..quadraticBezierTo(s, -s * 0.1, 0, s)
              ..quadraticBezierTo(-s, -s * 0.1, 0, -s * 1.4),
            Paint()
              ..blendMode = plus ? BlendMode.plus : BlendMode.srcOver
              ..shader = ui.Gradient.linear(Offset(0, -s * 1.4), Offset(0, s), [
                _a(const Color(0xFFFFF3C0), a),
                _a(c.mid, a),
                _a(c.outer, a)
              ], [
                0,
                0.5,
                1
              ]));
      case 'diamond':
        final path = Path()
          ..moveTo(0, -s * 1.5)
          ..lineTo(s * 0.55, 0)
          ..lineTo(0, s * 1.5)
          ..lineTo(-s * 0.55, 0)
          ..close();
        canvas.drawPath(path, fill(c.core));
        canvas.drawPath(path, _stroke(_a(c.outer, a), 2, plus: plus));
      case 'square':
        canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: s, height: s),
            fill(c.mid));
      case 'star':
        final path = _starPath(s, s * 0.45, 5);
        canvas.drawPath(path, fill(_starCols[j % _starCols.length]));
        canvas.drawPath(
            path,
            _stroke(_a(Colors.white, a), 2.5, plus: plus)
              ..strokeJoin = StrokeJoin.round);
      case 'sparkle':
        canvas.drawPath(_starPath(s * 1.3, s * 0.3, 4), fill(c.mid));
      case 'streak':
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset.zero, width: s * 3.6, height: s * 0.5),
            fill(c.mid));
      case 'smoke':
        canvas.drawCircle(
            Offset.zero,
            s * 1.6,
            Paint()
              ..blendMode = plus ? BlendMode.plus : BlendMode.srcOver
              ..shader = ui.Gradient.radial(
                  Offset.zero, s * 1.6, [_a(c.glow, 0.8 * a), _a(c.glow, 0)]));
      case 'heart':
        final path = _heartPath(s);
        canvas.drawPath(path, fill(_heartCols[j % _heartCols.length]));
        canvas.drawPath(path, _stroke(_a(Colors.white, a), 2.5, plus: plus));
      case 'ember':
        canvas.drawCircle(Offset.zero, s * 0.6, fill(c.mid));
      case 'leaf':
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: s * 2, height: s * 0.9),
            fill(c.mid));
        canvas.drawLine(Offset(-s, 0), Offset(s, 0),
            _stroke(_a(Colors.white, a), 1.5, plus: plus));
    }
  }

  // ---------- 그리기 도우미 ----------
  static Paint _stroke(Color col, double w, {bool plus = false}) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = col
    ..blendMode = plus ? BlendMode.plus : BlendMode.srcOver;

  static Path _polyPart(List<Offset> pts, double f) {
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    final segs = pts.length - 1, upto = f * segs;
    for (var j = 1; j <= segs; j++) {
      if (j - 1 >= upto) break;
      final t = math.min(1.0, upto - (j - 1));
      final a = pts[j - 1], b = pts[j];
      path.lineTo(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);
    }
    return path;
  }

  /// 번개 줄기: 넓고 옅은 선 2겹 + 바깥·가운데·안쪽 3겹
  void _glowStroke(
      Canvas canvas, Path path, double w, SaveFxTheme c, double a) {
    for (final l in [
      (6.0, c.outer, 0.12),
      (4.0, c.outer, 0.25),
      (2.6, c.outer, 1.0),
      (1.4, c.mid, 1.0),
      (0.6, c.core, 1.0)
    ]) {
      canvas.drawPath(
          path,
          _stroke(_a(l.$2, a * l.$3), w * l.$1, plus: true)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }
  }

  void _star(Canvas canvas, double x, double y, double r, double rot,
      Color fill, Color glow, double a) {
    canvas.save();
    canvas.translate(x, y);
    canvas.drawCircle(
        Offset.zero,
        r * 1.8,
        Paint()
          ..shader = ui.Gradient.radial(
              Offset.zero, r * 1.8, [_a(glow, 0.5 * a), _a(glow, 0)]));
    canvas.rotate(rot);
    final path = _starPath(r, r * 0.48, 5);
    canvas.drawPath(path, Paint()..color = _a(fill, a));
    canvas.drawPath(
        path, _stroke(_a(fill, a), r * 0.18)..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  static Path _starPath(double outer, double inner, int k) {
    final path = Path();
    for (var j = 0; j < k * 2; j++) {
      final an = j * math.pi / k - math.pi / 2, q = j.isOdd ? inner : outer;
      final pt = Offset(math.cos(an) * q, math.sin(an) * q);
      j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  static Path _heartPath(double s) => Path()
    ..moveTo(0, s * 0.9)
    ..cubicTo(-s * 1.2, s * 0.1, -s * 0.8, -s * 0.95, 0, -s * 0.35)
    ..cubicTo(s * 0.8, -s * 0.95, s * 1.2, s * 0.1, 0, s * 0.9)
    ..close();

  @override
  bool shouldRepaint(covariant SaveFxPainter old) => false;
}
