import 'package:flutter/material.dart';

import '../../core/widgets/press_bounce.dart';
import 'press_demo_real_ui.dart';

/// 개발용: 버튼 눌림 효과 시안 비교 (실제 화면에는 아직 안 넣음)
/// 들어가는 곳: 로그인 화면 '🛠 연출 미리보기' → 위 '버튼 ▶' (디버그 빌드 또는 DEV_TOOLS=true)
class PressDemoScreen extends StatefulWidget {
  const PressDemoScreen({super.key});

  @override
  State<PressDemoScreen> createState() => _PressDemoScreenState();
}

class _PressDemoScreenState extends State<PressDemoScreen> {
  static const _orange = Color(0xFFF4A259);
  static const _card = Color(0xFF1E1225);

  int _preset = 0;
  // 시안 위에 덧씌워 조절하는 값
  double _strength = 1.0; // 누르는 세기 배율
  double? _boost; // 튀는 세기 (null = 시안 값)
  double? _downMs, _upMs; // (null = 시안 값)
  double _cardRatio = 0.5; // 카드는 버튼보다 덜 (0.5 = 절반)
  bool _haptic = false;
  bool _on = true;
  bool _real = true; // 실제 화면 UI로 보기
  int _tab = 0;
  int _count = 0;

  PressStyle get _base => PressStyle.presets[_preset];
  double get _boostV => _boost ?? _base.boost;
  double get _downV => _downMs ?? _base.downMs.toDouble();
  double get _upV => _upMs ?? _base.upMs.toDouble();

  PressStyle _style(double k) => _base.copyWith(
        strength: _strength * k,
        boost: _boostV,
        downMs: _downV.round(),
        upMs: _upV.round(),
      );

  Widget _btnFx(Widget child) => _on
      ? PressBounce(
          style: _style(1), haptic: _haptic, child: child)
      : child;

  Widget _cardFx(Widget child) => _on
      ? PressBounce(
          style: _style(_cardRatio), haptic: _haptic, child: child)
      : child;

  void _tap() => setState(() => _count++);

  void _pick(int i) => setState(() {
        _preset = i;
        _strength = 1;
        _boost = null;
        _downMs = null;
        _upMs = null;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF160d1f),
        foregroundColor: Colors.white,
        title: const Text('버튼 눌림 효과 시안 (개발용)', style: TextStyle(fontSize: 16)),
        actions: [
          Center(
              child: Text('누른 횟수 $_count  ',
                  style: const TextStyle(color: Colors.white54, fontSize: 12))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // ── 시안 고르기 ──
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < PressStyle.presets.length; i++)
                ChoiceChip(
                  label: Text('${i + 1}. ${PressStyle.presets[i].name}'),
                  selected: _preset == i,
                  showCheckmark: false,
                  onSelected: (_) => _pick(i),
                  backgroundColor: const Color(0xFF2A2230),
                  selectedColor: _orange,
                  labelStyle: TextStyle(
                      color: _preset == i ? Colors.black : Colors.white, fontSize: 12),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('${_preset + 1}. ${_base.name} — ${_base.desc}',
              style: const TextStyle(color: _orange, fontSize: 12)),
          Row(children: [
            const Text('효과', style: TextStyle(color: Colors.white, fontSize: 13)),
            Switch(value: _on, activeColor: _orange, onChanged: (v) => setState(() => _on = v)),
            const SizedBox(width: 8),
            const Text('진동', style: TextStyle(color: Colors.white, fontSize: 13)),
            Switch(
                value: _haptic,
                activeColor: _orange,
                onChanged: (v) => setState(() => _haptic = v)),
          ]),

          // 실제 화면 / 기본 모양 고르기
          Row(children: [
            for (final (v, label) in [(true, '실제 화면 UI'), (false, '기본 모양')]) ...[
              ChoiceChip(
                label: Text(label),
                selected: _real == v,
                showCheckmark: false,
                onSelected: (_) => setState(() => _real = v),
                backgroundColor: const Color(0xFF2A2230),
                selectedColor: Colors.white,
                labelStyle: TextStyle(color: _real == v ? Colors.black : Colors.white, fontSize: 12),
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 6),
            ],
          ]),
          if (_real)
            PressDemoRealUi(
              btn: _btnFx,
              card: _cardFx,
              tabPop: (child, key) =>
                  _on ? _TabPop(key: key, style: _style(1), child: child) : child,
              onTap: _tap,
            )
          else ...[
          _title('🥇 보상·결정 버튼'),
          _btnFx(_bigButton('탐험하기', _orange, Colors.black)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _btnFx(_bigButton('🪙 골드 뽑기', const Color(0xFF7E57C2), Colors.white))),
            const SizedBox(width: 12),
            Expanded(child: _btnFx(_bigButton('👟 코인 받기', const Color(0xFF42A5F5), Colors.white))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            _btnFx(_smallButton('받기')),
            const SizedBox(width: 12),
            _btnFx(_smallButton('착용하기')),
            const SizedBox(width: 12),
            _btnFx(_smallButton('2,200원 구매')),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            _btnFx(_roundButton(Icons.backpack_rounded)),
            const SizedBox(width: 14),
            _btnFx(_roundButton(Icons.assignment_rounded)),
            const SizedBox(width: 14),
            _btnFx(_roundButton(Icons.add)),
          ]),

          _title('🥈 카드 (버튼의 ${(_cardRatio * 100).round()}% 세기)'),
          _cardFx(_planetCard()),
          const SizedBox(height: 12),
          Row(children: [
            for (final (icon, n, c) in [
              (Icons.local_fire_department, '불꽃 베기', const Color(0xFFFF7043)),
              (Icons.ac_unit, '얼음 베기', const Color(0xFF4FC3F7)),
              (Icons.favorite, '하트 팡팡', const Color(0xFFF06292)),
            ]) ...[
              Expanded(child: _cardFx(_effectCard(icon, n, c))),
              if (n != '하트 팡팡') const SizedBox(width: 12),
            ],
          ]),

          _title('🥉 하단 탭 (바꾼 아이콘만)'),
          _tabBar(),
          ],

          _title('값 바꿔 보기 (시안을 바꾸면 처음 값으로)'),
          _slider('누르는 세기', _strength, 0.3, 2.0, (v) => _strength = v, fmt: (v) => '×${v.toStringAsFixed(1)}'),
          _slider('튀는 세기', _boostV, 0, 3.0, (v) => _boost = v, fmt: (v) => '×${v.toStringAsFixed(1)}'),
          _slider('누르는 시간', _downV, 30, 250, (v) => _downMs = v, fmt: (v) => '${v.round()}ms'),
          _slider('튀는 시간', _upV, 100, 1200, (v) => _upMs = v, fmt: (v) => '${v.round()}ms'),
          _slider('카드 세기', _cardRatio, 0.1, 1.0, (v) => _cardRatio = v, fmt: (v) => '${(v * 100).round()}%'),
          const SizedBox(height: 8),
          Text(
            '지금 값: 가로 ${(_style(1).scaleX * 100).round()}% · 세로 ${(_style(1).scaleY * 100).round()}%'
            '${_base.rotateDeg != 0 ? ' · 기울기 ${_style(1).rotateDeg.toStringAsFixed(1)}°' : ''}'
            '${_base.dropPx != 0 ? ' · 내려감 ${_style(1).dropPx.toStringAsFixed(1)}px' : ''}'
            ' · 튐 ×${_boostV.toStringAsFixed(1)} · ${_downV.round()}/${_upV.round()}ms',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(t,
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
      );

  Widget _bigButton(String label, Color bg, Color fg) => ElevatedButton(
        onPressed: _tap,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      );

  Widget _smallButton(String label) => GestureDetector(
        onTap: _tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration:
              BoxDecoration(color: const Color(0xFFEF7910), borderRadius: BorderRadius.circular(10)),
          child: Text(label,
              style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      );

  Widget _roundButton(IconData icon) => GestureDetector(
        onTap: _tap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFF2A1A10),
            shape: BoxShape.circle,
            border: Border.all(color: _orange, width: 2),
          ),
          child: Icon(icon, color: _orange),
        ),
      );

  Widget _planetCard() => GestureDetector(
        onTap: _tap,
        child: Container(
          height: 110,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8B5E3C).withValues(alpha: 0.6)),
          ),
          child: const Row(children: [
            Icon(Icons.public, size: 60, color: Color(0xFF66BB6A)),
            SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('소방관 행성',
                    style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                Text('탐험 구역 3개', style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ]),
        ),
      );

  Widget _effectCard(IconData icon, String name, Color color) => GestureDetector(
        onTap: _tap,
        child: Container(
          height: 104,
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _orange.withValues(alpha: 0.4)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 36, color: color),
            const SizedBox(height: 6),
            Text(name, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
      );

  Widget _tabBar() {
    const items = [
      (Icons.home_rounded, '홈'),
      (Icons.public, '모험'),
      (Icons.person_rounded, '캐릭터'),
      (Icons.settings_rounded, '설정'),
    ];
    // 탭 아이콘은 '누른 뒤 튀는 것'만 (시안의 튀는 모양·세기 그대로)
    final st = _style(1);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _tab = i;
                _count++;
              }),
              child: Column(children: [
                _on && _tab == i
                    ? _TabPop(
                        key: ValueKey('pop$_count$_preset'),
                        style: st,
                        child: Icon(items[i].$1, color: _orange))
                    : Icon(items[i].$1, color: _tab == i ? _orange : Colors.white38),
                const SizedBox(height: 2),
                Text(items[i].$2,
                    style: TextStyle(fontSize: 11, color: _tab == i ? _orange : Colors.white38)),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _slider(String label, double v, double min, double max, void Function(double) set,
      {required String Function(double) fmt}) {
    return Row(children: [
      SizedBox(
          width: 76, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))),
      Expanded(
        child: Slider(
          value: v.clamp(min, max),
          min: min,
          max: max,
          activeColor: _orange,
          onChanged: (x) => setState(() => set(x)),
        ),
      ),
      SizedBox(
        width: 56,
        child: Text(fmt(v),
            textAlign: TextAlign.right, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ),
    ]);
  }
}

/// 탭 아이콘: 처음 그려질 때 한 번 '눌렸다 뗀 것처럼' 튐
class _TabPop extends StatefulWidget {
  const _TabPop({super.key, required this.child, required this.style});
  final Widget child;
  final PressStyle style;

  @override
  State<_TabPop> createState() => _TabPopState();
}

class _TabPopState extends State<_TabPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, lowerBound: -3, upperBound: 3, value: 0);

  @override
  void initState() {
    super.initState();
    // 눌린 상태(1)에서 시작해 원래(0)로 튀어 돌아옴 → 탭 아이콘은 반대로 커졌다가 돌아옴
    _c.value = 0.6;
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
        // 탭은 '커지는 쪽'이 보이게 부호를 뒤집음
        final s = 1 + (1 - (st.scaleX + st.scaleY) / 2) * t * 1.5;
        return Transform.scale(scale: s, child: child);
      },
      child: widget.child,
    );
  }
}
