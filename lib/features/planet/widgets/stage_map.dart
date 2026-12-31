import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 모험 지도 — 점 지형 (시안 holyhabit_map_consent.zip adventure_map_touch, 2026-12-30)
/// - 점이 모인 언덕 위에 스테이지 핀. 스테이지 수에 맞춰 자리를 자동으로 잡음 (늘어나도 그대로)
/// - 핀이 8개를 넘으면 지도가 세로로 길어지고 위아래로 밀어서 봄
/// - 핀 근처를 누르면 그 핀을 고름. 손가락이 닿은 곳은 점이 솟고, 가까운 봉우리가 올라옴
/// - 마지막은 룰렛 자리 (잠김, 점 바퀴)

enum MapPinState { done, now, lock }

class MapPin {
  final String label; // 핀에 적는 글 (1-1, 룰렛 · 2/4)
  final String? selectedLabel; // 골랐을 때 (1-4 · 나뭇잎 몬스터)
  final MapPinState state;
  final bool wheel; // 룰렛
  const MapPin({required this.label, this.selectedLabel, required this.state, this.wheel = false});
}

class StageMap extends StatefulWidget {
  const StageMap({
    super.key,
    required this.pins,
    required this.selected,
    required this.onSelect,
    this.wheelDone = 0,
  });

  final List<MapPin> pins;
  final int selected;
  final ValueChanged<int> onSelect;

  /// 룰렛 바퀴에서 주황으로 칠할 비율 (0~1, 깬 스테이지 / 전체)
  final double wheelDone;

  @override
  State<StageMap> createState() => _StageMapState();
}

// 좌우 자리 (반복). 앞(아래)에서 뒤(위)로 지그재그
const _xs = [-0.38, 0.12, 0.46, 0.04, -0.46, -0.14, 0.32, -0.30, 0.40, -0.06];
const _perScreen = 8; // 한 화면에 핀 8개까지, 넘으면 지도가 길어짐

class _Spot {
  final double x, z, amp;
  const _Spot(this.x, this.z, this.amp);
}

class _Dot {
  final double x, z, h;
  final int j;
  final List<double> w; // 핀마다 가까운 정도 (봉우리 솟을 때)
  _Dot(this.x, this.z, this.h, this.j, this.w);
}

class _StageMapState extends State<StageMap> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<double>(0); // 시간(초)
  final _scroll = ScrollController();

  List<_Spot> _spots = const [];
  List<_Dot> _grid = const [];
  List<double> _boost = const [];
  List<Offset> _pinBase = const [];
  Size _size = Size.zero;
  int _gridFor = -1; // 지형을 만든 핀 수
  bool _scrolledOnce = false;

  // 손가락
  Offset _touch = const Offset(-9999, -9999);
  double _touchK = 0, _touchTarget = 0;
  double _glowX = 0, _glowZ = 0;

  static const _nearR = 90.0; // 핀에 이만큼(px) 가까우면 봉우리가 솟음
  static const _rise = 0.8;
  static const _bumpR = 80.0;
  static const _bumpH = 0.6;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _build(int n) {
    if (_gridFor == n) return;
    _gridFor = n;
    final spots = <_Spot>[];
    // 룰렛은 땅이 아니라 언덕 위 하늘에 떠 있음 (봉우리 없음) → 스테이지 핀만 앞(아래)→뒤(위)로 고르게
    final m = widget.pins.where((p) => !p.wheel).length;
    var k = 0;
    for (var i = 0; i < n; i++) {
      if (widget.pins[i].wheel) {
        spots.add(const _Spot(0, 1.2, 0));
        continue;
      }
      final z = m == 1 ? 0.5 : 0.10 + 0.76 * k / (m - 1);
      spots.add(_Spot(_xs[k % _xs.length], z, 0.38 + (i == widget.selected ? 0.17 : 0)));
      k++;
    }
    _spots = spots;
    final scale = math.max(1.0, n / _perScreen);
    const nx = 64;
    final nz = (44 * scale).round();
    final grid = <_Dot>[];
    for (var j = 0; j < nz; j++) {
      for (var i = 0; i < nx; i++) {
        final x = -1.05 + 2.1 * i / (nx - 1), z = 1 - j / (nz - 1);
        final b = _bowl(x, z);
        final w = [for (final s in spots) math.exp(-((x - s.x) * (x - s.x) + (z - s.z) * (z - s.z)) / 0.016) * b];
        grid.add(_Dot(x, z, _baseHeight(x, z), j, w));
      }
    }
    _grid = grid;
    _boost = List.filled(n, 0);
    _pinBase = List.filled(n, Offset.zero);
    final s = spots.isEmpty ? const _Spot(0, .5, 0) : spots[widget.selected.clamp(0, n - 1)];
    _glowX = s.x;
    _glowZ = s.z;
  }

  double _bowl(double x, double z) {
    final d = math.sqrt((x / 0.95) * (x / 0.95) + ((z - 0.5) / 0.62) * ((z - 0.5) / 0.62));
    return math.max(0, 1 - math.pow(d, 2.2).toDouble());
  }

  double _baseHeight(double x, double z) {
    final b = _bowl(x, z);
    var h = b * 0.35 + 0.06 * math.sin(x * 9 + z * 4) * b + 0.05 * math.sin(z * 13 - x * 3) * b;
    for (final s in _spots) {
      h += s.amp * math.exp(-((x - s.x) * (x - s.x) + (z - s.z) * (z - s.z)) / 0.012) * b;
    }
    return h;
  }

  /// (x, z, 높이) → 화면 자리 + 가까운 정도 p (앞 1 ~ 뒤 .42)
  (double, double, double) _project(double x, double z, double h) {
    final w = _size.width, hh = _size.height;
    final p = 0.42 + 0.58 * (1 - z);
    final sy0 = hh * 0.30 + math.pow(1 - z, 1.2) * hh * 0.64; // 위쪽은 룰렛이 뜨는 하늘
    final sc = w / 390;
    return (w / 2 + x * 300 * p * sc, sy0 - h * 120 * p * sc, p);
  }

  /// 하늘의 룰렛 바퀴: 가운데 위, 천천히 둥둥 (가운데 x, 가운데 y, 반지름 x·y, 크기)
  (double, double, double, double, double) _wheel(double time) {
    final sc = _size.width / 390;
    final hh = _size.height / math.max(1.0, widget.pins.length / _perScreen);
    const wp = 0.62;
    final cy = math.max(34.0, hh * 0.10) + 4 * math.sin(time * 1.6);
    return (_size.width / 2, cy, 72 * wp * sc, 24 * wp * sc, wp);
  }

  void _tick(Duration t) {
    if (_spots.isEmpty || _size == Size.zero) return;
    _touchK += (_touchTarget - _touchK) * 0.12;
    final sel = _spots[widget.selected.clamp(0, _spots.length - 1)];
    _glowX += (sel.x - _glowX) * 0.12;
    _glowZ += (sel.z - _glowZ) * 0.12;
    for (var i = 0; i < _spots.length; i++) {
      final dist = (_touch - _pinBase[i]).distance;
      final near = _touchK > 0.05 ? math.max(0.0, 1 - dist / _nearR) * _touchK : 0.0;
      final target = widget.pins[i].wheel ? 0.0 : math.max(near, i == widget.selected ? 0.35 : 0.0);
      _boost[i] += (target - _boost[i]) * 0.1;
    }
    _frame.value = t.inMicroseconds / 1e6;
  }

  void _setTouch(Offset p) {
    _touch = p;
    _touchTarget = 1;
  }

  void _release() => _touchTarget = 0;

  void _tapAt(Offset p) {
    var best = -1;
    var bd = _nearR;
    for (var i = 0; i < _pinBase.length; i++) {
      final d = (p - _pinBase[i]).distance;
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    if (best >= 0) widget.onSelect(best);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.pins.length;
    return LayoutBuilder(builder: (context, c) {
      final scale = math.max(1.0, n / _perScreen);
      final size = Size(c.maxWidth, c.maxHeight * scale);
      if (size != _size) _size = size;
      _build(n);
      // 핀이 많아 지도가 길면 고른 핀이 보이게 처음 한 번 내려 둠
      if (!_scrolledOnce && scale > 1) {
        _scrolledOnce = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_scroll.hasClients || _spots.isEmpty) return;
          final s = _spots[widget.selected.clamp(0, n - 1)];
          final y = _project(s.x, s.z, 0).$2 - c.maxHeight * .55;
          _scroll.jumpTo(y.clamp(0.0, _scroll.position.maxScrollExtent));
        });
      }
      final map = Listener(
        onPointerDown: (e) => _setTouch(e.localPosition),
        onPointerMove: (e) => _setTouch(e.localPosition),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tapAt(d.localPosition),
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: ValueListenableBuilder<double>(
              valueListenable: _frame,
              builder: (_, time, __) => Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: CustomPaint(painter: _DotsPainter(this, time))),
                ..._pins(time),
              ]),
            ),
          ),
        ),
      );
      if (scale <= 1) return map;
      return SingleChildScrollView(controller: _scroll, child: map);
    });
  }

  List<Widget> _pins(double time) {
    final out = <Widget>[];
    final nz = _grid.isEmpty ? 44 : _grid.last.j + 1;
    // 이름표 자리(가운데 x, 위 y, 폭). 앞(아래) 핀부터 놓고, 뒤 핀 이름표가 겹치면 막대를 길게 해서 위로 올림
    final placed = <Rect>[];
    final hasWheel = widget.pins.any((p) => p.wheel);
    for (var i = 0; i < _spots.length; i++) {
      final pin = widget.pins[i];
      if (pin.wheel) {
        final (wx, wy, rx, _, _) = _wheel(time);
        _pinBase[i] = Offset(wx, wy);
        out.add(Positioned(
          left: wx + rx + 8,
          top: wy - 14,
          child: _WheelTag(label: pin.label, selected: i == widget.selected, onTap: () => widget.onSelect(i)),
        ));
        continue;
      }
      final s = _spots[i];
      final base = _baseHeight(s.x, s.z);
      final b0 = _project(s.x, s.z, base);
      _pinBase[i] = Offset(b0.$1, b0.$2);
      final pr = _project(s.x, s.z, base + _rise * _boost[i] + 0.012 * math.sin(time * 1.8 - (1 - s.z) * (nz - 1) * 0.35));
      final selected = i == widget.selected;
      var l = 44 * pr.$3 + 18;
      final text = selected && pin.selectedLabel != null ? pin.selectedLabel! : pin.label;
      final w = text.length * (selected ? 8.5 : 7.5) + 34;
      final h = selected ? 28.0 : 24.0;
      Rect tag() => Rect.fromCenter(center: Offset(pr.$1, pr.$2 - l), width: w, height: h + 6);
      // 하늘의 룰렛 아래까지만 (이름표가 바퀴를 덮지 않게 막대를 줄임)
      if (hasWheel) {
        final (_, wy, _, wry, _) = _wheel(time);
        final maxL = pr.$2 - h / 2 - (wy + wry + 10);
        if (l > maxL) l = math.max(12.0, maxL);
      }
      for (var tries = 0; tries < 12; tries++) {
        final r = tag();
        final hit = placed.where((p) => p.overlaps(r)).toList();
        if (hit.isEmpty) break;
        l += r.bottom - hit.map((p) => p.top).reduce(math.min) + 2;
      }
      placed.add(tag());
      out.add(Positioned(
        left: pr.$1,
        top: pr.$2,
        child: _Pin(
          pin: pin,
          stick: l,
          selected: selected,
          time: time,
          onTap: () => widget.onSelect(i),
        ),
      ));
    }
    return out;
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.s, this.time);
  final _StageMapState s;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final st = s;
    if (st._spots.isEmpty) return;
    final sel = st.widget.selected.clamp(0, st._spots.length - 1);
    final boost = st._boost;
    var nearMax = 0.0;
    for (final b in st._pinBase) {
      nearMax = math.max(nearMax, math.max(0.0, 1 - (st._touch - b).distance / _StageMapState._nearR));
    }
    final bumpK = st._touchK * (1 - 0.85 * nearMax);
    final paint = Paint();
    for (final d in st._grid) {
      var h = d.h + 0.012 * math.sin(time * 1.8 - d.j * 0.35);
      for (var i = 0; i < boost.length; i++) {
        if (boost[i] > 0.002) h += _StageMapState._rise * boost[i] * d.w[i];
      }
      var (x, y, p) = st._project(d.x, d.z, h);
      if (bumpK > 0.01) {
        final dx = x - st._touch.dx, dy = y - st._touch.dy;
        final dist = math.sqrt(dx * dx + dy * dy);
        const r = _StageMapState._bumpR;
        if (dist < r * 1.6) {
          final f = math.exp(-(dist * dist) / (2 * r * r / 2.2)) * bumpK;
          final ripple = 1 + 0.25 * math.sin(dist * 0.12 - time * 6);
          h += _StageMapState._bumpH * f * ripple;
          (x, y, p) = st._project(d.x, d.z, h);
          final dd = dist == 0 ? 1 : dist;
          x += dx / dd * 14 * f;
          y += dy / dd * 6 * f;
        }
      }
      if (x < -4 || x > size.width + 4) continue;
      final gx = d.x - st._glowX, gz = d.z - st._glowZ;
      final hot = math.sqrt(gx * gx + gz * gz) < 0.13 && d.h > 0.12;
      var warm = 0.0;
      for (var i = 0; i < boost.length; i++) {
        if (i != sel) warm = math.max(warm, boost[i] * d.w[i]);
      }
      final c = hot
          ? const Color(0xFFF3743A)
          : warm > 0.35
              ? const Color(0xFFE8A05A)
              : (h > 0.45 ? const Color(0xFF8C6A4A) : h > 0.18 ? const Color(0xFFA88A68) : const Color(0xFFC9B596));
      paint.color = c.withOpacity(0.35 + 0.65 * p);
      canvas.drawCircle(Offset(x, y), 0.6 + 1.5 * p + (hot ? 0.4 : 0), paint);
    }
    // 룰렛 바퀴: 언덕 위 하늘 (깬 만큼 주황, 불빛이 돎)
    for (var i = 0; i < st._spots.length; i++) {
      if (!st.widget.pins[i].wheel) continue;
      final (wx, cy, rx, ry, wp) = st._wheel(time);
      const nr = 28;
      final done = (nr * st.widget.wheelDone).round();
      final head = (time * 12) % nr;
      for (var k = 0; k < nr; k++) {
        final a = 2 * math.pi * k / nr - math.pi / 2;
        final lit = 0.25 + 0.75 * math.max(0.0, 1 - ((head - k + nr) % nr) / 6);
        paint.color = (k < done ? const Color(0xFFF3743A) : const Color(0xFFA88A68)).withOpacity(lit);
        canvas.drawCircle(Offset(wx + rx * math.cos(a), cy + ry * math.sin(a)), (k < done ? 2.4 : 1.9) * wp + 0.8, paint);
      }
      paint.color = const Color(0xFFC9B596).withOpacity(.8);
      for (var k = 0; k < 8; k++) {
        final a = 2 * math.pi * k / 8 + time * 0.6;
        for (final t in const [0.35, 0.65]) {
          canvas.drawCircle(Offset(wx + rx * t * math.cos(a), cy + ry * t * math.sin(a)), 1.1 * wp + 0.4, paint);
        }
      }
      paint.color = const Color(0xFF8C6A4A);
      canvas.drawCircle(Offset(wx, cy), 2.6 * wp + 0.6, paint);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => true;
}

/// 핀: 막대 + 위 이름표 (깸 = 초록 ✓, 지금 = 주황 동그라미, 잠김 = 회색, 고름 = 주황 큰 이름표 + 퍼지는 빛)
class _Pin extends StatelessWidget {
  const _Pin({required this.pin, required this.stick, required this.selected, required this.time, required this.onTap});
  final MapPin pin;
  final double stick;
  final bool selected;
  final double time;
  final VoidCallback onTap;

  static const _line = Color(0xFF5A3A20);
  static const _orange = Color(0xFFE8603A);
  static const _lock = Color(0xFFB9A285);

  @override
  Widget build(BuildContext context) {
    final lock = pin.state == MapPinState.lock;
    final now = pin.state == MapPinState.now;
    final stickColor = selected ? _orange : (lock ? _lock : _line.withOpacity(.7));
    final label = selected && pin.selectedLabel != null ? pin.selectedLabel! : pin.label;
    final border = selected || now ? _orange : (lock ? _lock : _line);
    final textColor = selected || now ? _orange : (lock ? const Color(0xFFA08A6E) : const Color(0xFF2B1A10));
    final bg = lock && !selected ? const Color(0xFFF3EADB) : const Color(0xFFFFFBF3);

    Widget circle() {
      if (selected) {
        return Container(
          width: 14,
          height: 14,
          decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 10, color: Color(0xFFFFF6E8)),
        );
      }
      if (now) {
        return Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
              color: Colors.white, shape: BoxShape.circle, border: Border.all(color: _orange, width: 2)),
        );
      }
      if (lock) {
        return Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _lock, width: 1.5)),
        );
      }
      return Container(
        width: 14,
        height: 14,
        decoration: const BoxDecoration(color: Color(0xFF5F8A30), shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 10, color: Color(0xFFFFF6E8)),
      );
    }

    final ping = (time % 1.6) / 1.6;
    return FractionalTranslation(
      translation: Offset.zero,
      child: SizedBox(
        width: 0,
        height: 0,
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minWidth: 0,
          maxWidth: 260,
          minHeight: 0,
          maxHeight: stick + 30,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
            // 막대
            Positioned(
              bottom: 0,
              child: Container(width: selected ? 1.5 : 1, height: stick, color: stickColor),
            ),
            if (selected)
              Positioned(
                bottom: stick - 9,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: .6 + 1.8 * ping,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: _orange.withOpacity(.35 * (1 - ping) + .0)),
                    ),
                  ),
                ),
              ),
            // 이름표
            Positioned(
              bottom: stick - (selected ? 14 : 12),
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  height: selected ? 28 : 24,
                  padding: EdgeInsets.fromLTRB(4, 0, selected ? 10 : 9, 0),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border, width: selected ? 2 : 1),
                    boxShadow: selected ? const [BoxShadow(color: Color(0x335A3A20), offset: Offset(0, 2))] : null,
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    circle(),
                    const SizedBox(width: 4),
                    Text(label,
                        style: TextStyle(fontSize: selected ? 12 : 11, fontWeight: FontWeight.w800, color: textColor)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 룰렛 이름표 (바퀴 오른쪽, 잠김 모양. 고르면 주황)
class _WheelTag extends StatelessWidget {
  const _WheelTag({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const orange = Color(0xFFE8603A), lock = Color(0xFFB9A285);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 28,
        padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFFBF3) : const Color(0xFFF3EADB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? orange : lock, width: selected ? 2 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_rounded, size: 13, color: selected ? orange : lock),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w800, color: selected ? orange : const Color(0xFFA08A6E))),
        ]),
      ),
    );
  }
}
