import 'package:flutter/material.dart';

import 'save_fx_config.dart';
import 'save_fx_controller.dart';

/// 개발용: 운동 저장 이펙트 13종 미리보기 (로그인 없이 확인)
/// 들어가는 곳: 로그인 화면 '🛠 연출 미리보기' → 위 '저장 ▶' (디버그 빌드 또는 DEV_TOOLS=true 일 때만)
class SaveFxPreviewScreen extends StatefulWidget {
  const SaveFxPreviewScreen({super.key});

  @override
  State<SaveFxPreviewScreen> createState() => _SaveFxPreviewScreenState();
}

class _SaveFxPreviewScreenState extends State<SaveFxPreviewScreen>
    with TickerProviderStateMixin {
  late final SaveFxController _fx;
  final _buttonKey = GlobalKey();
  List<String> _keys = const [];
  String _key = 'fire_slash';
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _fx = SaveFxController(vsync: this);
    SaveFxConfig.load().then((c) {
      if (!mounted) return;
      setState(() => _keys = c.effects.keys.toList());
    });
    _select(_key);
  }

  Future<void> _select(String key) async {
    setState(() {
      _key = key;
      _ready = false;
    });
    await _fx.prepare(forceKey: key);
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _fx.anim,
      builder: (_, child) =>
          Transform.translate(offset: _fx.shake, child: child),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: const Color(0xFF160d1f),
          foregroundColor: Colors.white,
          title:
              const Text('저장 이펙트 미리보기 (개발용)', style: TextStyle(fontSize: 16)),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('이펙트를 고르고 아래 저장하기를 누르세요',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in _keys)
                  ChoiceChip(
                    label: Text(k),
                    selected: k == _key,
                    onSelected: (_) => _select(k),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            // 운동 기록 화면 흉내
            for (var i = 1; i <= 6; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Text('$i세트',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text('${20 + i * 5}.0KG · 10회',
                      style: const TextStyle(color: Colors.white54)),
                ]),
              ),
          ],
        ),
        bottomNavigationBar: Container(
          color: const Color(0xFF160d1f),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: AnimatedBuilder(
                animation: _fx.anim,
                builder: (_, child) =>
                    Transform.scale(scale: _fx.pressScale, child: child),
                child: ElevatedButton(
                  key: _buttonKey,
                  onPressed:
                      _ready ? () => _fx.play(context, _buttonKey) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF4A259),
                    foregroundColor: Colors.black,
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: Text('저장하기  ($_key)',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
