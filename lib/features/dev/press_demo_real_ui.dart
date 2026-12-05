import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/models/item_model.dart';
import '../adventure/battle_anim/battle_anim_config.dart';
import '../bag/widgets/effect_widgets.dart';

/// 개발용: 실제 앱 화면의 버튼·카드를 같은 그림으로 다시 그린 것 (눌림 효과 시험용)
/// 실제 화면 코드를 고치지 않으려고 모양만 그대로 옮김. 그림 경로·크기는 각 화면 코드와 같게
/// - btn / card = 눌림 효과 감싸개, tab = 하단 탭 아이콘 튀기, onTap = 누른 횟수
class PressDemoRealUi extends StatefulWidget {
  const PressDemoRealUi({
    super.key,
    required this.btn,
    required this.card,
    required this.tabPop,
    required this.onTap,
  });

  final Widget Function(Widget) btn;
  final Widget Function(Widget) card;

  /// 하단 탭: 고른 아이콘을 튀게 감싸기 (key가 바뀌면 다시 튐)
  final Widget Function(Widget child, Key key) tabPop;
  final VoidCallback onTap;

  @override
  State<PressDemoRealUi> createState() => _PressDemoRealUiState();
}

class _PressDemoRealUiState extends State<PressDemoRealUi> {
  static const _brown = Color(0xFF3E2723);
  static const _accent = Color(0xFFEF7910);

  BattleAnimConfig? _config;
  int _tab = 1;
  int _tabTaps = 0;
  int _slot = 0;

  @override
  void initState() {
    super.initState();
    BattleAnimConfig.load().then((c) {
      if (mounted) setState(() => _config = c);
    }).catchError((_) {});
  }

  void _tap() => widget.onTap();

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(t,
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
      );

  /// select_ui.svg 버튼 (모험 탐험하기·구역 탐험하기·캐릭터 착용하기)
  Widget _selectButton(String label, double w, double h, double font, {double leftPad = 0}) =>
      GestureDetector(
        onTap: _tap,
        child: Stack(alignment: Alignment.center, children: [
          SvgPicture.asset('assets/images/ui/select_ui.svg', width: w, height: h),
          Padding(
            padding: EdgeInsets.only(left: leftPad),
            child: Text(label,
                style: TextStyle(color: _brown, fontWeight: FontWeight.bold, fontSize: font)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final b = widget.btn, c = widget.card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 모험 탭: 행성 ──
        _title('모험 탭 (planet_screen)'),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(color: const Color(0xFF07060F), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            c(GestureDetector(
              onTap: _tap,
              child: Image.asset('assets/images/space/planet1/planet1_01.png', height: 170),
            )),
            const SizedBox(height: 12),
            Stack(alignment: Alignment.center, children: [
              Image.asset('assets/images/ui/island/island_name_UI.png', height: 56, fit: BoxFit.fitHeight),
              const Text('소방관 행성',
                  style: TextStyle(color: _brown, fontSize: 18, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 14),
            b(_selectButton('탐험하기', 160, 44, 15)),
          ]),
        ),

        // ── 행성 상세: 구역 ──
        _title('구역 (planet_detail_screen)'),
        c(GestureDetector(
          onTap: _tap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 200,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/images/adventure/exploration_page1-1.png', fit: BoxFit.cover),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withValues(alpha: 0.2), Colors.black.withValues(alpha: 0.75)],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('구역 1', style: TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.bold)),
                          SizedBox(height: 4),
                          Text('새벽 숲',
                              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    b(_selectButton('탐험하기', 110, 42, 14)),
                  ]),
                ),
              ]),
            ),
          ),
        )),

        // ── 캐릭터 탭 ──
        _title('캐릭터 탭 (character_screen)'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFF14100C), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Row(children: [
              b(_roundButton(Icons.backpack_rounded)),
              const Spacer(),
              b(_selectButton('착용하기', 120, 30, 15, leftPad: 24)),
              const Spacer(),
              b(_roundButton(Icons.assignment_rounded, badge: true)),
            ]),
            const SizedBox(height: 16),
            _slots(c),
          ]),
        ),

        // ── 상점 ──
        _title('상점 (shop_screen)'),
        AspectRatio(
          aspectRatio: 608 / 553,
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/images/shop/shop_popup.png', fit: BoxFit.contain)),
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: b(ElevatedButton(
                onPressed: _tap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: const Text('🪙 1400 골드로 뽑기',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              )),
            ),
          ]),
        ),

        // ── 이펙트 카드 (가방·상점에서 쓰는 진짜 카드) ──
        _title('이펙트 카드 (가방·상점)'),
        SizedBox(
          height: 150,
          child: Row(children: [
            for (final (i, key, name) in [(1, 'fire_slash', '불꽃 베기'), (2, 'ice_slash', '얼음 베기'), (3, 'heart_pop', '하트 팡팡')]) ...[
              Expanded(
                child: c(EffectCard(
                  item: ItemModel(
                      id: i, type: 'EFFECT', itemKey: key, name: name,
                      owned: true, equipped: i == 1, quantity: 1),
                  config: _config,
                  subtitle: i == 1 ? '착용 중' : '보유',
                  highlighted: i == 1,
                  onTap: _tap,
                )),
              ),
              if (i < 3) const SizedBox(width: 10),
            ],
          ]),
        ),

        // ── 보상 버튼들 ──
        _title('보상 버튼 (퀘스트·걸음)'),
        Row(children: [
          b(GestureDetector(
            onTap: _tap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(10)),
              child: const Text('받기',
                  style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          )),
          const SizedBox(width: 12),
          Expanded(
            child: b(ElevatedButton(
              onPressed: _tap,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF42A5F5),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: const Text('👟 신발코인 3개 받기', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            )),
          ),
        ]),

        // ── 하단 탭 ──
        _title('하단 탭 (main_screen)'),
        _bottomBar(),
      ],
    );
  }

  Widget _roundButton(IconData icon, {bool badge = false}) => GestureDetector(
        onTap: _tap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF1C0E04).withValues(alpha: 0.85),
              shape: BoxShape.circle,
              border: Border.all(color: _accent, width: 1.5),
              boxShadow: [BoxShadow(color: _accent.withValues(alpha: 0.35), blurRadius: 10)],
            ),
            child: Center(child: Icon(icon, color: _accent, size: 26)),
          ),
          if (badge)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: const Color(0xFFE53935),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF1C0E04), width: 2),
                ),
                child: const Center(
                    child: Text('!',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
              ),
            ),
        ]),
      );

  // 캐릭터 슬롯 (그림·크기는 character_screen _BottomSlots 와 같게)
  Widget _slots(Widget Function(Widget) c) {
    const panelH = 110.0, normalH = 76.0, selH = 90.0;
    const thumbs = [
      'assets/images/characters/holy/char_holy.png',
      'assets/images/characters/knight/sprite_01-removebg-preview.png',
      'assets/images/characters/dragon/frame_01-removebg-preview.png',
    ];
    return SizedBox(
      height: panelH,
      child: Row(children: [
        Image.asset('assets/images/ui/Characte_slot/slot_frame_left.png',
            width: 14, height: panelH, fit: BoxFit.fill),
        Expanded(
          child: Container(
            height: panelH,
            decoration: const BoxDecoration(
              image: DecorationImage(
                  image: AssetImage('assets/images/ui/Characte_slot/slot_frame_center.png'), fit: BoxFit.fill),
            ),
            child: Row(children: [
              const SizedBox(width: 8),
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                if (i < 3)
                  c(GestureDetector(
                    onTap: () {
                      setState(() => _slot = i);
                      _tap();
                    },
                    child: SizedBox(
                      width: (_slot == i ? selH : normalH) * 252 / 390,
                      height: _slot == i ? selH : normalH,
                      child: Stack(alignment: Alignment.center, children: [
                        Image.asset(
                          i == 0
                              ? 'assets/images/ui/Characte_slot/slot_selected.png'
                              : 'assets/images/ui/Characte_slot/slot_normal.png',
                          fit: BoxFit.contain,
                        ),
                        Positioned.fill(
                          child: ClipRect(
                            child: Align(
                              alignment: const Alignment(0, 0.6),
                              child: FractionallySizedBox(
                                widthFactor: 0.88,
                                heightFactor: 0.75,
                                child: Image.asset(thumbs[i], fit: BoxFit.cover, alignment: Alignment.topCenter),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ))
                else
                  c(GestureDetector(
                    onTap: _tap,
                    child: Image.asset('assets/images/ui/Characte_slot/slot_locked.png',
                        width: normalH * 252 / 390, height: normalH, fit: BoxFit.contain),
                  )),
              ],
            ]),
          ),
        ),
        Image.asset('assets/images/ui/Characte_slot/slot_frame_right.png',
            width: 14, height: panelH, fit: BoxFit.fill),
      ]),
    );
  }

  // 하단 탭 (그림·크기는 main_screen _BottomBar 와 같게)
  Widget _bottomBar() {
    const items = [
      ('assets/images/onboarding/icon/icon_home_n.png', 'assets/images/onboarding/icon/icon_home_s.png', '홈'),
      ('assets/images/onboarding/icon/icon_map_n.png', 'assets/images/onboarding/icon/icon_map_s.png', '모험'),
      ('assets/images/onboarding/icon/icon_c_n.png', 'assets/images/onboarding/icon/icon_c_s.png', '캐릭터'),
      ('assets/images/onboarding/icon/icon_setting_n.png', 'assets/images/onboarding/icon/icon_setting_s.png', '설정'),
    ];
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _tab = i;
                  _tabTaps++;
                });
                _tap();
              },
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                if (_tab == i)
                  Positioned(
                    top: 4,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Opacity(
                        opacity: 0.6,
                        child: Image.asset('assets/images/onboarding/Bottom_Glow_Effect.png',
                            width: 48, height: 48, fit: BoxFit.fill),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _tab == i
                        ? widget.tabPop(Image.asset(items[i].$2, width: 24, height: 24), ValueKey('t$_tabTaps'))
                        : Image.asset(items[i].$1, width: 24, height: 24),
                    const SizedBox(height: 3),
                    Text(items[i].$3,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: _tab == i ? FontWeight.bold : FontWeight.normal,
                          color: _tab == i ? const Color(0xFFF4A259) : Colors.white.withValues(alpha: 0.4),
                        )),
                  ]),
                ),
                if (_tab == i)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Image.asset('assets/images/onboarding/Bottom_Indicator_Light.png',
                          width: 36, fit: BoxFit.fitWidth),
                    ),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}
