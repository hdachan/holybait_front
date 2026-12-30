import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'battle_anim_config.dart';

/// 그림 파일 → ui.Image (한 번 읽은 건 다시 쓰기)
class BattleAnimImages {
  static final Map<String, Future<ui.Image?>> _cache = {};

  static Future<ui.Image?> load(String path) => _cache.putIfAbsent(path, () async {
        try {
          final data = await rootBundle.load(path);
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          return (await codec.getNextFrame()).image;
        } catch (_) {
          return null; // 파일이 없으면 그 장은 건너뜀
        }
      });

  static Future<List<ui.Image>> loadAll(List<String> paths) async {
    final list = await Future.wait(paths.map(load));
    return list.whereType<ui.Image>().toList();
  }
}

/// 배틀 화면용 조종 장치: 평소엔 대기(idle) 반복, play()로 장면을 한 번 재생한 뒤 대기로 돌아감
class BattleAnimController {
  static const idleView = 'idle';
  static const deathMs = 900.0;

  String _view = idleView;
  String? _damageText;
  double _t = 0;
  double _deathT = -1; // -1 = 살아 있음
  Completer<void>? _done;

  // 타격감 (2026-12-29): 맞는 순간 잠깐 멈춤 + 번쩍임 + 밀려남 + 파편 + 궤적
  double _impactAt = -1; // 이 장면에서 맞는 시각(ms), -1 = 없음
  double _impactAge = -1; // 맞은 뒤 지난 시간(ms), -1 = 없음
  double _stop = 0; // 남은 멈춤 시간(ms)
  double _power = 1; // 세기 (필살기는 크게)
  int _seed = 0;

  /// 맞은 뒤 지난 시간(ms). 없으면 -1
  double get impactAge => _impactAge;

  /// 멈춤 동안 무대가 좌우로 아주 살짝 떨림 (멈춘 게 아니라 "쾅" 막힌 느낌). 무대 좌표 px
  Offset get stopShake {
    if (_stop <= 0) return Offset.zero;
    final step = (_stop / 15).floor(); // 15ms마다 방향 바뀜
    final m = 4.0 * _power * (_stop / 45).clamp(.4, 1.0);
    return Offset(step.isEven ? m : -m, step % 3 == 0 ? m * .4 : -m * .3);
  }
  double get impactAt => _impactAt;
  double get impactPower => _power;
  int get impactSeed => _seed;
  static const impactMs = 700.0; // 파편이 다 사라지는 시간

  /// 지금 장면의 가장자리 번쩍임 (색, 진하기). 없으면 null — 화면 전체에 칠할 때 씀
  (Color, double)? edgeFlashNow(BattleAnimConfig config) {
    final f = config.views[_view]?.edgeFlash;
    final p = f?.timed.progress(_t);
    if (f == null || p == null) return null;
    final a = f.timed.value * (p < 0.15 ? p / 0.15 : 1 - (p - 0.15) / 0.85);
    return (f.color, a.clamp(0.0, 1.0));
  }

  String get view => _view;
  String? get damageText => _damageText;
  double get t => _t;

  /// 0(그대로) ~ 1(완전히 사라짐)
  double get death => _deathT < 0 ? 0 : (_deathT / deathMs).clamp(0.0, 1.0);

  /// 장면 재생. 끝나면 완료되는 Future
  /// impactMs: 이 시각에 몬스터가 맞음 (멈춤·번쩍임·밀려남·파편, 그 전엔 궤적). power: 세기
  Future<void> play(String view, {String? damageText, double? impactMs, double power = 1}) {
    _finish();
    _view = view;
    _damageText = damageText;
    _t = 0;
    _impactAt = impactMs ?? -1;
    _power = power;
    final c = Completer<void>();
    _done = c;
    return c.future;
  }

  /// 몬스터가 쓰러짐 (서서히 사라짐)
  void die() => _deathT = 0;

  void _finish() {
    final c = _done;
    _done = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  void _advance(double dt, double totalMs) {
    // 맞은 순간 아주 잠깐 전부 멈춤 (히트스톱)
    if (_stop > 0) {
      _stop -= dt;
      if (_stop > 0) return;
      dt = -_stop;
      _stop = 0;
    }
    if (_impactAge >= 0) {
      _impactAge += dt;
      if (_impactAge > impactMs) _impactAge = -1;
    }
    final before = _t;
    _t += dt;
    if (_impactAt >= 0 && before < _impactAt && _t >= _impactAt) {
      _t = _impactAt;
      _impactAge = 0;
      _stop = 45 + 30 * (_power - 1); // 필살기(1.7배)면 약 66ms
      _seed++;
    }
    if (_deathT >= 0) _deathT += dt;
    if (_view != idleView && _t >= totalMs) {
      _view = idleView;
      _damageText = null;
      _t = 0;
      _impactAt = -1; // 대기 장면에서 시간이 다시 이 시각을 지나도 또 맞지 않게
      _finish();
    }
  }

  void dispose() => _finish();
}

/// 장면 하나를 시간에 맞춰 재생하는 무대 (frame-lab과 같은 계산)
/// frames: 역할(monster / slash / claw)별 그림
class BattleAnimStage extends StatefulWidget {
  final BattleAnimConfig config;
  final BattleAnimView view;
  final Map<String, List<ui.Image>> frames;
  final double speed;
  final bool loop; // true면 끝나고 잠깐 쉬었다가 다시
  final String? damageText; // null이면 JSON 값
  final Color background;
  final VoidCallback? onFinished;
  final bool edgeFlash; // false면 가장자리 번쩍임을 무대에 안 칠함 (화면이 따로 칠할 때)

  /// 있으면 장면·데미지 글자는 controller가 정함 (view는 대기 장면 대신 쓰는 기본값)
  final BattleAnimController? controller;

  const BattleAnimStage({
    super.key,
    required this.config,
    required this.view,
    required this.frames,
    this.speed = 1,
    this.loop = true,
    this.damageText,
    this.background = const Color(0xFF1F2A1F),
    this.onFinished,
    this.controller,
    this.edgeFlash = true,
  });

  @override
  State<BattleAnimStage> createState() => _BattleAnimStageState();
}

class _BattleAnimStageState extends State<BattleAnimStage> with SingleTickerProviderStateMixin {
  static const _pauseMs = 400.0; // 반복 사이 쉬는 시간
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _t = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  double _totalOf(BattleAnimView v) => v.totalMs(widget.frames.map((k, l) => MapEntry(k, l.length)));
  double get _total => _totalOf(widget.view);

  void _onTick(Duration now) {
    final dt = math.min(100.0, (now - _last).inMicroseconds / 1000.0);
    _last = now;
    final c = widget.controller;
    if (c != null) {
      final v = widget.config.views[c.view];
      c._advance(dt * widget.speed, v == null ? 0 : _totalOf(v));
      setState(() {});
      return;
    }
    if (_done) return;
    var t = _t + dt * widget.speed;
    if (widget.loop) {
      if (t > _total + _pauseMs) t = 0;
    } else if (t >= _total) {
      t = _total;
      _done = true;
      widget.onFinished?.call();
    }
    setState(() => _t = t);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return CustomPaint(
      painter: BattleAnimPainter(
        config: widget.config,
        view: c == null ? widget.view : (widget.config.views[c.view] ?? widget.view),
        frames: widget.frames,
        t: c?.t ?? _t,
        damageText: c == null ? widget.damageText : c.damageText,
        background: widget.background,
        monsterDeath: c?.death ?? 0,
        impactAge: c?.impactAge ?? -1,
        impactAt: c != null && c.view != BattleAnimController.idleView ? c.impactAt : -1,
        impactPower: c?.impactPower ?? 1,
        impactSeed: c?.impactSeed ?? 0,
        stopShake: c?.stopShake ?? Offset.zero,
        paintEdgeFlash: widget.edgeFlash,
      ),
      size: Size.infinite,
    );
  }
}

class BattleAnimPainter extends CustomPainter {
  static const _roleOrder = ['monster', 'slash', 'claw'];

  final BattleAnimConfig config;
  final BattleAnimView view;
  final Map<String, List<ui.Image>> frames;
  final double t;
  final String? damageText;
  final Color background;
  final double monsterDeath; // 0~1
  final double impactAge; // 맞은 뒤 지난 시간(ms), -1 = 없음
  final double impactAt; // 이 장면에서 맞는 시각(ms), -1 = 없음 (궤적용)
  final double impactPower;
  final int impactSeed;
  final bool paintEdgeFlash;
  final Offset stopShake;

  BattleAnimPainter({
    required this.config,
    required this.view,
    required this.frames,
    required this.t,
    required this.damageText,
    required this.background,
    this.monsterDeath = 0,
    this.impactAge = -1,
    this.impactAt = -1,
    this.impactPower = 1,
    this.impactSeed = 0,
    this.paintEdgeFlash = true,
    this.stopShake = Offset.zero,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final W = config.stageWidth, H = config.stageHeight;
    final k = math.min(size.width / W, size.height / H);
    // 배경·테두리 번쩍임은 무대 밖(위아래 남는 곳)까지 칠함
    final full = Offset.zero & size;
    canvas.save();
    canvas.clipRect(full);
    canvas.saveLayer(full, Paint());
    canvas.drawRect(full, Paint()..color = background);
    canvas.save();
    canvas.translate((size.width - W * k) / 2, (size.height - H * k) / 2);
    canvas.scale(k);
    canvas.translate(stopShake.dx, stopShake.dy);

    // 흔들림
    double sx = 0, sy = 0;
    final shake = view.shake;
    final sp = shake?.progress(t);
    if (shake != null && sp != null) {
      final a = shake.value * (1 - sp);
      sx = math.sin(t * 0.9) * a;
      sy = math.cos(t * 1.3) * a * 0.6;
    }
    canvas.save();
    canvas.translate(W / 2 + sx, H / 2 + sy);
    Offset hitPoint = Offset.zero; // 몬스터 가운데 (궤적·파편 기준)
    double hitSize = 200;

    for (final role in _roleOrder) {
      final layer = view.layers[role];
      final imgs = frames[role];
      if (layer == null || imgs == null || imgs.isEmpty) continue;
      final fi = layer.frameAt(imgs.length, t);
      if (fi < 0) continue;
      final im = imgs[fi];
      final w = layer.size, h = layer.size * im.height / im.width;
      canvas.save();
      canvas.translate(layer.x, layer.y);
      canvas.rotate(layer.rotation * math.pi / 180);
      if (layer.flipX) canvas.scale(-1, 1);
      double alpha = layer.opacity.clamp(0.0, 1.0);
      if (role == 'monster' && monsterDeath > 0) {
        // 쓰러짐: 아래로 내려가며 작아지고 사라짐
        final d = Curves.easeIn.transform(monsterDeath);
        canvas.translate(0, d * 30);
        canvas.scale(1 - d * 0.25);
        alpha *= 1 - d;
      }
      if (role == 'monster') {
        hitPoint = Offset(layer.x, layer.y - h * .08);
        hitSize = w;
        // 맞으면 뒤로 밀려남: 빠르게 밀리고(70ms) 천천히 돌아옴
        final ka = impactAge;
        if (ka >= 0 && ka < 420) {
          final k = ka < 70 ? Curves.easeOut.transform(ka / 70) : 1 - Curves.easeInOut.transform((ka - 70) / 350);
          canvas.translate(0, -16 * impactPower * k);
          canvas.rotate((impactSeed.isEven ? 1 : -1) * .035 * k);
          canvas.scale(1 - .07 * impactPower * k);
        }
      }
      if (role == 'monster') {
        // 몬스터가 다가옴: 빠르게 커지고(35%) 천천히 돌아감(65%)
        final lu = view.lunge;
        final p = lu?.progress(t);
        if (lu != null && p != null) {
          final e = p < 0.35 ? 1 - math.pow(1 - p / 0.35, 3).toDouble() : 1 - _smooth((p - 0.35) / 0.65);
          final s = 1 + (lu.value - 1) * e;
          canvas.scale(s, s);
        }
      }
      canvas.drawImageRect(
        im,
        Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
        Rect.fromLTWH(-w / 2, -h / 2, w, h),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..blendMode = _blend(layer.blend)
          ..color = Color.fromRGBO(255, 255, 255, alpha),
      );
      // 맞는 순간 몬스터가 하얗게 번쩍
      final flash = role == 'monster' ? _flashAlpha() : 0.0;
      if (flash > 0) {
        canvas.drawImageRect(
          im,
          Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
          Rect.fromLTWH(-w / 2, -h / 2, w, h),
          Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = ColorFilter.mode(
                const Color(0xFFFFFFFF).withValues(alpha: flash * alpha), BlendMode.srcATop),
        );
      }
      canvas.restore();
    }

    _paintTrail(canvas, H, hitPoint, hitSize);
    _paintDebris(canvas, hitPoint, hitSize);
    _paintDamage(canvas);
    canvas.restore(); // 흔들림
    canvas.restore(); // 무대 좌표
    if (paintEdgeFlash) _paintEdgeFlash(canvas, size.width, size.height);
    canvas.restore(); // saveLayer
    canvas.restore();
  }

  void _paintDamage(Canvas canvas) {
    final d = view.damage;
    final p = d?.timed.progress(t);
    if (d == null || p == null) return;
    final text = damageText ?? d.text;
    if (text.isEmpty) return;
    final pop = p < 0.12 ? d.popScale - (d.popScale - 1) * (p / 0.12) : 1.0;
    final ease = 1 - math.pow(1 - p, 3).toDouble();
    final alpha = p < 0.6 ? 1.0 : (1 - (p - 0.6) / 0.4).clamp(0.0, 1.0);
    final fs = d.fontSize;

    TextPainter tp(Paint fg) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: 'Paperlogy', fontWeight: FontWeight.w900, fontSize: fs, foreground: fg),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

    canvas.save();
    canvas.translate(d.x, d.y - d.rise * ease);
    canvas.scale(pop, pop);
    final stroke = tp(Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = fs * 0.22
      ..strokeJoin = StrokeJoin.round
      ..color = d.strokeColor.withValues(alpha: alpha));
    final off = Offset(-stroke.width / 2, -stroke.height / 2);
    stroke.paint(canvas, off);
    final fill = tp(Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, off.dy),
        Offset(0, off.dy + stroke.height),
        [
          const Color(0xFFFFF2D6).withValues(alpha: alpha),
          d.color.withValues(alpha: alpha),
          d.color.withValues(alpha: alpha),
        ],
        [0, 0.45, 1],
      ));
    fill.paint(canvas, off);
    canvas.restore();
  }

  void _paintEdgeFlash(Canvas canvas, double W, double H) {
    final f = view.edgeFlash;
    final p = f?.timed.progress(t);
    if (f == null || p == null) return;
    final a = f.timed.value * (p < 0.15 ? p / 0.15 : 1 - (p - 0.15) / 0.85);
    final outer = math.sqrt(W * W + H * H) / 2;
    final inner = math.min(W, H) * 0.25;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, W, H),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(W / 2, H / 2),
          outer,
          [f.color.withValues(alpha: 0), f.color.withValues(alpha: a.clamp(0.0, 1.0))],
          [inner / outer, 1],
        ),
    );
  }

  static double _smooth(double q) => q * q * (3 - 2 * q);

  double _flashAlpha() {
    final a = impactAge;
    if (a < 0 || a > 170) return 0;
    return a < 50 ? .92 : .92 * (1 - (a - 50) / 120);
  }

  // 궤적: 아래(내 쪽)에서 몬스터까지 빛줄기가 날아가고, 맞은 뒤 꼬리가 따라 들어가며 사라짐
  void _paintTrail(Canvas canvas, double H, Offset hit, double size) {
    const lead = 160.0; // 맞기 전 날아가는 시간
    double head, tail, fade = 1;
    if (impactAt >= 0 && impactAge < 0 && t >= impactAt - lead && t < impactAt) {
      head = (t - (impactAt - lead)) / lead;
      tail = math.max(0, head - .5);
    } else if (impactAge >= 0 && impactAge < 130) {
      head = 1;
      tail = .5 + .5 * impactAge / 130;
      fade = 1 - impactAge / 130;
    } else {
      return;
    }
    head = Curves.easeIn.transform(head.clamp(0.0, 1.0));
    final start = Offset(hit.dx + size * (impactSeed.isEven ? -.55 : .55), H / 2 + 20);
    final ctrl = Offset((start.dx + hit.dx) / 2 + size * (impactSeed.isEven ? .5 : -.5), (start.dy + hit.dy) / 2);
    Offset at(double q) => Offset(
          (1 - q) * (1 - q) * start.dx + 2 * (1 - q) * q * ctrl.dx + q * q * hit.dx,
          (1 - q) * (1 - q) * start.dy + 2 * (1 - q) * q * ctrl.dy + q * q * hit.dy,
        );
    const n = 14;
    final wMax = size * .045 * impactPower;
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < n; i++) {
        final q0 = tail + (head - tail) * i / n, q1 = tail + (head - tail) * (i + 1) / n;
        final f = (i + 1) / n; // 머리 쪽일수록 굵고 진함
        canvas.drawLine(
          at(q0),
          at(q1),
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = pass == 0 ? wMax * 2.2 * f : wMax * f
            ..color = (pass == 0 ? const Color(0xFFF8A24A) : const Color(0xFFFFFBEA))
                .withValues(alpha: (pass == 0 ? .45 : .95) * f * fade),
        );
      }
    }
  }

  // 파편: 맞은 곳에서 조각이 튀고 떨어지며 사라짐 + 하얀 고리
  void _paintDebris(Canvas canvas, Offset hit, double size) {
    final age = impactAge;
    if (age < 0) return;
    final s = age / 1000; // 초
    // 고리
    if (age < 230) {
      final q = age / 230;
      canvas.drawCircle(
        hit,
        size * (.12 + .45 * Curves.easeOut.transform(q)) * impactPower,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * .06 * (1 - q) + 1
          ..color = const Color(0xFFFFFFFF).withValues(alpha: .9 * (1 - q)),
      );
    }
    final rnd = math.Random(impactSeed * 7919);
    final count = (12 * impactPower).round();
    const colors = [Color(0xFFFFF6E8), Color(0xFFF8C27C), Color(0xFFFFFFFF), Color(0xFFE8873A)];
    for (var i = 0; i < count; i++) {
      final ang = -math.pi / 2 + (rnd.nextDouble() - .5) * math.pi * 1.7;
      final speed = size * (1.4 + rnd.nextDouble() * 2.2) * (.8 + .2 * impactPower);
      final life = .38 + rnd.nextDouble() * .3;
      final spin = (rnd.nextDouble() - .5) * 18;
      final len = size * (.016 + rnd.nextDouble() * .022);
      final color = colors[rnd.nextInt(colors.length)];
      if (s > life) continue;
      final p = Offset(
        hit.dx + math.cos(ang) * speed * s,
        hit.dy + math.sin(ang) * speed * s + .5 * size * 9 * s * s,
      );
      final a = (1 - s / life).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(ang + spin * s);
      final path = Path()
        ..moveTo(-len, 0)
        ..lineTo(0, -len * .45)
        ..lineTo(len, 0)
        ..lineTo(0, len * .45)
        ..close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: a));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xFF5A3A20).withValues(alpha: a * .6));
      canvas.restore();
    }
  }

  static BlendMode _blend(String b) {
    switch (b) {
      case 'screen':
        return BlendMode.screen;
      case 'lighter':
        return BlendMode.plus;
      case 'multiply':
        return BlendMode.multiply;
      case 'overlay':
        return BlendMode.overlay;
      default:
        return BlendMode.srcOver;
    }
  }

  @override
  bool shouldRepaint(covariant BattleAnimPainter oldDelegate) => true; // 매 프레임 시간이 바뀜
}
