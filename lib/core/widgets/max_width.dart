import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 넓은 화면(폴드 폄·태블릿)에서 내용이 화면 폭 전체로 늘어나지 않게
/// 양옆에 여백을 줘서 최대 폭 안에 가운데로 둠. 폭 600 이하(보통 폰)는 그대로 (2026-12-31)
/// 바탕색은 바깥에서 칠함. 크기 제약(높이 등)은 바꾸지 않고 양옆 여백만 줌
class MaxWidth extends StatelessWidget {
  final Widget child;
  final double max;
  const MaxWidth({super.key, required this.child, this.max = kContentMaxWidth});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final side = math.max(0.0, (w - max) / 2);
    if (side == 0) return child;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: child,
    );
  }
}

/// SafeArea + MaxWidth (화면 바깥 틀에서 SafeArea 대신 씀)
class MaxSafeArea extends StatelessWidget {
  final Widget child;
  final bool top, bottom, left, right;
  final EdgeInsets minimum;
  const MaxSafeArea({
    super.key,
    required this.child,
    this.top = true,
    this.bottom = true,
    this.left = true,
    this.right = true,
    this.minimum = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
        top: top,
        bottom: bottom,
        left: left,
        right: right,
        minimum: minimum,
        child: MaxWidth(child: child),
      );
}

/// Column + MaxWidth (Scaffold body 가 Column 인 화면에서 Column 대신 씀)
class MaxColumn extends StatelessWidget {
  final List<Widget> children;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;
  const MaxColumn({
    super.key,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.mainAxisSize = MainAxisSize.max,
  });

  @override
  Widget build(BuildContext context) => MaxWidth(
        child: Column(
          mainAxisAlignment: mainAxisAlignment,
          crossAxisAlignment: crossAxisAlignment,
          mainAxisSize: mainAxisSize,
          children: children,
        ),
      );
}

/// 내용 최대 폭
const double kContentMaxWidth = 600;
