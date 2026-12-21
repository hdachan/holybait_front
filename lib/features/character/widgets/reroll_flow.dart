import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/n2.dart';
import '../../../data/models/adventure_model.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../screens/character_screen.dart' show characterImagePath;

/// 다시 돌릴 능력치. gains 의 몇 번째 칸인지 = index + 1
enum RerollStat {
  atk('ATK', '공격', 1),
  def('DEF', '방어', 1),
  hp('HP', '체력', 5);

  final String key; // 서버에 보내는 이름
  final String label;
  final int unit; // 한 단계 (공격·방어 1, 체력 5)
  const RerollStat(this.key, this.label, this.unit);
}

/// 다시 돌리기: 같은 캐릭터 고르기 → 확인 → 결과
Future<void> startReroll(BuildContext context, CharacterStatModel target, RerollStat stat) async {
  final provider = context.read<AdventureProvider>();
  // 넣을 수 있는 것: 같은 캐릭터, 자기 자신·착용 중 제외. 덜 키운 것부터
  final materials = provider.myCharacters
      .where((c) =>
          c.characterId == target.characterId && c.statId != target.statId && !c.isActive)
      .toList()
    ..sort((a, b) => a.level != b.level ? a.level - b.level : a.exp - b.exp);
  final low = target.gains.map((g) => g[stat.index + 1]).reduce((a, b) => a < b ? a : b);

  if (materials.isEmpty) {
    await _message(context, '같은 캐릭터가 1마리 더 필요해요',
        '${target.characterName} 1마리를 더 넣으면\n제일 낮게 오른 ${stat.label} 숫자(+$low)를\n더 높은 숫자로 다시 돌려요.\n\n상점에서 모집하거나 배틀에서 얻을 수 있어요.\n(착용 중인 캐릭터는 넣을 수 없어요)');
    return;
  }

  final material = await showDialog<CharacterStatModel>(
    context: context,
    builder: (ctx) => _Frame(
      title: '어떤 캐릭터를 넣을까요?',
      children: [
        Text(
            '${stat.label} +$low → +${low + stat.unit}'
            '${low + stat.unit < 5 * stat.unit ? ' ~ +${5 * stat.unit}' : ''} 중 하나로 바뀌어요',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: N2.green)),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: materials.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final m = materials[i];
              return GestureDetector(
                onTap: () => Navigator.pop(ctx, m),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: N2.box(radius: 14),
                  child: Row(children: [
                    Image.asset(characterImagePath(m.imageKey),
                        width: 40,
                        height: 44,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 40)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${m.characterName}  Lv ${m.level}',
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800, color: N2.ink)),
                          Text('공격 ${m.atk} · 방어 ${m.def} · 체력 ${m.maxHp}',
                              style: const TextStyle(fontSize: 12, color: N2.inkSub)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: N2.inkSub),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        N2Button(label: '취소', kind: N2ButtonKind.cream, onPressed: () => Navigator.pop(ctx)),
      ],
    ),
  );
  if (material == null || !context.mounted) return;

  // 한 번만 보내도록 진행 중에는 버튼을 막음
  final result = await showDialog<RerollResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ConfirmDialog(target: target, material: material, stat: stat),
  );
  if (result == null || !context.mounted) return;

  await showDialog(
    context: context,
    builder: (ctx) => _Frame(
      title: '${stat.label} 능력치가 더 올랐어요!',
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Text('+${result.before}  →  +${result.after}',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: result.after >= 5 * stat.unit ? N2.orange : N2.green)),
        ),
        const SizedBox(height: 6),
        Text(
            result.after >= 5 * stat.unit
                ? '최고 숫자가 나왔어요! 🎉'
                : 'Lv ${result.level} 때 오른 숫자가 바뀌었어요',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: N2.inkSub)),
        const SizedBox(height: 16),
        N2Button(label: '확인', kind: N2ButtonKind.orange, onPressed: () => Navigator.pop(ctx)),
      ],
    ),
  );
}

class _ConfirmDialog extends StatefulWidget {
  final CharacterStatModel target;
  final CharacterStatModel material;
  final RerollStat stat;
  const _ConfirmDialog({required this.target, required this.material, required this.stat});

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final provider = context.read<AdventureProvider>();
    final result = await provider.reroll(
        widget.target.statId, widget.material.statId, widget.stat.key);
    if (!mounted) return;
    if (result != null) {
      Navigator.pop(context, result);
      return;
    }
    setState(() {
      _busy = false;
      _error = provider.error ?? '연결이 원활하지 않아요. 캐릭터 목록을 확인한 뒤 다시 해 주세요.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.material;
    return PopScope(
      canPop: !_busy,
      child: _Frame(
        title: '넣은 캐릭터는 사라져요',
        children: [
          Text(
              m.level > 1
                  ? 'Lv ${m.level}까지 키운 캐릭터예요!\n넣으면 되돌릴 수 없어요.'
                  : '넣으면 되돌릴 수 없어요.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: m.level > 1 ? FontWeight.w800 : FontWeight.w500,
                  color: m.level > 1 ? N2.red : N2.inkSub)),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: N2.red)),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: N2Button(
                  label: '취소',
                  kind: N2ButtonKind.cream,
                  onPressed: _busy ? null : () => Navigator.pop(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: N2Button(
                  label: _busy ? '돌리는 중…' : '넣고 돌리기',
                  kind: N2ButtonKind.orange,
                  onPressed: _busy ? null : _go),
            ),
          ]),
        ],
      ),
    );
  }
}

Future<void> _message(BuildContext context, String title, String text) => showDialog(
      context: context,
      builder: (ctx) => _Frame(
        title: title,
        children: [
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.5, color: N2.inkSub)),
          const SizedBox(height: 16),
          N2Button(label: '확인', kind: N2ButtonKind.orange, onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );

/// 크림색 팝업 틀
class _Frame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Frame({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: N2.box(radius: 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900, color: N2.ink)),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      );
}
