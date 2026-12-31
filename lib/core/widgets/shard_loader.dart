import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 홀리해빗 조각 모으기 로더 (사용자 zip holyhabit_shard_loader, 2026-12-31)
/// - 스플래시(앱을 켤 때마다)에 씀. 웹 shard_loader.js의 움직임·숫자를 그대로 옮김
/// - 규칙: 늦게 띄우고, 띄웠으면 끝까지 ([delay] 안에 끝나면 안 띄움, 띄웠으면 최소 [minShow])
/// - [ready]가 끝나면 남은 조각이 빨리 붙고 → 빛 + 빛 쓸기 → [onFinish]
///   (사용자 zip 2차 2026-12-31: 반짝이·"완성!" 없음, 끝은 0.9초 페이드로 다음 화면이 드러남
///    → 페이드는 다음 화면 쪽 route에서 (router.dart kFromSplash). 로더는 그동안 뒤에 그대로 있음)
/// - 폰 '애니메이션 줄이기'면 조각이 날아오지 않고 완성된 로고가 바로 보임
class ShardLoader extends StatefulWidget {
  final Future<void> ready;
  final VoidCallback onFinish;
  final Duration delay;
  final Duration minShow;
  const ShardLoader({
    super.key,
    required this.ready,
    required this.onFinish,
    this.delay = Duration.zero,
    this.minShow = const Duration(milliseconds: 1500), // 시안 1.2초 → 1.5초 (사용자 2026-12-31: 너무 늦게 들어가는 게 더 안 좋음)
  });

  @override
  State<ShardLoader> createState() => _ShardLoaderState();
}

// shard_loader.js 맨 위 값 그대로
const _cols = 6, _rows = 2; // 24조각
const _gatherMs = 3600.0; // 보통 속도로 조각이 모이는 시간 (마지막 2개 제외)
const _waitPieces = 2; // 로딩이 길 때 떠서 기다리는 조각 수
const _snapMs = 380.0; // 끝난 뒤 남은 조각이 붙는 시간
const _shineMs = 450.0; // 반짝
const fadeFromSplash =
    Duration(milliseconds: 900); // 다음 화면이 천천히 드러나는 페이드 (FADE_MS)
const _flightMs = 650.0;
const _boxW = 290.0, _boxH = 80.0;
const _logo = 'assets/images/ui/holyhabit_logo.svg';

double _ease(double t) => t < 0
    ? 0
    : t > 1
        ? 1
        : 1 - math.pow(1 - t, 3).toDouble();
double _easeInOut(double t) => t < 0
    ? 0
    : t > 1
        ? 1
        : t < .5
            ? 4 * t * t * t
            : 1 - math.pow(-2 * t + 2, 3) / 2;

class _Shard {
  final List<Offset> poly; // 상자 안 % (0~100)
  final Offset origin; // 돌리는 중심 (%)
  final double dx, dy, rot, br, arrive, phase;
  double k = 1; // 1 = 멀리, 0 = 제자리
  bool placed = false;
  double snapAt = -1; // 붙은 시각 (붙을 때 잠깐 밝아짐)
  double k0 = 1; // 마무리 시작할 때 값
  _Shard(this.poly, this.origin, this.dx, this.dy, this.rot, this.br,
      this.arrive, this.phase);
}

class _ShardLoaderState extends State<ShardLoader>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  ui.Image? _img;
  late final List<_Shard> _shards = _makeShards();
  double _now = 0; // 띄운 뒤 지난 시간(ms)
  bool _visible = false;
  bool _readyDone = false;
  double _finishAt = -1; // 마무리 시작 시각
  double _completeAt = -1; // 다 붙은 시각
  double _fadeAt = -1; // 사라지기 시작한 시각
  bool _finished = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _loadLogo();
    widget.ready.then((_) => _onReady(), onError: (_) => _onReady());
    Future.delayed(widget.delay, () {
      if (!mounted || _finished) return;
      if (_readyDone && widget.delay > Duration.zero)
        return; // delay 안에 끝남 → 안 띄움
      _show();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  Future<void> _loadLogo() async {
    try {
      final info = await vg.loadPicture(const SvgAssetLoader(_logo), null);
      // 상자의 3배 크기로 그려 둠 (선명하게)
      const scale = 3.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.scale(
          _boxW * scale / info.size.width, _boxH * scale / info.size.height);
      c.drawPicture(info.picture);
      final img = await rec
          .endRecording()
          .toImage((_boxW * scale).round(), (_boxH * scale).round());
      info.picture.dispose();
      if (mounted) setState(() => _img = img);
    } catch (_) {
      // 그림을 못 읽으면 글자만 보임
    }
  }

  List<_Shard> _makeShards() {
    var seed = 7;
    double rand() {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    }

    final pts = <List<Offset>>[];
    for (var r = 0; r <= _rows; r++) {
      pts.add([]);
      for (var c = 0; c <= _cols; c++) {
        var x = c / _cols * 100, y = r / _rows * 100;
        if (c > 0 && c < _cols) x += rand() * 12 - 6;
        if (r > 0 && r < _rows) y += rand() * 36 - 18;
        pts[r].add(Offset(x, y));
      }
    }
    final polys = <List<Offset>>[];
    for (var r = 0; r < _rows; r++) {
      for (var c = 0; c < _cols; c++) {
        final a = pts[r][c],
            b = pts[r][c + 1],
            cc = pts[r + 1][c + 1],
            d = pts[r + 1][c];
        if ((r + c) % 2 == 1) {
          polys
            ..add([a, b, cc])
            ..add([a, cc, d]);
        } else {
          polys
            ..add([a, b, d])
            ..add([b, cc, d]);
        }
      }
    }
    for (var i = polys.length - 1; i > 0; i--) {
      final j = (rand() * (i + 1)).floor();
      final t = polys[i];
      polys[i] = polys[j];
      polys[j] = t;
    }
    final n = polys.length, slots = n - _waitPieces;
    const brs = [.78, .86, .94, 1.08, 1.16];
    return [
      for (var i = 0; i < n; i++)
        () {
          final p = polys[i];
          final cx = (p[0].dx + p[1].dx + p[2].dx) / 3,
              cy = (p[0].dy + p[1].dy + p[2].dy) / 3;
          final ang = math.atan2(cy - 50, cx - 50) + (rand() * 1.2 - .6);
          final dist = 70 + rand() * 90;
          final dx = math.cos(ang) * dist;
          final dy = math.sin(ang) * dist * 1.15 + (rand() * 30 - 15);
          final rot = rand() * 180 - 90;
          final br = brs[(rand() * 5).floor()];
          final phase = rand() * 6.28;
          return _Shard(p, Offset(cx, cy), dx, dy, rot, br,
              i < slots ? (i + 1) / slots * _gatherMs : double.infinity, phase);
        }(),
    ];
  }

  void _show() {
    setState(() => _visible = true);
    if (_reduced) {
      for (final s in _shards) {
        s
          ..k = 0
          ..placed = true;
      }
    }
    _ticker.start();
    if (_readyDone) _beginFinish();
  }

  void _onReady() {
    if (!mounted || _readyDone) return;
    _readyDone = true;
    if (!_visible) {
      if (widget.delay > Duration.zero) {
        _finished = true;
        widget.onFinish(); // 띄우기 전에 끝남 → 안 띄우고 바로
      }
      return; // delay 0이면 곧 _show()에서 마무리
    }
    _beginFinish();
  }

  void _beginFinish() {
    if (_finishAt >= 0) return;
    _finishAt = _now;
    for (final s in _shards) {
      s.k0 = s.k;
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1000.0;
    _now = t;
    if (_finishAt < 0) {
      if (!_reduced) {
        for (final s in _shards) {
          if (s.placed) continue;
          if (s.arrive == double.infinity) {
            // 둥실 대기
            final hover = .18 + .04 * math.sin(t / 420 + s.phase);
            s.k = math.min(s.k, 1 - _easeInOut(t / _gatherMs) * (1 - hover));
            continue;
          }
          final p = (t - (s.arrive - _flightMs)) / _flightMs;
          s.k = p <= 0 ? 1 - .06 * math.min(1, t / 600) : 1 - _ease(p);
          if (p >= 1) {
            s
              ..k = 0
              ..placed = true
              ..snapAt = t;
          }
        }
      }
    } else if (_completeAt < 0) {
      var allIn = true;
      var i = 0;
      for (final s in _shards) {
        if (s.placed) continue;
        final p = (t - _finishAt - i * 4) / _snapMs;
        i++;
        s.k = s.k0 * (1 - _ease(p));
        if (p < 1) {
          allIn = false;
        } else {
          s
            ..k = 0
            ..placed = true
            ..snapAt = t;
        }
      }
      if (allIn) {
        _completeAt = t;
        final visible = t;
        final hold =
            math.max(_shineMs, widget.minShow.inMilliseconds - visible);
        _fadeAt = t + hold;
      }
    } else if (t >= _fadeAt && !_finished) {
      _finished = true;
      _ticker.stop();
      widget.onFinish();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _img?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _completeAt >= 0 ? _now - _completeAt : -1.0; // 완성 뒤 지난 시간
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.16),
          radius: .95,
          colors: [
            Color(0xFFFFFDF8),
            Color(0xFFF8F1E6),
            Color(0xFFF0E5D3),
            Color(0xFFE3D3B8)
          ],
          stops: [0, .45, .72, 1],
        ),
      ),
      alignment: Alignment.center,
      child: Opacity(
        opacity: _visible ? 1 : 0,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: _boxW,
            height: _boxH,
            child: Stack(clipBehavior: Clip.none, children: [
              // 바닥 그림자: 한 번만 그리고 가만히 (2026-12-31 폰에서 흐림 효과를 매 프레임 다시 그려 반짝였음)
              // 시안 CSS radial-gradient(ellipse) 그대로 = 원 그라데이션을 세로로 납작하게
              Positioned(
                left: _boxW * .1,
                right: _boxW * .1,
                bottom: -16,
                height: 12,
                child: const RepaintBoundary(child: _Ground()),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _ShardPainter(
                    img: _img,
                    shards: _shards,
                    now: _now,
                    complete: c,
                    waiting: _finishAt < 0,
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 34),
          SizedBox(height: 40, width: 260, child: _caption(c)),
        ]),
      ),
    );
  }

  // 아래 글자 = "홀리 조각 모으는 중" + 점 3개 통통 (시안 그대로, 테두리 없음, "완성!" 없음)
  Widget _caption(double c) {
    Widget dot(int i) {
      final ph = ((_now / 1200) - i * .125) % 1.0;
      final up = c < 0 && ph < .3 ? math.sin(ph / .3 * math.pi) : 0.0;
      return Transform.translate(
        offset: Offset(0, -4 * up),
        child: Opacity(
            opacity: .35 + .65 * up, child: const Text('.', style: _waitStyle)),
      );
    }

    return Center(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Text('홀리 조각 모으는 중', style: _waitStyle),
        dot(0),
        dot(1),
        dot(2),
      ]),
    );
  }
}

class _Ground extends StatelessWidget {
  const _Ground();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: box.maxWidth,
            height: box.maxWidth,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: .5,
                  colors: [Color(0x475A3A20), Color(0x005A3A20)],
                  stops: [0, .7],
                ),
              ),
            ),
          ),
        ),
      );
}

const _waitStyle = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF5A3A20));

class _ShardPainter extends CustomPainter {
  final ui.Image? img;
  final List<_Shard> shards;
  final double now, complete; // complete: 완성 뒤 지난 시간(ms), -1 = 아직
  final bool waiting;
  _ShardPainter(
      {required this.img,
      required this.shards,
      required this.now,
      required this.complete,
      required this.waiting});

  static ColorFilter _bright(double b) => ColorFilter.matrix(<double>[
        b, 0, 0, 0, 0, //
        0, b, 0, 0, 0,
        0, 0, b, 0, 0,
        0, 0, 0, 1, 0,
      ]);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final image = img;
    if (image == null) return;
    final src =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final dst = Offset.zero & size;

    if (complete < 0) {
      for (final s in shards) {
        final k = s.k;
        final bob = waiting && s.arrive == double.infinity
            ? math.sin(now / 300 + s.phase) * 3
            : 0.0;
        final ox = s.origin.dx / 100 * w, oy = s.origin.dy / 100 * h;
        canvas.save();
        canvas.translate(s.dx * k, s.dy * k + bob);
        canvas.translate(ox, oy);
        canvas.rotate(s.rot * k * math.pi / 180);
        final sc = 1 - .25 * k;
        canvas.scale(sc, sc);
        canvas.translate(-ox, -oy);
        final path = Path()
          ..addPolygon(
              [for (final p in s.poly) Offset(p.dx / 100 * w, p.dy / 100 * h)],
              true);
        // 날아오는 동안 그림자
        if (k > .02) {
          canvas.save();
          canvas.translate(0, 6 * k);
          canvas.drawPath(
              path,
              Paint()
                ..color = Color.fromRGBO(90, 58, 32, .35 * k)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
          canvas.restore();
        }
        canvas.clipPath(path);
        var b = k > .02 ? 1 + (s.br - 1) * k : 1.0;
        if (s.snapAt >= 0 && now - s.snapAt < 250)
          b *= 1 + .3 * (1 - (now - s.snapAt) / 250); // 붙는 순간 반짝
        canvas.drawImageRect(
            image,
            src,
            dst,
            Paint()
              ..colorFilter = _bright(b)
              ..filterQuality = FilterQuality.medium);
        canvas.restore();
      }
      return;
    }

    // ── 완성: 빛 + 통짜 로고 + 위 밝게·아래 어둡게 + 빛 쓸기
    final g = (complete / _shineMs).clamp(0.0, 1.0);
    final glow = g < .4 ? 14 * (g / .4) : 14 - 8 * ((g - .4) / .6);
    final glowA = g < .4 ? .95 * (g / .4) : .95 - .45 * ((g - .4) / .6);
    canvas.saveLayer(
        dst.inflate(30),
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
              sigmaX: glow / 2 + .1, sigmaY: glow / 2 + .1));
    canvas.drawImageRect(
        image,
        src,
        dst,
        Paint()
          ..colorFilter = ColorFilter.mode(
              Color.fromRGBO(255, 200, 90, glowA), BlendMode.srcIn));
    canvas.restore();

    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
        image,
        src,
        dst,
        Paint()
          ..colorFilter = _bright(
              g < .4 ? 1 + .12 * (g / .4) : 1.12 - .12 * ((g - .4) / .6)));
    canvas.drawRect(
        dst,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x47FFFFFF),
              Color(0x00FFFFFF),
              Color(0x005A280A),
              Color(0x385A280A)
            ],
            stops: [0, .38, .55, 1],
          ).createShader(dst));
    // 빛 쓸기 0.4초
    final sw = (complete / 400).clamp(0.0, 1.0);
    if (sw < 1) {
      final e = sw < .5 ? 2 * sw * sw : 1 - math.pow(-2 * sw + 2, 2) / 2;
      final x = (-1.2 + 2.4 * e) * w;
      canvas.drawRect(
          dst,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..shader = const LinearGradient(
              begin: Alignment(-1, -.18),
              end: Alignment(1, .18),
              colors: [Color(0x00FFFFFF), Color(0xD9FFFFFF), Color(0x00FFFFFF)],
              stops: [.3, .5, .7],
            ).createShader(Rect.fromLTWH(x, 0, w, h)));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShardPainter old) => true;
}
