import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/planet_provider.dart';
import '../../../data/models/planet_model.dart';
import 'planet_detail_screen.dart';
import '../../currency/provider/currency_provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/visible_frame_timer.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../core/widgets/max_width.dart';

/// 모험 (2026-12-06 시안 N2): 밝은 배경, 행성 뒤 분홍 빛·고리·꽃잎, 나무 이름판, 주황 탐험하기
class PlanetScreen extends StatefulWidget {
  const PlanetScreen({super.key});

  @override
  State<PlanetScreen> createState() => _PlanetScreenState();
}

class _PlanetScreenState extends State<PlanetScreen> {
  final PageController _pageController = PageController(viewportFraction: 0.85);
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PlanetProvider>().loadPlanets();
      context.read<CurrencyProvider>().load();
    });
    _pageController.addListener(() {
      final page = _pageController.page?.round() ?? 0;
      if (page != _currentPage) setState(() => _currentPage = page);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _open(PlanetModel planet) {
    if (!planet.unlocked) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('앞 행성의 마지막 스테이지를 이기면 열려요.')));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlanetDetailScreen(planet: planet)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PlanetProvider>();

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: N2.radialBg),
      child: MaxSafeArea(
        bottom: false,
        child: Column(
          children: [
            const N2Header(title: '행성 선택'),
            Expanded(
              child: provider.isLoading
                  ? const Center(child: CircularProgressIndicator(color: N2.ink))
                  : provider.planets.isEmpty
                      ? _buildEmpty()
                      : _buildCarousel(provider.planets),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarousel(List<PlanetModel> planets) {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: planets.length,
            itemBuilder: (context, i) {
              final planet = planets[i];
              final isActive = i == _currentPage;
              return AnimatedScale(
                scale: isActive ? 1.0 : 0.85,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  opacity: isActive ? 1.0 : 0.5,
                  duration: const Duration(milliseconds: 300),
                  child: _PlanetPage(
                    planet: planet,
                    index: i,
                    isActive: isActive,
                    onOpen: () => _open(planet),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(planets.length, (i) {
            final isActive = i == _currentPage;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: isActive ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: isActive ? N2.ink : const Color(0xFFD9C7AA),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildEmpty() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('🌍', style: TextStyle(fontSize: 64)),
          SizedBox(height: 16),
          Text('아직 행성이 없습니다.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: N2.ink)),
          SizedBox(height: 8),
          Text('곧 새로운 행성이 추가될 예정이에요.', style: TextStyle(color: N2.inkSub)),
        ],
      ),
    );
  }
}

/// 행성 한 장: 그림(+분홍 효과) / 이름판 / 테마 / 구역 수 / 탐험하기
class _PlanetPage extends StatelessWidget {
  final PlanetModel planet;
  final int index;
  final bool isActive;
  final VoidCallback onOpen;
  const _PlanetPage(
      {required this.planet, required this.index, required this.isActive, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onOpen,
            child: PressBounce(
              style: PressStyles.card,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isActive) const Positioned.fill(child: _PinkAura()),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Opacity(
                      opacity: planet.unlocked ? 1 : 0.35,
                      child: _PlanetImage(
                          index: index, imageKey: planet.imageKey, isActive: isActive, name: planet.name),
                    ),
                  ),
                  if (!planet.unlocked)
                    Container(
                      width: 76,
                      height: 76,
                      decoration: N2.box(radius: 38),
                      child: const Icon(Icons.lock_rounded, size: 36, color: N2.ink),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // 나무 이름판
        SizedBox(
          width: 230,
          height: 66,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: N2.svg(N2.nameplateSvg, 230)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 22, 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(planet.name,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          color: N2.ink)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // 행성 분위기 (DB planets.theme). 비어 있으면 안 보임
        if ((planet.theme ?? '').trim().isNotEmpty) ...[
          Text(planet.theme!.trim(),
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: N2.inkSub)),
          const SizedBox(height: 10),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: N2.chip,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
              planet.unlocked
                  ? '스테이지 ${planet.clearedCount} / ${planet.stages.length} 깸'
                  : '앞 행성을 깨면 열려요',
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: N2.ink)),
        ),
        const SizedBox(height: 24),
        // 탐험하기 (자리는 늘 차지해서 옆 행성으로 넘길 때 높이가 안 바뀜)
        Visibility(
          visible: isActive,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: PressBounce(
            style: PressStyles.wood,
            child: GestureDetector(onTap: onOpen, child: const _ExploreButton()),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// 주황 알약 버튼 + 왼쪽 나침반
class _ExploreButton extends StatelessWidget {
  const _ExploreButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      height: 62,
      padding: const EdgeInsets.fromLTRB(8, 0, 22, 0),
      decoration: N2.box(
        gradient: N2.orangeGradient,
        radius: 31,
        shadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 3))],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFAD96E), Color(0xFFF4C542), Color(0xFFF4C542)],
                stops: [0, 0.55, 1],
              ),
              border: Border.all(color: N2.line),
              boxShadow: const [
                BoxShadow(color: Color(0xFFC99A1E), offset: Offset(0, 2)),
              ],
            ),
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFF6E8),
                border: Border.all(color: N2.line),
              ),
              child: N2.svg(N2.compassNeedleSvg, 22),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('탐험하기',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                    color: N2.ink)),
          ),
        ],
      ),
    );
  }
}

/// 행성 뒤 분홍 빛(숨쉬기) + 퍼지는 고리 + 올라가는 꽃잎 + 반짝이 (시안 CSS 애니메이션)
class _PinkAura extends StatefulWidget {
  const _PinkAura();

  @override
  State<_PinkAura> createState() => _PinkAuraState();
}

class _PinkAuraState extends State<_PinkAura> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _AuraPainter(_c)),
      ),
    );
  }
}

class _AuraPainter extends CustomPainter {
  final Animation<double> anim;
  _AuraPainter(this.anim) : super(repaint: anim);

  // 시안의 꽃잎 10장: x(340 기준), 가로, 세로, 색, 주기(초), 시작 지연(초)
  static const _petals = <List<num>>[
    [185, 9, 6, 0xFFFF8FB8, 5.7, -6.7],
    [207, 12, 8, 0xFFFF8FB8, 4.7, -3.4],
    [64, 11, 7, 0xFFF25C92, 5.8, -5.3],
    [50, 14, 9, 0xFFFF8FB8, 6.2, -0.4],
    [223, 8, 5, 0xFFFF6FA3, 7.4, -6.7],
    [168, 11, 7, 0xFFFFB3CF, 4.9, -6.2],
    [306, 14, 9, 0xFFFF6FA3, 6.5, -6.3],
    [210, 8, 5, 0xFFFF8FB8, 6.1, -6.6],
    [125, 11, 7, 0xFFFFB3CF, 6.5, -4.0],
    [258, 12, 8, 0xFFFF6FA3, 7.3, -4.5],
  ];

  // 반짝이: x, y, 시작 지연(초)
  static const _sparks = <List<double>>[
    [40, 60, 0],
    [290, 40, -0.8],
    [300, 210, -1.6],
    [30, 220, -2.2],
    [170, 10, -1.1],
  ];

  /// 한 주기(0~1) → 0..1..0 (cos)
  static double _wave(double cycles) => 0.5 - 0.5 * math.cos(cycles * 2 * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    final sec = anim.value * 60;
    final c = size.center(Offset.zero);
    final k = math.min(size.width / 340, size.height / 300); // 시안 340×300 칸 기준

    // 빛: 3초 주기, 0.9 ↔ 1.08배
    final g = _wave(sec / 3);
    final glowR = 165 * k * (0.9 + 0.18 * g);
    final glowOp = 0.75 + 0.25 * g;
    canvas.drawCircle(
      c,
      glowR,
      Paint()
        ..shader = RadialGradient(colors: [
          Color.fromRGBO(255, 120, 170, 0.55 * glowOp),
          Color.fromRGBO(255, 150, 190, 0.25 * glowOp),
          const Color.fromRGBO(255, 180, 210, 0),
        ], stops: const [0, 0.4, 0.7])
            .createShader(Rect.fromCircle(center: c, radius: glowR)),
    );

    // 고리: 2.6초마다 0.6 → 1.55배로 퍼지며 사라짐
    final r = (sec % 2.6) / 2.6;
    final ringT = 1 - (1 - r) * (1 - r);
    canvas.drawCircle(
      c,
      110 * k * (0.6 + 0.95 * ringT),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Color.fromRGBO(255, 111, 163, 0.45 * (1 - ringT)),
    );

    final left = c.dx - 170 * k;
    final top = c.dy - 150 * k;

    // 꽃잎 (아래 → 위로 흔들리며)
    for (final p in _petals) {
      final dur = p[4].toDouble();
      var t = ((sec - p[5]) % dur) / dur;
      if (t < 0) t += 1;
      double dx, dy, rot;
      if (t < 0.5) {
        final u = t / 0.5;
        dx = 18 * u;
        dy = 300 - 150 * u;
        rot = 160 * u;
      } else {
        final u = (t - 0.5) / 0.5;
        dx = 18 - 28 * u;
        dy = 150 - 180 * u;
        rot = 160 + 180 * u;
      }
      final op = t < 0.15 ? t / 0.15 : (t > 0.85 ? (1 - t) / 0.15 : 1.0);
      canvas.save();
      canvas.translate(left + (p[0] + dx) * k, top + dy * k);
      canvas.rotate(rot * math.pi / 180);
      final w = p[1] * k, h = p[2] * k;
      final path = Path()
        ..moveTo(-w / 2, h / 2)
        ..quadraticBezierTo(-w / 2, -h / 2, w / 2, -h / 2)
        ..quadraticBezierTo(w / 2, h / 2, -w / 2, h / 2)
        ..close();
      canvas.drawPath(path, Paint()..color = Color(p[3].toInt()).withOpacity(op));
      canvas.restore();
    }

    // 반짝이 (마름모)
    for (final s in _sparks) {
      final v = _wave((sec - s[2]) / 2.2);
      final sz = 7 * k * (0.2 + 0.8 * v);
      final p = Offset(left + (s[0] + 5) * k, top + (s[1] + 5) * k);
      final path = Path()
        ..moveTo(p.dx, p.dy - sz)
        ..lineTo(p.dx + sz, p.dy)
        ..lineTo(p.dx, p.dy + sz)
        ..lineTo(p.dx - sz, p.dy)
        ..close();
      canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFFF8FB8).withOpacity(0.6 * v)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFD6E6).withOpacity(v));
    }
  }

  @override
  bool shouldRepaint(covariant _AuraPainter old) => false;
}

// ── 행성 그림 ──
// 화면에 보이는 순서 1·2·3번째 = 사용자 그림 (n2/planets/planet_N.webp, 2026-12-06)
// 그 뒤 행성은 예전처럼 DB imageKey의 프레임 애니메이션
class _PlanetImage extends StatefulWidget {
  final int index;
  final String? imageKey;
  final bool isActive;
  final String name;
  const _PlanetImage(
      {required this.index, this.imageKey, this.isActive = false, required this.name});

  static const _customCount = 3;

  @override
  State<_PlanetImage> createState() => _PlanetImageState();
}

class _PlanetImageState extends State<_PlanetImage>
    with SingleTickerProviderStateMixin {
  // 가운데 행성만 천천히 위아래로 둥둥
  late final AnimationController _float = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _float.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_PlanetImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_float.isAnimating) {
      _float.repeat(reverse: true);
    } else if (!widget.isActive && _float.isAnimating) {
      _float.stop();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.index >= _PlanetImage._customCount) {
      return _PlanetAnimation(
          imageKey: widget.imageKey, isActive: widget.isActive, name: widget.name);
    }
    final fallback = _PlanetAnimation(
        imageKey: widget.imageKey, isActive: widget.isActive, name: widget.name);
    return AnimatedBuilder(
      animation: _float,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -6 + 12 * Curves.easeInOut.transform(_float.value)),
        child: child,
      ),
      child: Image.asset(
        "assets/images/n2/planets/planet_${widget.index + 1}.webp",
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

// ── 행성 애니메이션 (프레임) ──
class _PlanetAnimation extends StatefulWidget {
  final String? imageKey;
  final bool isActive;
  final String name;
  const _PlanetAnimation({this.imageKey, this.isActive = false, required this.name});

  @override
  State<_PlanetAnimation> createState() => _PlanetAnimationState();
}

class _PlanetAnimationState extends State<_PlanetAnimation>
    with VisibleFrameTimer {
  static const _totalFrames = 13;

  int _frame = 1;
  bool _ascending = true;

  @override
  Duration get frameDuration => const Duration(milliseconds: 150);

  // 가운데 행성만 움직임
  @override
  bool get wantsFrames => widget.isActive;

  @override
  void didUpdateWidget(_PlanetAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) updateFrameTimer();
  }

  @override
  void onFrame() {
    if (_ascending) {
      _frame++;
      if (_frame >= _totalFrames) _ascending = false;
    } else {
      _frame--;
      if (_frame <= 1) _ascending = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.imageKey ?? 'planet1';
    final frameNum = _frame.toString().padLeft(2, '0');
    return Image.asset(
      'assets/images/space/$key/${key}_$frameNum.png',
      fit: BoxFit.contain,
      gaplessPlayback: true,
      // 그림이 아직 없는 행성: 이름을 적은 네모 박스 (임시)
      errorBuilder: (_, __, ___) => Center(
        child: Container(
          width: 200,
          height: 200,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(12),
          decoration: N2.box(radius: 20),
          child: Text('${widget.name}\n(그림 준비 중)',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 18, height: 1.4, fontWeight: FontWeight.w800, color: N2.inkSub)),
        ),
      ),
    );
  }
}
