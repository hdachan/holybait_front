import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../data/models/holly_model.dart';
import '../provider/holly_provider.dart';
import '../widgets/body_consent_dialog.dart';
import '../../../core/widgets/max_width.dart';

/// 홀리 (내 운동 친구) — 시안 holyhabit_focus_holly / holly, 2026-12-13 서버 연결
/// - 대화: 생성 AI 없이 서버에 정해 둔 단어로만 알아들음. 드롭세트 버튼, 무게 기준, 키·몸무게만 (사용자 결정)
///   바꾸는 일은 확인 카드를 눌러야 저장됨
/// - 기억: 드롭세트 스위치, 무게 기록 기준, 키·몸무게
class HollyScreen extends StatefulWidget {
  const HollyScreen({super.key});

  @override
  State<HollyScreen> createState() => _HollyScreenState();
}

class _HollyScreenState extends State<HollyScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HollyProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(children: [
                const N2BackButton(),
                const SizedBox(width: 12),
                const _HollyAvatar(size: 44),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('홀리',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, color: N2.ink)),
                    Text('내 운동 친구',
                        style: TextStyle(fontSize: 12, color: N2.inkSub)),
                  ],
                ),
              ]),
            ),
            _tabs(),
            Expanded(child: _tab == 0 ? const _ChatTab() : const _MemoryTab()),
          ],
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget tab(int i, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            FocusScope.of(context).unfocus();
            setState(() => _tab = i);
          },
          child: Column(children: [
            const SizedBox(height: 8),
            Text(label,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                    color: on ? N2.ink : const Color(0xFFA89176))),
            const SizedBox(height: 8),
            Container(
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 22),
              decoration: on
                  ? BoxDecoration(
                      color: N2.orange,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: N2.line, width: 1))
                  : null,
            ),
          ]),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFE6D8C2), width: 2))),
      child: Row(children: [tab(0, '대화'), tab(1, '기억')]),
    );
  }
}

class _HollyAvatar extends StatelessWidget {
  final double size;
  const _HollyAvatar({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: N2.orangeGradient,
        border: Border.all(color: N2.line, width: 1.2),
      ),
      padding: EdgeInsets.all(size * 0.08),
      child: Image.asset('assets/images/n2/meerkat_face_scarf.png'),
    );
  }
}

// ───────────── 대화 ─────────────

class _ChatTab extends StatefulWidget {
  const _ChatTab();

  @override
  State<_ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<_ChatTab> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String text) {
    if (text.trim().isEmpty || context.read<HollyProvider>().sending) return;
    _input.clear();
    context.read<HollyProvider>().send(text);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final holly = context.watch<HollyProvider>();
    // 아래가 최신 (reverse) → 새 말이 오면 항상 맨 아래가 보임
    final items = <Widget>[
      const _Holly(children: [
        _Bubble('안녕! 드롭세트 버튼을 숨기거나, 무게 기준과 키·몸무게를 기억할 수 있어요.'),
      ]),
      for (final m in holly.messages)
        if (m.mine)
          _Me(m.text)
        else
          _Holly(children: [
            _Bubble(m.text),
            if (m.card != null) ...[
              const SizedBox(height: 8),
              _ConfirmCard(message: m),
            ],
            if (m.choices.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in m.choices)
                  N2Chip(label: c.label, selected: false, onTap: () => _send(c.message)),
              ]),
            ],
          ]),
      if (holly.sending) const _Holly(children: [_Bubble('···')]),
    ];
    return Column(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ListView(
              controller: _scroll,
              reverse: true,
              shrinkWrap: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: items.reversed.toList(),
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE6D8C2)))),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(children: [
            SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (label, message) in [
                    holly.dropsetHidden
                        ? ('드롭세트 다시 보이기', '드롭세트 다시 보여줘')
                        : ('드롭세트 숨기기', '드롭세트 숨겨줘'),
                    holly.allInOne
                        ? ('한 화면 기록 끄기', '한번에 기록 꺼줘')
                        : ('한 화면 기록 켜기', '한번에 기록 켜줘'),
                    ('무게 기준', '무게 기준'),
                    ('내 키·몸무게', '내 키 몸무게'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: N2Chip(
                          label: label, selected: false, onTap: () => _send(message)),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 52,
              padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: N2.line),
              ),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 200,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    style: const TextStyle(fontSize: 15, color: N2.ink),
                    decoration: const InputDecoration(
                      hintText: '홀리에게 말하기',
                      hintStyle: TextStyle(fontSize: 15, color: Color(0xFFA89176)),
                      border: InputBorder.none,
                      isCollapsed: true,
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _send(_input.text),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration:
                        N2.box(gradient: N2.darkGradient, radius: 12, shadow: const []),
                    child: const Icon(Icons.arrow_upward_rounded,
                        size: 22, color: N2.cream),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ],
    );
  }
}

/// 홀리 말풍선 (크림)
class _Bubble extends StatelessWidget {
  final String text;
  const _Bubble(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: N2.box(radius: 18, shadow: const []),
      child: Text(text,
          style: const TextStyle(
              fontSize: 15, height: 1.45, fontWeight: FontWeight.w500, color: N2.ink)),
    );
  }
}

/// 홀리 쪽 줄: 왼쪽 얼굴 + 말풍선들 (오른쪽 여백)
class _Holly extends StatelessWidget {
  final List<Widget> children;
  const _Holly({required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 30),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _HollyAvatar(size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ],
      ),
    );
  }
}

/// 내 말풍선 (주황, 오른쪽)
class _Me extends StatelessWidget {
  final String text;
  const _Me(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 60),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: N2.box(gradient: N2.orangeGradient, radius: 18, shadow: const []),
          child: Text(text,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
        ),
      ),
    );
  }
}

/// 확인 카드: 눌러야 실제로 바뀜
class _ConfirmCard extends StatelessWidget {
  final HollyMessage message;
  const _ConfirmCard({required this.message});

  Future<void> _confirm(BuildContext context) async {
    final holly = context.read<HollyProvider>();
    if (!holly.needsBodyConsent(message.card!.changes)) {
      return holly.confirmCard(message);
    }
    final agreed = await showBodyConsentDialog(context);
    if (agreed == true) await holly.confirmCard(message, bodyConsent: true);
    if (agreed == false) holly.declineCard(message);
  }

  @override
  Widget build(BuildContext context) {
    final card = message.card!;
    final holly = context.read<HollyProvider>();
    Widget button(String label, Gradient gradient, VoidCallback onTap) => Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 42,
              alignment: Alignment.center,
              decoration: N2.box(gradient: gradient, radius: 12, shadow: const []),
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
            ),
          ),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: N2.box(
          gradient: const LinearGradient(colors: [Color(0xFFFFF8EC), Color(0xFFFFF8EC)]),
          radius: 18,
          shadow: const []),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card.title,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB5701F))),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final line in card.lines)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: N2.creamLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: N2.line),
                ),
                child: Text(line,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: N2.ink)),
              ),
          ]),
          const SizedBox(height: 10),
          Text(card.note,
              style: const TextStyle(fontSize: 12, height: 1.45, color: N2.inkSub)),
          const SizedBox(height: 12),
          switch (message.cardState) {
            HollyCardState.waiting => Row(children: [
                button('그대로 둘래요', N2.creamGradient, () => holly.declineCard(message)),
                const SizedBox(width: 8),
                button(card.confirmLabel, N2.orangeGradient,
                    () => _confirm(context)),
              ]),
            HollyCardState.saving => const _CardDone('저장하는 중…'),
            HollyCardState.done => const _CardDone('적용했어요'),
            HollyCardState.declined => const _CardDone('그대로 뒀어요'),
          },
        ],
      ),
    );
  }
}

class _CardDone extends StatelessWidget {
  final String text;
  const _CardDone(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style:
          const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: N2.inkSub));
}

// ───────────── 기억 ─────────────

/// 172.0 → 172, 68.5 → 68.5
String _num(double v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

class _MemoryTab extends StatefulWidget {
  const _MemoryTab();

  @override
  State<_MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends State<_MemoryTab> {
  bool _saving = false;

  Future<void> _update(Map<String, dynamic> changes) async {
    if (_saving) return;
    setState(() => _saving = true);
    final error = await context.read<HollyProvider>().update(changes);
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _editBody(
      String label, String unit, String key, double? now, double min, double max) async {
    final value = await showDialog<(double?,)>(
      context: context,
      builder: (_) =>
          _NumberDialog(label: label, unit: unit, now: now, min: min, max: max),
    );
    if (value == null || !mounted) return;
    final changes = <String, dynamic>{key: value.$1};
    if (context.read<HollyProvider>().needsBodyConsent(changes)) {
      if (await showBodyConsentDialog(context) != true || !mounted) return;
      changes['bodyConsent'] = true;
    }
    await _update(changes);
  }

  @override
  Widget build(BuildContext context) {
    final holly = context.watch<HollyProvider>();
    final s = holly.settings;
    if (!holly.loaded) {
      return Center(
        child: holly.loading
            ? const CircularProgressIndicator(color: N2.orange)
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('기억을 불러오지 못했어요', style: TextStyle(color: N2.inkSub)),
                const SizedBox(height: 12),
                N2Chip(label: '다시 불러오기', selected: false, onTap: holly.load),
              ]),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        CustomPaint(
          foregroundPainter: _DashedRRectPainter(radius: 18, color: N2.line),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: N2.creamLight, borderRadius: BorderRadius.circular(18)),
            child: const Row(children: [
              Icon(Icons.auto_awesome_outlined, size: 22, color: Color(0xFFB5701F)),
              SizedBox(width: 10),
              Expanded(
                child: Text('홀리가 기억하는 내 정보예요. 틀린 게 있으면 바로 고쳐주세요.',
                    style: TextStyle(fontSize: 13, height: 1.45, color: N2.ink)),
              ),
            ]),
          ),
        ),
        _title('내 앱 맞춤', '홀리가 바꾼 것도 여기서 되돌려요'),
        _card([
          _row(
            name: '드롭세트 추가 버튼',
            sub: s.dropsetHidden ? '운동 기록 화면에서 숨겼어요' : '운동 기록 화면에 보여요',
            trailing: _switch(
                !s.dropsetHidden, () => _update({'dropsetHidden': !s.dropsetHidden})),
          ),
          _row(
            name: '한 화면 기록',
            sub: s.allInOne ? '루틴 운동을 옆으로 넘기며 한 번에 기록해요' : '운동을 하나씩 따로 기록해요',
            trailing: _switch(s.allInOne, () => _update({'allInOne': !s.allInOne})),
          ),
        ]),
        _title('무게 기록 기준', '내가 무게를 적는 방식'),
        _card([
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(children: [
              Row(children: [
                const Expanded(
                  child: Text('모든 운동',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
                ),
                _segment(const {
                  HollySettings.basisPlate: '한쪽 원판',
                  HollySettings.basisTotal: '바벨 포함',
                }, s.weightBasis),
              ]),
              const SizedBox(height: 10),
              CustomPaint(
                foregroundPainter:
                    _DashedRRectPainter(radius: 12, color: const Color(0xFFE0CDB0)),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    switch (s.weightBasis) {
                      HollySettings.basisPlate =>
                        '예) 한쪽에 5kg을 끼우면 5kg이라고 적어요 (20kg 바벨이면 총 30kg)',
                      HollySettings.basisTotal =>
                        '예) 20kg 바벨 양쪽에 5kg씩 끼우면 30kg이라고 적어요',
                      _ => '아직 안 정했어요. 무게를 어떻게 적는지 골라주세요.',
                    },
                    style: const TextStyle(fontSize: 13, height: 1.4, color: N2.ink),
                  ),
                ),
              ),
            ]),
          ),
        ]),
        _title('내 몸', null),
        _card([
          _bodyRow('키', s.heightCm, 'cm',
              () => _editBody('키', 'cm', 'heightCm', s.heightCm, 100, 250)),
          _bodyRow('몸무게', s.weightKg, 'kg',
              () => _editBody('몸무게', 'kg', 'weightKg', s.weightKg, 20, 300)),
        ]),
      ],
    );
  }

  Widget _bodyRow(String name, double? value, String unit, VoidCallback onTap) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _row(
          name: name,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(value == null ? '적기' : '${_num(value)}$unit',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: value == null ? N2.inkSub : N2.ink)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 20, color: N2.inkSub),
          ]),
        ),
      );

  Widget _title(String title, String? sub) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: N2.ink)),
          if (sub != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: N2.inkSub)),
            ),
          ],
        ]),
      );

  /// 크림 카드, 줄 사이 점선
  Widget _card(List<Widget> rows) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: N2.box(radius: 20),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const CustomPaint(
                  size: Size(double.infinity, 1), painter: _DashedLinePainter()),
            rows[i],
          ],
        ]),
      );

  Widget _row({required String name, String? sub, required Widget trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
              if (sub != null)
                Text(sub, style: const TextStyle(fontSize: 12, color: N2.inkSub)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        trailing,
      ]),
    );
  }

  Widget _switch(bool on, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 56,
          height: 32,
          padding: const EdgeInsets.all(3),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: on ? N2.orange : const Color(0xFFEADBC4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: N2.line),
          ),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: N2.line)),
          ),
        ),
      );

  Widget _segment(Map<String, String> items, String? selected) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFEADBC4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: N2.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final e in items.entries)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: e.key == selected ? null : () => _update({'weightBasis': e.key}),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: e.key == selected
                    ? N2.box(gradient: N2.orangeGradient, radius: 11, shadow: const [])
                    : null,
                child: Text(e.value,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: e.key == selected ? N2.ink : const Color(0xFF8A6B4A))),
              ),
            ),
        ]),
      );
}

/// 키·몸무게 적는 창. 저장 = (값,) / 지우기 = (null,) / 취소 = null
class _NumberDialog extends StatefulWidget {
  final String label;
  final String unit;
  final double? now;
  final double min;
  final double max;
  const _NumberDialog(
      {required this.label,
      required this.unit,
      required this.now,
      required this.min,
      required this.max});

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _c =
      TextEditingController(text: widget.now == null ? '' : _num(widget.now!));
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final v = double.tryParse(_c.text);
    if (v == null || v < widget.min || v > widget.max) {
      setState(() => _error =
          '${_num(widget.min)}~${_num(widget.max)}${widget.unit} 사이로 적어주세요');
      return;
    }
    Navigator.pop<(double?,)>(context, (v,));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: N2.creamLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.label,
          style: const TextStyle(
              color: N2.ink, fontSize: 18, fontWeight: FontWeight.w700)),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
          LengthLimitingTextInputFormatter(5),
        ],
        onSubmitted: (_) => _save(),
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: N2.ink),
        decoration: n2InputDecoration(hint: widget.label)
            .copyWith(suffixText: widget.unit, errorText: _error),
      ),
      actions: [
        if (widget.now != null)
          TextButton(
            onPressed: () => Navigator.pop<(double?,)>(context, (null,)),
            child: const Text('지우기', style: TextStyle(color: N2.red)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소', style: TextStyle(color: N2.inkSub)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: N2.orange, foregroundColor: N2.ink),
          onPressed: _save,
          child: const Text('저장'),
        ),
      ],
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final double radius;
  final Color color;
  _DashedRRectPainter({required this.radius, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.7), Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.radius != radius || old.color != color;
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE0CDB0)
      ..strokeWidth = 1;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 4, 0.5), paint);
      x += 8;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
