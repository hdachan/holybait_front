import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models/auth_response.dart';
import '../../features/auth/provider/auth_provider.dart';
import '../session/reset_user_data.dart';
import '../widgets/n2.dart';

// 로그인 없이 둘러보기(게스트, 2026-12-28): 게스트는 운동 기록만.
// 모험·캐릭터를 누르면 이 창 → [구글 계정 연결]

/// "구글 계정을 연결하면 할 수 있어요" 창
Future<void> showGuestBlockedDialog(BuildContext context) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: N2.creamLight,
      title: const Text('구글 계정을 연결해 주세요',
          style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
      content: const Text(
          '모험·캐릭터는 구글 계정을 연결하면 할 수 있어요.\n지금까지 한 운동 기록과 신발코인은 그대로 이어져요.',
          style: TextStyle(color: N2.inkSub, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('나중에', style: TextStyle(color: N2.inkSub)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('구글 계정 연결',
              style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  if (go == true && context.mounted) await linkGuestToGoogle(context);
}

/// 게스트 계정에 구글 연결 → 성공하면 화면 정보를 비우고 처음(스플래시)부터 다시 불러옴
Future<void> linkGuestToGoogle(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final messenger = ScaffoldMessenger.of(context);
  var result = await auth.linkGoogle();
  if (!context.mounted) return;
  // 이미 가입한 구글 계정: 두 계정 숫자를 보여 주고 어느 기록으로 쓸지 고르게 함 (사용자 결정 2026-12-28)
  if (result == GuestLinkResult.needsConfirm && auth.linkConflict != null) {
    final conflict = auth.linkConflict!;
    String? choice;
    // 확인 창에서 [다시 고를게요]면 고르는 창으로 돌아감
    while (true) {
      choice = await _chooseAccount(context, conflict);
      if (choice == null || !context.mounted) return;
      if (await _confirmChoice(context, choice, conflict)) break;
      if (!context.mounted) return;
    }
    if (!context.mounted) return;
    result = await auth.linkGoogle(choice: choice);
    if (!context.mounted) return;
  }
  String? msg;
  switch (result) {
    case GuestLinkResult.linked:
      msg = '구글 계정을 연결했어요. 게스트 기록 그대로 이어서 써요.';
    case GuestLinkResult.switched:
      msg = '이미 가입한 구글 계정이라 그 계정으로 들어왔어요.';
    case GuestLinkResult.cancelled:
    case GuestLinkResult.needsConfirm:
      return;
    case GuestLinkResult.failed:
      messenger.showSnackBar(
          SnackBar(content: Text(auth.errorMessage ?? '연결하지 못했어요. 다시 해 주세요.')));
      return;
  }
  // 안내는 화면이 다 바뀐 뒤에 (바뀌는 중에 띄우면 사라지는 화면에 붙어 오류가 남)
  messenger.hideCurrentSnackBar();
  resetUserData(context);
  context.go('/');
  Future.delayed(const Duration(milliseconds: 1500), () {
    messenger.showSnackBar(SnackBar(content: Text(msg!)));
  });
}

// ── 이미 가입한 구글 계정: 기록 고르기 (2026-12-30 다시 만듦, 사용자 "잘못 누르면 날아갔다고 여길 수 있으니 명확하게") ──
// 1단계: 카드 2장 중 하나를 눌러 고름 (처음엔 아무것도 안 골라짐) → [이 기록으로 계속]
// 2단계: 안 고른 쪽 숫자를 빨간 칸으로 보여 주고 "확인했어요" 체크해야 버튼이 켜짐
// 서버 동작: 안 고른 쪽 기록은 지워지지 않고 DB에 남음 (관리자가 되돌릴 수 있음, 93번)

String _chars(AccountSummary s) => s.characterCount == 0 ? '없음' : 'Lv${s.topLevel} · ${s.characterCount}마리';
String _num(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

List<(String, String)> _stats(AccountSummary s) => [
      ('운동한 날', '${s.workoutDays}일'),
      ('신발코인', _num(s.shoeCoin)),
      ('골드', _num(s.gold)),
      ('캐릭터', _chars(s)),
    ];

Widget _statGrid(AccountSummary s, {Color valueColor = N2.ink}) => Column(children: [
      for (final (k, v) in _stats(s))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: Row(children: [
            Expanded(child: Text(k, style: const TextStyle(fontSize: 13, color: N2.inkSub, fontWeight: FontWeight.w600))),
            Text(v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: valueColor)),
          ]),
        ),
    ]);

Widget _bigButton(String label, VoidCallback? onTap, {bool danger = false}) => Opacity(
      opacity: onTap == null ? .4 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: danger ? null : N2.orangeGradient,
            color: danger ? const Color(0xFFD9483B) : null,
            border: Border.all(color: N2.line),
            boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w900, color: danger ? const Color(0xFFFFF6E8) : N2.ink)),
        ),
      ),
    );

Widget _ghostButton(String label, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 44,
        child: Center(
            child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: N2.inkSub))),
      ),
    );

Widget _sheetBox(BuildContext ctx, Widget child) => Dialog(
      backgroundColor: const Color(0xFFF8F1E6),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: N2.line)),
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 20, 18, 14), child: child),
    );

/// 어느 기록으로 쓸지: 'GUEST' / 'EXISTING' / null(취소)
Future<String?> _chooseAccount(BuildContext context, LinkConflict c) {
  String? picked;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      Widget card(String value, String title, String tag, AccountSummary s, String keep, String lose) {
        final on = picked == value;
        return GestureDetector(
          onTap: () => setState(() => picked = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFF3DD) : const Color(0xFFFFFBF3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? const Color(0xFFF3AC51) : const Color(0xFFD9C7A8), width: on ? 2.5 : 1.2),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                // 고름 동그라미
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? const Color(0xFFF3AC51) : Colors.white,
                    border: Border.all(color: on ? N2.line : const Color(0xFFC9A97C), width: 1.5),
                  ),
                  child: on ? const Icon(Icons.check_rounded, size: 15, color: N2.ink) : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: N2.ink)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: N2.chip, borderRadius: BorderRadius.circular(8)),
                  child: Text(tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: N2.inkSub)),
                ),
              ]),
              const SizedBox(height: 8),
              _statGrid(s),
              const SizedBox(height: 8),
              Text('✓ $keep', style: const TextStyle(fontSize: 12.5, height: 1.45, fontWeight: FontWeight.w700, color: Color(0xFF49711D))),
              Text('✕ $lose', style: const TextStyle(fontSize: 12.5, height: 1.45, fontWeight: FontWeight.w700, color: Color(0xFFA8281B))),
            ]),
          ),
        );
      }

      return _sheetBox(
        ctx,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('이미 가입한 구글 계정이에요',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: N2.ink)),
          const SizedBox(height: 6),
          const Text('이 구글 계정에는 이미 기록이 있어요.\n앞으로 쓸 기록을 하나만 골라 주세요.',
              style: TextStyle(fontSize: 14, height: 1.5, color: N2.inkSub, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          card('EXISTING', '기존 계정 기록 쓰기', '이 구글의 기록', c.existing, '예전에 쓰던 기록 그대로 이어서 써요',
              '지금 게스트 기록은 옮겨지지 않아요'),
          const SizedBox(height: 10),
          card('GUEST', '게스트 기록 쓰기', '지금 쓰는 기록', c.guest, '지금 게스트 기록을 이 구글에 붙여요',
              '기존 계정 기록은 이 구글로 다시 볼 수 없어요'),
          const SizedBox(height: 10),
          const Text('두 기록은 합쳐지지 않아요. 고르지 않은 기록도 지워지지는 않지만, 되돌리려면 문의가 필요해요.',
              style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF9A7A5A), fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          _bigButton(picked == null ? '위에서 하나를 골라 주세요' : '이 기록으로 계속',
              picked == null ? null : () => Navigator.pop(ctx, picked)),
          _ghostButton('취소 (게스트로 계속 쓰기)', () => Navigator.pop(ctx)),
        ]),
      );
    }),
  );
}

/// 한 번 더 확인: 안 고른 쪽 숫자를 빨간 칸으로 보여 주고, 확인 체크해야 버튼이 켜짐
Future<bool> _confirmChoice(BuildContext context, String choice, LinkConflict c) async {
  final guest = choice == 'GUEST';
  final lost = guest ? c.existing : c.guest;
  var checked = false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => _sheetBox(
        ctx,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(guest ? '게스트 기록으로 쓸까요?' : '기존 계정 기록으로 쓸까요?',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: N2.ink)),
          const SizedBox(height: 6),
          Text(
              guest
                  ? '이 구글로 로그인하면 지금 게스트 기록이 열려요.'
                  : '이 구글의 예전 기록으로 바뀌어요.',
              style: const TextStyle(fontSize: 14, height: 1.5, color: N2.inkSub, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFBE3DC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE9A08E)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(guest ? '⚠ 앱에서 더 이상 볼 수 없는 기록 (기존 계정)' : '⚠ 앱에서 더 이상 볼 수 없는 기록 (게스트)',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFFA8281B))),
              const SizedBox(height: 8),
              _statGrid(lost, valueColor: const Color(0xFFA8281B)),
            ]),
          ),
          const SizedBox(height: 10),
          const Text('기록이 지워지는 건 아니에요. 되돌려야 하면 설정 > 문의하기로 알려 주세요.',
              style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF9A7A5A), fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => setState(() => checked = !checked),
            behavior: HitTestBehavior.opaque,
            child: Row(children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: checked ? const Color(0xFFD9483B) : Colors.white,
                  border: Border.all(color: checked ? N2.line : const Color(0xFFC9A97C), width: 1.5),
                ),
                child: checked ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('위 기록을 앱에서 볼 수 없게 되는 걸 확인했어요',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: N2.ink)),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _bigButton(guest ? '게스트 기록으로 쓸게요' : '기존 계정 기록으로 쓸게요',
              checked ? () => Navigator.pop(ctx, true) : null,
              danger: true),
          _ghostButton('‹ 다시 고를게요', () => Navigator.pop(ctx, false)),
        ]),
      ),
    ),
  );
  return ok == true;
}

