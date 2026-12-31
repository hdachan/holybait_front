import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/error/server_error.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../data/datasources/item_remote_ds.dart';
import '../../../data/models/item_model.dart';
import '../../adventure/battle_anim/battle_anim_config.dart';
import '../../shop/screens/shop_screen.dart';
import '../widgets/effect_widgets.dart';
import '../../../core/widgets/max_width.dart';

/// 가방 (시안 holyhabit_bag.zip, 2026-12-30): 탭 2개 = 공격 이펙트 / 재료
/// - 공격 이펙트: 가진 것 카드 + 아직 없는 것은 자물쇠 ??? 칸 + 맨 끝 '상점에서 더 찾기'
/// - 카드를 누르면 상세(미리보기·착용) 창
/// - 재료 = type MATERIAL (배틀 보상으로 쌓임)
class BagScreen extends StatefulWidget {
  const BagScreen({super.key});

  @override
  State<BagScreen> createState() => _BagScreenState();
}

class _BagScreenState extends State<BagScreen> {
  final _ds = ItemRemoteDataSource();

  List<ItemModel> _items = const [];
  List<ItemModel> _materials = const [];
  bool _loading = true;
  String? _error;
  EffectPreviewData? _preview;
  int _tab = 0;

  List<ItemModel> get _owned => _items.where((i) => i.owned).toList();
  int get _lockedCount => _items.where((i) => !i.owned).length;

  @override
  void initState() {
    super.initState();
    _loadItems();
    EffectPreviewData.load().then((p) {
      if (mounted) setState(() => _preview = p);
    });
  }

  Future<void> _loadItems() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await Future.wait([
        _ds.getMyItems(type: 'EFFECT'),
        _ds.getMyItems(type: 'MATERIAL'),
      ]);
      if (!mounted) return;
      setState(() {
        _items = result[0];
        _materials = result[1].where((m) => m.quantity > 0).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = serverErrorMessage(e) ?? '가방을 불러오지 못했어요.';
      });
    }
  }

  Future<bool> _equip(ItemModel item) async {
    try {
      final items = await _ds.equip(item.id);
      if (!mounted) return false;
      setState(() => _items = items);
      _snack('${item.name} 착용!');
      return true;
    } catch (e) {
      if (mounted) _snack(serverErrorMessage(e) ?? '착용에 실패했어요. 잠시 후 다시 시도해 주세요.', error: true);
      return false;
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: error ? const Color(0xFFC62828) : N2.ink,
        duration: const Duration(seconds: 2),
      ));
  }

  void _openDetail(ItemModel item) {
    showEffectDetailSheet(
      context,
      item: item,
      preview: _preview,
      buttonLabel: item.equipped ? '착용 중' : '착용하기',
      onPressed: item.equipped ? null : () => _equip(item),
      equipped: item.equipped,
    );
  }

  Future<void> _goShop() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen()));
    if (mounted) _loadItems(); // 상점에서 산 게 있으면 반영
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.16),
            radius: 1.1,
            colors: [Color(0xFFFFFDF8), Color(0xFFF8F1E6), Color(0xFFF0E5D3), Color(0xFFE3D3B8)],
            stops: [0, .45, .72, 1],
          ),
        ),
        child: MaxSafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: Row(children: const [
                  N2BackButton(),
                  SizedBox(width: 10),
                  Text('가방',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.6, color: N2.ink)),
                ]),
              ),
              _tabs(),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: N2.orange))
                    : _error != null
                        ? _errorView()
                        : (_tab == 0 ? _grid() : _materialList()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget tab(int i, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: on ? N2.orangeGradient : null,
              boxShadow: on ? const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))] : null,
            ),
            child: Text(label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on ? N2.ink : N2.inkSub)),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: N2.chip, borderRadius: BorderRadius.circular(13)),
      child: Row(children: [tab(0, '공격 이펙트'), const SizedBox(width: 4), tab(1, '재료')]),
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!, style: const TextStyle(color: N2.inkSub, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          TextButton(
              onPressed: _loadItems,
              child: const Text('다시 시도', style: TextStyle(color: Color(0xFFC77A1E), fontWeight: FontWeight.w800))),
        ],
      ),
    );
  }

  Widget _grid() {
    final owned = _owned;
    final locked = _lockedCount;
    final count = owned.length + locked + 1; // + 상점에서 더 찾기
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 24 + bottom),
      // 넓은 화면(폭 600 이상 = 폴드 폄·태블릿)은 4칸 — 3칸이면 카드가 너무 커짐 (2026-12-31)
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 4 : 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1 / 1.22,
      ),
      itemCount: count,
      itemBuilder: (_, i) {
        if (i < owned.length) {
          final item = owned[i];
          return _OwnedCard(item: item, config: _preview?.config, onTap: () => _openDetail(item));
        }
        if (i < owned.length + locked) {
          return _LockedCard(onTap: () => _snack('상점에서 만날 수 있어요'));
        }
        return _ShopCard(onTap: _goShop);
      },
    );
  }

  Widget _materialList() {
    if (_materials.isEmpty) {
      return const Center(
        child: Text('아직 재료가 없어요\n스테이지 배틀에서 모을 수 있어요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600, color: N2.inkSub)),
      );
    }
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 24 + bottom),
      itemCount: _materials.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _MaterialRow(item: _materials[i]),
    );
  }
}

// ── 카드 ──────────────────────────────

const _lockSvg =
    '<svg viewBox="0 0 24 24" fill="none" stroke="#B9A285" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="11" width="14" height="10" rx="2.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>';
const _plusSvg =
    '<svg viewBox="0 0 24 24" fill="none" stroke="#2B1A10" stroke-width="3" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>';
const _materialSvg =
    '<svg viewBox="0 0 24 24"><rect x="3" y="6" width="18" height="5" rx="1.5" fill="#C88A55" stroke="#5A3A20" stroke-width="1.4"/><rect x="3" y="13" width="18" height="5" rx="1.5" fill="#B5763F" stroke="#5A3A20" stroke-width="1.4"/><path d="M7 8.5h6M9 15.5h7" stroke="#8C6A4A" stroke-width="1.1" stroke-linecap="round"/></svg>';
const _pieceSvg =
    '<svg viewBox="0 0 24 24"><path d="M12 2.5 L18.5 9 L15 21 L9 21 L5.5 9 Z" fill="#9FD3E8" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/><path d="M12 2.5 L12 21 M5.5 9 L18.5 9" stroke="#5A3A20" stroke-width="1" opacity=".5"/><path d="M8.5 9.5 L10.5 16" stroke="#FFFFFF" stroke-width="1.4" stroke-linecap="round" opacity=".85"/></svg>';

/// 점선 테두리
class _DashedRRect extends CustomPainter {
  _DashedRRect(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), const Radius.circular(16)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}

class _OwnedCard extends StatelessWidget {
  const _OwnedCard({required this.item, required this.config, required this.onTap});
  final ItemModel item;
  final BattleAnimConfig? config;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effect = config?.slashEffect(item.itemKey);
    final thumb = effect == null ? null : BattleAnimAsset.effectPaths(effect.key, effect.frames)[effect.frames ~/ 2];
    const fallback = Icon(Icons.auto_awesome, color: Color(0xFFC77A1E), size: 28);
    final on = item.equipped;
    return PressBounce(
      style: PressStyles.card,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBF3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: on ? const Color(0xFFD9622E) : N2.line, width: on ? 2 : 1),
                boxShadow: const [BoxShadow(color: Color(0xFFC9A97C), offset: Offset(0, 3))],
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const SizedBox(height: 10),
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Color(0xFFFFF1D6), Color(0xFFFDE3C0)], stops: [0, .7]),
                  ),
                  child: thumb == null
                      ? fallback
                      : Image.asset(thumb, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: N2.ink)),
                ),
              ]),
            ),
          ),
          if (on)
            Positioned(
              right: -6,
              top: -8,
              child: Container(
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF5F8A30),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFFF6E8), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0x4D5A3A20), offset: Offset(0, 2))],
                ),
                child: const Text('착용',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFFFF6E8))),
              ),
            ),
        ]),
      ),
    );
  }
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: _DashedRRect(const Color(0xFFC9A97C)),
        child: Container(
          decoration: BoxDecoration(color: const Color(0xFFF0E6D6), borderRadius: BorderRadius.circular(16)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0xFFE6D9C3), shape: BoxShape.circle),
              child: SvgPicture.string(_lockSvg, width: 22, height: 22),
            ),
            const SizedBox(height: 6),
            const Text('???', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB9A285))),
          ]),
        ),
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressBounce(
      style: PressStyles.card,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _DashedRRect(const Color(0xFFF3AC51)),
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFFFFF3DD), borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: N2.orangeGradient,
                  border: Border.all(color: N2.line),
                ),
                child: SvgPicture.string(_plusSvg, width: 20, height: 20),
              ),
              const SizedBox(height: 6),
              const Text('상점에서\n더 찾기',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, height: 1.3, color: Color(0xFFC77A1E))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.item});
  final ItemModel item;

  bool get _isPiece => item.itemKey.startsWith('piece_');

  // 서버 설명이 없으면 지금 규칙대로 (흔한 재료 10개 = 조각 1개, 조각 = 전직)
  List<String> get _lines {
    final d = item.description;
    if (d != null && d.trim().isNotEmpty) return [d];
    if (_isPiece) return ['얻는 곳 · 퀘스트·배틀에서 가끔 나와요', '쓰는 곳 · 캐릭터 전직에 써요'];
    return ['얻는 곳 · 스테이지 배틀 보상으로 얻어요', '쓰는 곳 · 모아서 조각으로 바꿔요'];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: N2.line),
        boxShadow: const [BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 2))],
      ),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: N2.creamGradient,
            border: Border.all(color: N2.line),
          ),
          child: SvgPicture.string(_isPiece ? _pieceSvg : _materialSvg, width: 33, height: 33),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: N2.ink)),
            for (final l in _lines) ...[
              const SizedBox(height: 3),
              Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Text('${item.quantity}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: N2.ink)),
      ]),
    );
  }
}
