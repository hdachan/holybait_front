import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../features/planet/widgets/roulette_svgs.dart';

/// 앱 안 작은 로딩 = 도는 조타륜 (2026-12-31)
/// - 규칙 (조각 로더 zip 규칙과 같음): [delay] 안에 끝나면 아예 안 보임 → 짧은 로딩에서 번쩍이지 않게
/// - 그림은 룰렛 조타륜 SVG(roulette_svgs.dart helmTopSvg) 그대로
class HelmLoader extends StatefulWidget {
  final double size;
  final Duration delay;
  const HelmLoader({super.key, this.size = 44, this.delay = const Duration(milliseconds: 400)});

  @override
  State<HelmLoader> createState() => _HelmLoaderState();
}

class _HelmLoaderState extends State<HelmLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _spin =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _show = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (!mounted) return;
      setState(() => _show = true);
      _spin.repeat();
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedOpacity(
        opacity: _show ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        child: _show
            ? RotationTransition(
                turns: _spin,
                child: SvgPicture.string(helmTopSvg, width: widget.size, height: widget.size),
              )
            : const SizedBox(),
      ),
    );
  }
}
