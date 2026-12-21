import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/n2.dart';
import '../../../data/models/adventure_model.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../../quest/screens/quest_sheet.dart';
import '../screens/character_screen.dart' show CharacterImage;

/// 전직 창: 전직할 모습 → 조각이 모이면 [전직하기] → 새 모습 팝업
/// 첫 전직 뒤에는 흔한 재료를 조각으로 바꿀 수도 있음
Future<void> showEvolveSheet(BuildContext context, CharacterStatModel stat) async {
  final result = await showModalBottomSheet<CharacterStatModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x732B1A10),
    builder: (_) => _EvolveSheet(stat: stat),
  );
  if (result == null || !context.mounted) return;
  await showDialog(
    context: context,
    builder: (_) => _DoneDialog(before: stat, after: result),
  );
}

class _EvolveSheet extends StatefulWidget {
  final CharacterStatModel stat;
  const _EvolveSheet({required this.stat});

  @override
  State<_EvolveSheet> createState() => _EvolveSheetState();
}

class _EvolveSheetState extends State<_EvolveSheet> {
  EvolutionInfo? _info;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<AdventureProvider>();
    final info = await provider.getEvolutions(widget.stat.statId);
    if (!mounted) return;
    setState(() {
      _info = info ?? _info;
      _error = info == null ? (provider.error ?? '불러오지 못했어요. 잠시 후 다시 해 주세요.') : null;
    });
  }

  Future<void> _evolve(EvolutionOption o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _Frame(children: [
        Text('전직할까요?',
            textAlign: TextAlign.center, style: _title),
        const SizedBox(height: 10),
        Text('${o.pieceName} ${_info!.cost}개를 써요.\n레벨과 능력치는 그대로예요.\n전직하면 되돌릴 수 없어요.',
            textAlign: TextAlign.center, style: _body),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
              child: N2Button(
                  label: '취소',
                  kind: N2ButtonKind.cream,
                  onPressed: () => Navigator.pop(ctx, false))),
          const SizedBox(width: 10),
          Expanded(
              child: N2Button(
                  label: '전직하기',
                  kind: N2ButtonKind.orange,
                  onPressed: () => Navigator.pop(ctx, true))),
        ]),
      ]),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final provider = context.read<AdventureProvider>();
    final result = await provider.evolve(widget.stat.statId, o.characterId);
    if (!mounted) return;
    if (result != null) {
      Navigator.pop(context, result);
      return;
    }
    setState(() {
      _busy = false;
      _error = provider.error ?? '연결이 원활하지 않아요. 창을 닫고 캐릭터를 확인해 주세요.';
    });
  }

  Future<void> _exchange(EvolutionOption o, int count) async {
    setState(() => _busy = true);
    final provider = context.read<AdventureProvider>();
    final ok = await provider.exchangePiece(o.pieceId, count);
    final error = provider.error;
    await _load();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) _error = error ?? '연결이 원활하지 않아요. 개수를 확인한 뒤 다시 해 주세요.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xFFFDF4E4),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: N2.line)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                    color: const Color(0xFFCDB89A), borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 14),
            Text('${widget.stat.characterName} 전직', textAlign: TextAlign.center, style: _title),
            const SizedBox(height: 12),
            if (info == null && _error == null)
              const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: CircularProgressIndicator(color: N2.ink))),
            if (info != null && info.options.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('이 캐릭터의 전직은 준비하고 있어요',
                    textAlign: TextAlign.center, style: _body),
              ),
            if (info != null)
              for (final o in info.options) ...[
                _optionCard(info, o),
                const SizedBox(height: 10),
              ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: N2.red)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _optionCard(EvolutionInfo info, EvolutionOption o) {
    final stat = widget.stat;
    final levelOk = stat.level >= info.minLevel;
    final enough = o.pieceOwned >= info.cost;
    final missing = info.cost - o.pieceOwned;
    final canExchange = info.common ~/ info.exchangeCost;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: N2.box(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 지금 → 전직한 모습
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CharacterImage(imageKey: stat.imageKey, name: stat.characterName, height: 84),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Icon(Icons.arrow_forward_rounded, color: N2.orange, size: 30),
              ),
              CharacterImage(imageKey: o.imageKey, name: o.name, height: 84),
            ],
          ),
          const SizedBox(height: 10),
          Text(o.name, textAlign: TextAlign.center, style: _title),
          const SizedBox(height: 10),
          _change('스킬 데미지 (공격 카드 3장)', '45', '${o.skillDamage}'),
          _change('최고 레벨', '${stat.maxLevel ?? 20}', '${o.maxLevel}'),
          const SizedBox(height: 8),
          const Divider(height: 1, color: Color(0x335A3A20)),
          const SizedBox(height: 8),
          _need(levelOk, '레벨 ${info.minLevel} 이상', '지금 ${stat.level}'),
          _need(enough, '${o.pieceName} ${info.cost}개', '${o.pieceOwned} / ${info.cost}'),
          const SizedBox(height: 12),
          N2Button(
              label: _busy
                  ? '잠시만요…'
                  : !levelOk
                      ? '레벨 ${info.minLevel}부터 할 수 있어요'
                      : !enough
                          ? '조각이 $missing개 더 필요해요'
                          : '전직하기',
              kind: N2ButtonKind.orange,
              onPressed: levelOk && enough && !_busy ? () => _evolve(o) : null),
          if (!enough && !info.firstDone) ...[
            const SizedBox(height: 10),
            const Text('첫 전직에 쓸 홀리 조각은 1-1부터 1-4까지\n처음 이기고 퀘스트 창에서 받아요',
                textAlign: TextAlign.center, style: _body),
            const SizedBox(height: 8),
            N2Button(
                label: '퀘스트 보기',
                kind: N2ButtonKind.cream,
                height: 42,
                onPressed: () {
                  final nav = Navigator.of(context);
                  final root = nav.context;
                  nav.pop();
                  showQuestSheet(root);
                }),
          ],
          if (info.firstDone) ...[
            const SizedBox(height: 12),
            Text('흔한 재료 ${info.exchangeCost}개 → 조각 1개  (지금 ${n2Comma(info.common)}개)',
                textAlign: TextAlign.center, style: _body),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: N2Button(
                    label: '1개 바꾸기',
                    kind: N2ButtonKind.cream,
                    height: 42,
                    onPressed: canExchange >= 1 && !_busy ? () => _exchange(o, 1) : null),
              ),
              if (!enough && canExchange > 1 && missing > 1) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(builder: (_) {
                    // 모자란 만큼, 재료가 적으면 바꿀 수 있는 만큼만
                    final n = missing < canExchange ? missing : canExchange;
                    return N2Button(
                        label: '$n개 바꾸기',
                        kind: N2ButtonKind.cream,
                        height: 42,
                        onPressed: _busy ? null : () => _exchange(o, n));
                  }),
                ),
              ],
            ]),
          ],
        ],
      ),
    );
  }

  Widget _change(String name, String from, String to) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(name, style: _body)),
          Text('$from → ', style: _body),
          Text(to,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w900, color: N2.green)),
        ]),
      );

  Widget _need(bool ok, String name, String now) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 18, color: ok ? N2.green : N2.inkSub),
          const SizedBox(width: 6),
          Expanded(
              child: Text(name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink))),
          Text(now,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: ok ? N2.green : N2.inkSub)),
        ]),
      );
}

// 전직한 모습 (톡 튀어나옴)
class _DoneDialog extends StatelessWidget {
  final CharacterStatModel before;
  final CharacterStatModel after;
  const _DoneDialog({required this.before, required this.after});

  @override
  Widget build(BuildContext context) => _Frame(children: [
        const Text('전직했어요!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: N2.orange)),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1000),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Center(
              child: CharacterImage(
                  imageKey: after.imageKey, name: after.characterName, height: 130)),
        ),
        const SizedBox(height: 12),
        Text(after.characterName, textAlign: TextAlign.center, style: _title),
        const SizedBox(height: 4),
        Text('Lv ${after.level} 그대로 · 이제 ${after.maxLevel ?? 25}레벨까지 클 수 있어요',
            textAlign: TextAlign.center, style: _body),
        const SizedBox(height: 16),
        N2Button(
            label: '확인', kind: N2ButtonKind.orange, onPressed: () => Navigator.pop(context)),
      ]);
}

class _Frame extends StatelessWidget {
  final List<Widget> children;
  const _Frame({required this.children});

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
          decoration: N2.box(radius: 22),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children),
        ),
      );
}

const _title = TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: N2.ink);
const _body = TextStyle(fontSize: 13, height: 1.5, color: N2.inkSub);
