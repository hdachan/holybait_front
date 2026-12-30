import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../data/models/item_model.dart';
import '../../adventure/battle_anim/battle_anim_config.dart';
import '../../adventure/battle_anim/battle_anim_player.dart';
import '../../../core/widgets/press_bounce.dart';

// 가방·상점이 같이 쓰는 이펙트 카드와 상세(미리보기) 창

const effectCardColor = Color(0xFF1C0E04);
const effectAccent = Color(0xFFEF7910);

String itemPriceText(ItemModel item) {
  final p = item.priceKrw;
  if (p == null) return '판매 안 함';
  final s = p.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '$s원';
}

/// 미리보기 재료 (연출 설정 + 상대 몬스터 그림). 화면을 열 때 한 번 읽음
class EffectPreviewData {
  final BattleAnimConfig config;
  final List<ui.Image> monsterFrames;

  const EffectPreviewData(this.config, this.monsterFrames);

  /// 실패하면 null (미리보기만 안 나오고 나머지는 그대로)
  static Future<EffectPreviewData?> load() async {
    try {
      final c = await BattleAnimConfig.load();
      final mon = c.monsters.isEmpty ? null : c.monsters.first; // 상대는 첫 번째 몬스터
      final frames = mon == null
          ? <ui.Image>[]
          : await BattleAnimImages.loadAll(BattleAnimAsset.monsterPaths(mon.key, frames: mon.frames));
      return EffectPreviewData(c, frames);
    } catch (_) {
      return null;
    }
  }
}

/// 이펙트 카드 (그림 + 이름 + 아래 한 줄)
class EffectCard extends StatelessWidget {
  final ItemModel item;
  final BattleAnimConfig? config;
  final String subtitle;
  final bool highlighted;
  final bool locked;
  final VoidCallback onTap;

  const EffectCard({
    super.key,
    required this.item,
    required this.config,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final effect = config?.slashEffect(item.itemKey);
    final thumb = effect == null
        ? null
        : BattleAnimAsset.effectPaths(effect.key, effect.frames)[effect.frames ~/ 2];
    const fallback = Center(child: Icon(Icons.auto_awesome, color: effectAccent, size: 28));
    return PressBounce(style: PressStyles.card, child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: effectCardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlighted ? effectAccent : Colors.white12,
            width: highlighted ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: thumb == null
                        ? fallback
                        : Image.asset(thumb, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback),
                  ),
                ),
                Text(item.name,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(color: highlighted ? effectAccent : Colors.white54, fontSize: 11)),
                const SizedBox(height: 8),
              ],
            ),
            if (locked)
              const Positioned(top: 6, right: 6, child: Icon(Icons.lock, color: Colors.white54, size: 14)),
            if (highlighted)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: effectAccent, borderRadius: BorderRadius.circular(6)),
                  child: const Text('E',
                      style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ),
      ),
    ));
  }
}

/// 상세 창 띄우기 (시안 holyhabit_bag.zip 미리보기 창, 2026-12-30). 가방·상점이 같이 씀
/// 버튼: label + onPressed(성공하면 true → 창 닫힘). onPressed가 null이면 버튼 비활성
/// equipped = 착용 중이면 크림 버튼 + 초록 ✓
Future<void> showEffectDetailSheet(
  BuildContext context, {
  required ItemModel item,
  required EffectPreviewData? preview,
  required String buttonLabel,
  Future<bool> Function()? onPressed,
  bool equipped = false,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x802B1A10),
    builder: (_) => _EffectDetailSheet(
      item: item,
      preview: preview,
      buttonLabel: buttonLabel,
      onPressed: onPressed,
      equipped: equipped,
    ),
  );
}

class _EffectDetailSheet extends StatefulWidget {
  final ItemModel item;
  final EffectPreviewData? preview;
  final String buttonLabel;
  final Future<bool> Function()? onPressed;
  final bool equipped;

  const _EffectDetailSheet({
    required this.item,
    required this.preview,
    required this.buttonLabel,
    required this.onPressed,
    required this.equipped,
  });

  @override
  State<_EffectDetailSheet> createState() => _EffectDetailSheetState();
}

class _EffectDetailSheetState extends State<_EffectDetailSheet> {
  static const _line = Color(0xFF5A3A20);
  static const _ink = Color(0xFF2B1A10);

  List<ui.Image>? _slash;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSlash();
  }

  Future<void> _loadSlash() async {
    final e = widget.preview?.config.slashEffect(widget.item.itemKey);
    if (e == null) return;
    final frames = await BattleAnimImages.loadAll(BattleAnimAsset.effectPaths(e.key, e.frames));
    if (mounted) setState(() => _slash = frames);
  }

  Future<void> _press() async {
    final action = widget.onPressed;
    if (action == null) return;
    setState(() => _busy = true);
    final ok = await action();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  Widget _stage() {
    final p = widget.preview;
    final view = p?.config.views['player'];
    final h = (MediaQuery.of(context).size.height * 0.3).clamp(190.0, 300.0);
    Widget inner;
    if (p == null || view == null || _slash == null) {
      inner = Center(
        child: p == null
            ? const Text('미리보기를 불러오지 못했어요',
                style: TextStyle(color: Color(0xFF9A7A5A), fontWeight: FontWeight.w600))
            : const CircularProgressIndicator(color: Color(0xFFF3AC51)),
      );
    } else {
      // 연출 무대(세로 9:16)를 칸 높이의 1.8배로 그리고 가운데만 보이게 (몬스터가 무대 가운데)
      // 폭은 높이에서 계산 → 폰 폭이 넓어도 크게 늘어나 잘리지 않음
      final sh = h * 1.8;
      final sw = sh * p.config.stageWidth / p.config.stageHeight;
      inner = ClipRect(
        child: OverflowBox(
          minWidth: sw,
          maxWidth: sw,
          minHeight: sh,
          maxHeight: sh,
          child: SizedBox(
            width: sw,
            height: sh,
            child: BattleAnimStage(
              config: p.config,
              view: view,
              frames: {'monster': p.monsterFrames, 'slash': _slash!, 'claw': const []},
              background: Colors.transparent,
            ),
          ),
        ),
      );
    }
    return Container(
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1,
          colors: [Color(0xFFFFF8EC), Color(0xFFF2E4CC)],
          stops: [0, .8],
        ),
        border: Border.all(color: const Color(0xFFE3D2B6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        // 땅
        Positioned(
          left: -20,
          right: -20,
          bottom: -h * .62,
          height: h * .9,
          child: const DecoratedBox(
            decoration: BoxDecoration(color: Color(0xFFE9D9BE), shape: BoxShape.rectangle,
                borderRadius: BorderRadius.all(Radius.elliptical(400, 60))),
          ),
        ),
        Positioned.fill(child: inner),
        Positioned(
          left: 10,
          top: 10,
          child: Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xBF2B1A10), borderRadius: BorderRadius.circular(11)),
            child: const Text('미리보기',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFFDE8C5))),
          ),
        ),
      ]),
    );
  }

  Widget _button() {
    if (widget.equipped) {
      return Container(
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0xFFEDE0CB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFC9A97C)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.check_rounded, color: Color(0xFF5F8A30), size: 22),
          const SizedBox(width: 6),
          Text(widget.buttonLabel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF7A5A3A))),
        ]),
      );
    }
    final enabled = widget.onPressed != null && !_busy;
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: GestureDetector(
        onTap: enabled ? _press : null,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF8C27C), Color(0xFFF3AC51)],
              stops: [0, .5],
            ),
            border: Border.all(color: _line),
            boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
          ),
          child: Text(_busy ? '처리 중…' : widget.buttonLabel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final desc = item.description;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8F1E6),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: _line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: const Color(0xFFD9C7A8), borderRadius: BorderRadius.circular(3)),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: Text(item.name,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _ink)),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(color: Color(0xFFEADBC4), shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, size: 20, color: _line),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              _stage(),
              const SizedBox(height: 14),
              if (desc != null && desc.isNotEmpty)
                Text(desc,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5, color: _line)),
              const Text('모양만 바뀌어요 · 공격력은 그대로예요',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.5, color: Color(0xFF9A7A5A))),
              const SizedBox(height: 14),
              _button(),
            ],
          ),
        ),
      ),
    );
  }
}
