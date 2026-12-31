import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../data/models/adventure_model.dart';

/// 배틀 팝업 (시안 holyhabit_battle_popup.zip, 2026-12-30): 결과 · 모험 그만두기
/// 내용·동작은 예전 팝업 그대로, 모양만 시안

const _paper = Color(0xFFF8F1E6);
const _line = Color(0xFF5A3A20);
const _ink = Color(0xFF2B1A10);
const _sub = Color(0xFF7A5A3A);
const _barrier = Color(0x9E2B1A10); // rgba(43,26,16,.62)

/// 팝업 카드 (뿅 하고 커지며 나옴)
class _PopCard extends StatelessWidget {
  const _PopCard({required this.top, required this.child});
  final double top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        builder: (_, t, c) {
          // .85 → 1.03(60%) → 1
          final s = t < .6 ? .85 + (1.03 - .85) * Curves.easeOut.transform(t / .6) : 1.03 - .03 * ((t - .6) / .4);
          return Opacity(opacity: (t / .6).clamp(0.0, 1.0), child: Transform.scale(scale: s, child: c));
        },
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            width: 330,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: EdgeInsets.fromLTRB(20, top, 20, 20),
            decoration: BoxDecoration(
              color: _paper,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _line),
              boxShadow: const [
                BoxShadow(color: Color(0x665A3A20), offset: Offset(0, 4)),
                BoxShadow(color: Color(0x4D000000), offset: Offset(0, 20), blurRadius: 40),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 주황 큰 버튼
Widget _orangeButton(String label, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      child: Container(
        height: 54,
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
        child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _ink)),
      ),
    );

// ── 모험 그만두기 ──────────────────────────────

const _doorSvg =
    '<svg viewBox="0 0 24 24"><path d="M5 3h10v18H5z" fill="#C88A55" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/><path d="M15 3l4 2v14l-4 2" fill="#8C6A4A" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/><circle cx="12.5" cy="12" r="1.1" fill="#F8C24C"/></svg>';
const _warnSvg =
    '<svg viewBox="0 0 24 24"><path d="M12 3 L22 20 L2 20 Z" fill="#D9483B" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M12 9v5" stroke="#FFF6E8" stroke-width="2.4" stroke-linecap="round"/><circle cx="12" cy="17" r="1.3" fill="#FFF6E8"/></svg>';

/// true = 나가기, false/null = 계속 싸우기
Future<bool?> showLeaveBattleDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierColor: _barrier,
    builder: (ctx) => _PopCard(
      top: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('모험을 그만둘까요?',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.5, color: _ink)),
              const SizedBox(height: 8),
              const Text('지금 나가면 이 모험은 여기서 끝나요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.55, color: _line)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBE3DC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE9A08E)),
                ),
                child: Row(children: [
                  SvgPicture.string(_warnSvg, width: 22, height: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('지금까지 모은 보상은 받을 수 없어요',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.45, color: Color(0xFFA8281B))),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              _orangeButton('계속 싸우기', () => Navigator.pop(ctx, false)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => Navigator.pop(ctx, true),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD9483B), width: 1.5),
                  ),
                  child: const Text('나가기',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFD9483B))),
                ),
              ),
            ],
          ),
          // 위에 걸친 문 동그라미
          Positioned(
            top: -48 - 34,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFF6E6), Color(0xFFFDE8C5)],
                    stops: [0, .55],
                  ),
                  border: Border.all(color: _line, width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 3))],
                ),
                child: SvgPicture.string(_doorSvg, width: 34, height: 34),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ── 결과 ──────────────────────────────

String _ribbonSvg(String body, String tail) =>
    '<svg viewBox="0 0 250 58"><path d="M8 18 L30 18 L30 48 L18 40 L8 48 Z" fill="$tail" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M242 18 L220 18 L220 48 L232 40 L242 48 Z" fill="$tail" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><rect x="22" y="4" width="206" height="40" rx="10" fill="$body" stroke="#5A3A20" stroke-width="1.3"/><rect x="24" y="6" width="202" height="12" rx="6" fill="#FFFFFF" opacity=".3"/></svg>';

const _expSvg =
    '<svg viewBox="0 0 24 24"><path d="M12 2.8l2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.6l-5.4 2.9 1.1-6.1L3.2 9.2l6.1-.8z" fill="#9BD25C" stroke="#5A3A20" stroke-width="1.4" stroke-linejoin="round"/><path d="M9.5 9.5l1.4-2.6" stroke="#FFFFFF" stroke-width="1.4" stroke-linecap="round" opacity=".8"/></svg>';
const _goldSvg =
    '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9.2" fill="#F8C24C" stroke="#5A3A20" stroke-width="1.4"/><circle cx="12" cy="12" r="6" fill="none" stroke="#C98A1E" stroke-width="1.3"/><path d="M8.6 9.4 C9.6 8.2 11 7.6 12.4 7.8" fill="none" stroke="#FFF6E0" stroke-width="1.4" stroke-linecap="round"/></svg>';
const _materialSvg =
    '<svg viewBox="0 0 24 24"><rect x="3" y="6" width="18" height="5" rx="1.5" fill="#C88A55" stroke="#5A3A20" stroke-width="1.4"/><rect x="3" y="13" width="18" height="5" rx="1.5" fill="#B5763F" stroke="#5A3A20" stroke-width="1.4"/><path d="M7 8.5h6M9 15.5h7" stroke="#8C6A4A" stroke-width="1.1" stroke-linecap="round"/></svg>';

/// 결과 팝업. 보상은 이미 받은 뒤라 버튼은 [확인]
Future<void> showBattleResultDialog(
  BuildContext context, {
  required BattleConfirmResult result,
  required String monsterName,
  required int turns,
  required bool timeout,
}) {
  final win = result.isWin;
  final title = win ? '승리!' : (timeout ? '시간 초과' : '패배');
  final sub = win
      ? '$monsterName${_josa(monsterName, '을', '를')} 물리쳤어요 · $turns턴'
      : (timeout ? '50턴 안에 쓰러뜨리지 못했어요' : '$monsterName에게 졌어요 · $turns턴');

  final tiles = <(String, String, String)>[
    if (win) (_expSvg, '+${result.expGained}', '경험치'),
    if (win) (_goldSvg, '+${result.goldGained}', '골드'),
    if (win && result.materialGained > 0) (_materialSvg, '+${result.materialGained}', '흔한 재료'),
  ];
  final extras = <String>[
    if (result.levelsGained > 0) '⬆️ 레벨업 ${result.levelsGained}번!',
    if (result.hasDroppedCharacter) '🎁 캐릭터 획득 · ${result.droppedCharacterName}',
    if (result.pieceGained != null) '💎 ${result.pieceGained} +1',
    if (result.openedStage != null) '🔓 ${result.openedStage} 열림!',
  ];

  // 경험치 막대: 받기 전 → 받은 뒤 (레벨업했으면 0부터)
  final req = result.requiredExp <= 0 ? 1 : result.requiredExp;
  final to = (result.newExp / req).clamp(0.0, 1.0);
  final before = result.levelsGained > 0 ? 0 : result.newExp - (win ? result.expGained : 0);
  final from = (before / req).clamp(0.0, to);

  return showDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: _barrier,
    builder: (ctx) => _PopCard(
      top: 54,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(sub,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _sub)),
              if (tiles.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _FadeUp(delayMs: 250 + i * 100, child: _rewardTile(tiles[i]))),
                  ],
                ]),
              ],
              // 패배 (시안 holyhabit_defeat_roulette.zip): 응원 한 줄 + 챙긴 재료 한 줄
              if (!win) ...[
                const SizedBox(height: 8),
                const Text('다음엔 더 강해져서 다시 도전해요!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _ink)),
                if (result.materialGained > 0) ...[
                  const SizedBox(height: 14),
                  _FadeUp(
                    delayMs: 250,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBF3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _line),
                        boxShadow: const [BoxShadow(color: Color(0x2E5A3A20), offset: Offset(0, 2))],
                      ),
                      child: Row(children: [
                        SvgPicture.string(_materialSvg, width: 26, height: 26),
                        const SizedBox(width: 12),
                        const Expanded(
                            child: Text('흔한 재료',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink))),
                        Text('+${result.materialGained}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _ink)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('져도 재료는 조금 챙겼어요',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF9A7A5A))),
                  ),
                ],
              ],
              for (final e in extras) ...[
                const SizedBox(height: 8),
                _FadeUp(
                  delayMs: 550,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1D6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF3AC51)),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink)),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFEFE4D2), borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  Row(children: [
                    Container(
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xFF49711D), borderRadius: BorderRadius.circular(6)),
                      child: Text('Lv.${result.newLevel}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFFFF6E8))),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text('다음 레벨까지',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink)),
                    ),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '${result.newExp} '),
                      TextSpan(text: '/ ${result.requiredExp} EXP', style: const TextStyle(color: Color(0xFF9A7A5A))),
                    ]), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _line)),
                  ]),
                  const SizedBox(height: 8),
                  _ExpBar(from: from, to: to),
                ]),
              ),
              const SizedBox(height: 18),
              _orangeButton('확인', () => Navigator.pop(ctx)),
            ],
          ),
          // 위에 걸친 리본
          Positioned(
            top: -54 - 6,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 250,
                height: 58,
                child: Stack(children: [
                  SvgPicture.string(
                      win ? _ribbonSvg('#F3AC51', '#B5701F') : _ribbonSvg('#9A8370', '#6E5A48'),
                      width: 250,
                      height: 58),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 4,
                    height: 40,
                    child: Center(child: _strokeText(title)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 받침이 있으면 a, 없으면 b (분홍 뱀을 / 나뭇잎 몬스터를)
String _josa(String w, String a, String b) {
  if (w.isEmpty) return a;
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return a;
  return (c - 0xAC00) % 28 == 0 ? b : a;
}

Widget _strokeText(String t) {
  const style = TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1);
  return Stack(children: [
    Text(t,
        style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeJoin = StrokeJoin.round
              ..color = _line)),
    Text(t, style: style.copyWith(color: const Color(0xFFFFF6E8))),
  ]);
}

Widget _rewardTile((String, String, String) t) => Container(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
        boxShadow: const [BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 2))],
      ),
      child: Column(children: [
        SvgPicture.string(t.$1, width: 30, height: 30),
        const SizedBox(height: 4),
        Text(t.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, height: 1, color: _ink)),
        const SizedBox(height: 4),
        Text(t.$3, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _sub)),
      ]),
    );

/// 아래에서 살짝 올라오며 나타남
class _FadeUp extends StatelessWidget {
  const _FadeUp({required this.delayMs, required this.child});
  final int delayMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = delayMs + 350;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, t, c) {
        final k = Curves.easeOut.transform(((t * total - delayMs) / 350).clamp(0.0, 1.0));
        return Opacity(opacity: k, child: Transform.translate(offset: Offset(0, 10 * (1 - k)), child: c));
      },
      child: child,
    );
  }
}

/// 경험치 막대: 진한 초록 = 받기 전, 밝은 초록이 0.6초 뒤 0.9초 동안 늘어남
class _ExpBar extends StatelessWidget {
  const _ExpBar({required this.from, required this.to});
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 14,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0xFF4A3020),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: _line),
      ),
      child: LayoutBuilder(builder: (_, c) {
        Widget bar(double f, Decoration d) =>
            Positioned(left: 0, top: 0, bottom: 0, width: c.maxWidth * f, child: DecoratedBox(decoration: d));
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1500),
          builder: (_, t, __) {
            final k = Curves.easeOut.transform(((t * 1500 - 600) / 900).clamp(0.0, 1.0));
            return Stack(children: [
              bar(from, BoxDecoration(color: const Color(0xFF7FA94A), borderRadius: BorderRadius.circular(5))),
              bar(
                from + (to - from) * k,
                BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF9BD25C), Color(0xFF6FAF3A)],
                  ),
                ),
              ),
            ]);
          },
        );
      }),
    );
  }
}
