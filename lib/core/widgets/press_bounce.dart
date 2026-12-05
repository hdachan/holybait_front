import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 눌림 효과 모양 (시안). 값은 '누르고 있을 때' 기준이고, 뗄 때는 반대 방향으로 튐
class PressStyle {
  const PressStyle({
    required this.name,
    required this.desc,
    this.scaleX = 0.93,
    this.scaleY = 0.93,
    this.rotateDeg = 0,
    this.dropPx = 0,
    this.boost = 1.0,
    this.release = Curves.easeOutBack,
    this.downMs = 80,
    this.upMs = 260,
  });

  final String name;
  final String desc;

  /// 누를 때 가로·세로 크기 (다르면 찌그러짐: 젤리·슬라임)
  final double scaleX, scaleY;

  /// 누를 때 기울기 (도)
  final double rotateDeg;

  /// 누를 때 아래로 내려가는 거리 (px)
  final double dropPx;

  /// 뗄 때 반대로 튀는 세기 (1 = 누른 만큼, 2 = 두 배로 크게)
  final double boost;

  /// 뗄 때 움직임 (easeOutBack = 한 번 통, elasticOut = 여러 번 출렁)
  final Curve release;

  final int downMs, upMs;

  PressStyle copyWith({double? strength, double? boost, int? downMs, int? upMs}) {
    final k = strength ?? 1;
    double s(double v) => 1 - (1 - v) * k;
    return PressStyle(
      name: name,
      desc: desc,
      scaleX: s(scaleX),
      scaleY: s(scaleY),
      rotateDeg: rotateDeg * k,
      dropPx: dropPx * k,
      boost: boost ?? this.boost,
      release: release,
      downMs: downMs ?? this.downMs,
      upMs: upMs ?? this.upMs,
    );
  }

  static const presets = <PressStyle>[
    PressStyle(name: '기본', desc: '살짝 작아졌다 통 (지금 안)', scaleX: 0.93, scaleY: 0.93, boost: 0.7),
    PressStyle(name: '부드럽게', desc: '조금만, 천천히', scaleX: 0.96, scaleY: 0.96, boost: 0.5,
        release: Curves.easeOut, upMs: 320),
    PressStyle(name: '쫀득', desc: '꾹 들어갔다 쫀득하게', scaleX: 0.88, scaleY: 0.88, boost: 1.2,
        release: ElasticOutCurve(0.5), upMs: 500),
    PressStyle(name: '팝', desc: '떼는 순간 크게 펑', scaleX: 0.9, scaleY: 0.9, boost: 2.5,
        release: Curves.easeOutBack, upMs: 300),
    PressStyle(name: '탱탱볼', desc: '여러 번 통통통', scaleX: 0.85, scaleY: 0.85, boost: 1.5,
        release: ElasticOutCurve(0.35), upMs: 700),
    PressStyle(name: '젤리', desc: '옆으로 퍼지며 눌렸다 출렁', scaleX: 1.08, scaleY: 0.86, boost: 1.3,
        release: ElasticOutCurve(0.4), upMs: 650),
    PressStyle(name: '슬라임', desc: '많이 찌그러지는 젤리', scaleX: 1.16, scaleY: 0.78, boost: 1.5,
        release: ElasticOutCurve(0.45), upMs: 800),
    PressStyle(name: '꾹 버튼', desc: '아래로 쑥 들어갔다 올라옴', scaleX: 0.97, scaleY: 0.94, dropPx: 5,
        boost: 1.0, release: Curves.easeOutBack, upMs: 260),
    PressStyle(name: '흔들', desc: '살짝 기울었다 흔들흔들', scaleX: 0.92, scaleY: 0.92, rotateDeg: -4,
        boost: 1.2, release: ElasticOutCurve(0.35), upMs: 700),
    PressStyle(name: '과하게', desc: '아주 크게 (보상 받기용)', scaleX: 0.8, scaleY: 0.8, boost: 2.0,
        release: ElasticOutCurve(0.4), upMs: 800),
  ];
}

/// 실제 화면에서 쓰는 조합 (2026-11-26 사용자가 미리보기로 보고 추천안대로 결정)
/// - 자주 누르는 것은 튀는 시간 300ms 이하
class PressStyles {
  /// 나무 판 버튼 (select_ui.svg: 탐험하기·착용하기) = 8. 꾹 버튼
  static final wood = PressStyle.presets[7];

  /// 보상 버튼 (받기·뽑기·코인 받기) = 4. 팝
  static final reward = PressStyle.presets[3];

  /// 동그란 버튼 (가방·퀘스트·＋) = 3. 쫀득, 짧게
  static final round = PressStyle.presets[2].copyWith(upMs: 300);

  /// 카드 (행성·이펙트·슬롯) = 1. 기본의 절반 세기
  static final card = PressStyle.presets[0].copyWith(strength: 0.5);

  /// 하단 탭 아이콘 = 쫀득을 작고 짧게
  static final tab = PressStyle.presets[2].copyWith(strength: 0.7, upMs: 300);
}

/// 처음 그려질 때 한 번 '눌렸다 뗀 것처럼' 튐 (하단 탭에서 새로 고른 아이콘)
class PressPop extends StatefulWidget {
  const PressPop({super.key, required this.child, required this.style});
  final Widget child;
  final PressStyle style;

  @override
  State<PressPop> createState() => _PressPopState();
}

class _PressPopState extends State<PressPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, lowerBound: -3, upperBound: 3, value: 0.6);

  @override
  void initState() {
    super.initState();
    _c.animateTo(0, duration: Duration(milliseconds: widget.style.upMs), curve: widget.style.release);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.style;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        var t = _c.value;
        if (t < 0) t *= st.boost;
        final s = 1 + (1 - (st.scaleX + st.scaleY) / 2) * t * 1.5;
        return Transform.scale(scale: s, child: child);
      },
      child: widget.child,
    );
  }
}

/// 눌림 효과: 누르면 [style] 모양으로 눌리고, 떼면 반대로 튀었다가 원래대로
/// - 안의 버튼이 원래 하던 일(onPressed 등)은 그대로. 손가락만 지켜봄
/// - 누른 채로 손가락을 밀면(스크롤) 효과 취소
/// 실제 화면은 PressStyles 조합으로 씀. 시안 비교는 개발용 미리보기(PressDemoScreen)
class PressBounce extends StatefulWidget {
  const PressBounce({
    super.key,
    required this.child,
    this.style = const PressStyle(name: '기본', desc: ''),
    this.haptic = false,
  });

  final Widget child;
  final PressStyle style;

  /// 누를 때 짧은 진동
  final bool haptic;

  @override
  State<PressBounce> createState() => _PressBounceState();
}

class _PressBounceState extends State<PressBounce> with SingleTickerProviderStateMixin {
  // 0 = 평소, 1 = 눌림. 뗄 때 0 아래(음수)로 내려가면 반대로 튐
  late final AnimationController _c =
      AnimationController(vsync: this, lowerBound: -3, upperBound: 3, value: 0);
  Offset? _downAt;
  bool _pressed = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent e) {
    _downAt = e.position;
    _pressed = true;
    if (widget.haptic) HapticFeedback.lightImpact();
    _c.animateTo(1, duration: Duration(milliseconds: widget.style.downMs), curve: Curves.easeOut);
  }

  void _up() {
    if (!_pressed) return;
    _pressed = false;
    _c.animateTo(0,
        duration: Duration(milliseconds: widget.style.upMs), curve: widget.style.release);
  }

  void _cancel() {
    if (!_pressed) return;
    _pressed = false;
    _c.animateTo(0, duration: const Duration(milliseconds: 120), curve: Curves.easeOut);
  }

  void _move(PointerMoveEvent e) {
    final d = _downAt;
    if (d != null && (e.position - d).distance > 12) _cancel(); // 스크롤이면 취소
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.style;
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _cancel(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          var t = _c.value;
          if (t < 0) t *= st.boost; // 튀는 쪽은 세기만큼 키움
          final sx = 1 - (1 - st.scaleX) * t;
          final sy = 1 - (1 - st.scaleY) * t;
          final m = Matrix4.identity()
            ..translate(0.0, st.dropPx * t)
            ..rotateZ(st.rotateDeg * t * math.pi / 180)
            ..scale(sx, sy);
          return Transform(transform: m, alignment: Alignment.center, child: child);
        },
        child: widget.child,
      ),
    );
  }
}
