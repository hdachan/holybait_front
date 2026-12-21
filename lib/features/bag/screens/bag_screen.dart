import 'package:flutter/material.dart';

import '../../../core/error/server_error.dart';
import '../../../data/datasources/item_remote_ds.dart';
import '../../../data/models/item_model.dart';
import '../../shop/screens/shop_screen.dart';
import '../widgets/effect_widgets.dart';

const _bg = Color(0xFF140A03);

/// 가방: 내가 가진 아이템만. 카드를 누르면 상세(미리보기·착용) 창
/// 없는 이펙트는 상점에서 봄 (아래 "상점에서 더 보기")
/// 위쪽 재료 칸 = type MATERIAL (배틀 보상으로 쌓임)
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

  List<ItemModel> get _owned => _items.where((i) => i.owned).toList();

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
        backgroundColor: error ? const Color(0xFFC62828) : null,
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
    );
  }

  Future<void> _goShop() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen()));
    if (mounted) _loadItems(); // 상점에서 산 게 있으면 반영
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        title: const Text('가방', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: effectAccent))
          : _error != null
              ? _errorView()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_materials.isNotEmpty) _materialRow(),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text('공격 이펙트',
                          style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    Expanded(child: _grid()),
                    _shopButton(),
                  ],
                ),
    );
  }

  // 재료: 그림이 생기기 전까지 이름을 적은 네모 박스 (임시)
  Widget _materialRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text('재료',
              style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final m in _materials)
                Container(
                  width: 92,
                  height: 80,
                  margin: const EdgeInsets.only(right: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A1A0E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 6),
                      Text('${m.quantity}개',
                          style: const TextStyle(
                              color: effectAccent, fontSize: 17, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          TextButton(onPressed: _loadItems, child: const Text('다시 시도', style: TextStyle(color: effectAccent))),
        ],
      ),
    );
  }

  Widget _grid() {
    final owned = _owned;
    if (owned.isEmpty) {
      return const Center(child: Text('아직 가방이 비어 있어요.', style: TextStyle(color: Colors.white54)));
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemCount: owned.length,
      itemBuilder: (_, i) {
        final item = owned[i];
        return EffectCard(
          item: item,
          config: _preview?.config,
          subtitle: item.equipped ? '착용 중' : '보유',
          highlighted: item.equipped,
          onTap: () => _openDetail(item),
        );
      },
    );
  }

  Widget _shopButton() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _goShop,
            icon: const Icon(Icons.storefront, size: 20),
            label: const Text('상점에서 더 보기', style: TextStyle(fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(
              foregroundColor: effectAccent,
              side: const BorderSide(color: effectAccent),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ),
    );
  }
}
