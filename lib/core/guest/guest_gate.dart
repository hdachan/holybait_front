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
    final choice = await _chooseAccount(context, auth.linkConflict!);
    if (choice == null || !context.mounted) return;
    final ok = await _confirmChoice(context, choice);
    if (!ok || !context.mounted) return;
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

/// 어느 기록으로 쓸지: 'GUEST' / 'EXISTING' / null(취소)
Future<String?> _chooseAccount(BuildContext context, LinkConflict c) {
  Widget row(String label, String g, String e) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(flex: 4, child: Text(label, style: const TextStyle(fontSize: 13.5, color: N2.inkSub))),
          Expanded(flex: 3, child: Text(g, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: N2.ink))),
          Expanded(flex: 3, child: Text(e, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: N2.ink))),
        ]),
      );
  String chars(AccountSummary s) => s.characterCount == 0 ? '없음' : 'Lv${s.topLevel} · ${s.characterCount}마리';
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: N2.creamLight,
      title: const Text('이미 가입한 구글 계정이에요',
          style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('어느 기록으로 쓸까요? 고르지 않은 쪽은 이 구글로 다시 볼 수 없어요.',
              style: TextStyle(color: N2.inkSub, height: 1.5)),
          const SizedBox(height: 12),
          row('', '게스트 (지금)', '기존 계정'),
          const Divider(height: 8),
          row('운동한 날', '${c.guest.workoutDays}일', '${c.existing.workoutDays}일'),
          row('신발코인', '${c.guest.shoeCoin}', '${c.existing.shoeCoin}'),
          row('골드', '${c.guest.gold}', '${c.existing.gold}'),
          row('캐릭터', chars(c.guest), chars(c.existing)),
        ],
      ),
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('취소', style: TextStyle(color: N2.inkSub)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'GUEST'),
          child: const Text('게스트 기록으로 계속',
              style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'EXISTING'),
          child: const Text('기존 계정으로 들어가기',
              style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

/// 한 번 더 확인 (고르지 않은 쪽은 이 구글로 다시 못 봄)
Future<bool> _confirmChoice(BuildContext context, String choice) async {
  final guest = choice == 'GUEST';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: N2.creamLight,
      title: Text(guest ? '게스트 기록으로 계속할까요?' : '기존 계정으로 들어갈까요?',
          style: const TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
      content: Text(
          guest
              ? '이 구글로 로그인하면 이제 지금 게스트 기록이 열려요.\n기존 계정의 기록은 이 구글로 다시 볼 수 없어요.'
              : '기존 계정의 기록으로 바뀌어요.\n지금 게스트 기록은 옮겨지지 않고 다시 볼 수 없어요.',
          style: const TextStyle(color: N2.inkSub, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소', style: TextStyle(color: N2.inkSub)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('네, 그렇게 할게요',
              style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return ok == true;
}
