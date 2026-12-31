import 'package:flutter/material.dart';
import '../../../core/analytics/analytics.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../auth/provider/auth_provider.dart';
import '../../../core/guest/guest_gate.dart';
import '../../step/step_provider.dart';
import '../../../core/session/reset_user_data.dart';
import '../../../core/constants/link_constants.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/view_mode/view_mode_provider.dart';
import '../../main/provider/main_provider.dart';
import '../../../core/widgets/max_width.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationEnabled = true;
  bool _analyticsEnabled = true;
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _loadNotificationEnabled();
  }

  Future<void> _loadNotificationEnabled() async {
    final enabled = await PushService.isEnabled();
    final stats = await Analytics.isEnabled();
    if (mounted) {
      setState(() {
        _notificationEnabled = enabled;
        _analyticsEnabled = stats;
      });
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _appVersion = info.version);
    } catch (_) {
      if (mounted) setState(() => _appVersion = '1.0.0');
    }
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('링크를 열 수 없습니다.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final marketingAgreed = auth.marketingAgreed;

    return ColoredBox(
      color: N2.bg,
      child: MaxSafeArea(
        bottom: false,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text('설정',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: N2.ink)),
              ),
              // ── 화면 모드 (2026-12-08 시안 basic/02_settings) ──
              _SectionHeader(title: '화면 모드'),
              const _ModeCard(),

              // ── 게스트: 구글 계정 연결 (2026-12-28) ──
              if (auth.isGuest) ...[
                _SectionHeader(title: '구글 계정 연결'),
                const _GuestLinkCard(),
              ],

              // ── 계정 정보 ──
              _SectionHeader(title: '계정 정보'),
              _Card(children: [
                _InfoTile(label: '닉네임', value: user?.nickname ?? '-'),
                if (!auth.isGuest)
                  _InfoTile(label: '이메일', value: user?.email ?? '-'),
                _InfoTile(
                    label: '로그인 방식',
                    value: auth.isGuest ? '게스트' : _providerName(user?.provider)),
                _InfoTile(label: '가입일', value: _formatDate(user?.createdAt)),
              ]),

              // ── 계정 ──
              _SectionHeader(title: '계정'),
              _Card(children: [
                // 게스트는 프로필(닉네임) 수정 없음 — 구글을 연결하면 구글 이름으로 바뀜
                if (!auth.isGuest)
                _ActionTile(
                  icon: Icons.person_outline,
                  label: '프로필 수정',
                  onTap: () => _showEditNicknameDialog(context),
                ),
                _SwitchTile(
                  icon: Icons.notifications_outlined,
                  label: '알림 받기',
                  value: _notificationEnabled,
                  onChanged: (v) {
                    setState(() => _notificationEnabled = v);
                    PushService.setEnabled(v, marketingAgreed: marketingAgreed);
                  },
                ),
                _SwitchTile(
                  icon: Icons.campaign_outlined,
                  label: '마케팅 정보 수신',
                  value: marketingAgreed,
                  onChanged: (v) async {
                    await auth.updateMarketingConsent(v);
                    // 이벤트 알림은 마케팅 동의한 사람만 받음
                    PushService.syncTopics(marketingAgreed: auth.marketingAgreed);
                  },
                ),
                _SwitchTile(
                  icon: Icons.insights_outlined,
                  label: '앱 사용 통계 보내기',
                  value: _analyticsEnabled,
                  onChanged: (v) {
                    setState(() => _analyticsEnabled = v);
                    Analytics.setEnabled(v);
                  },
                ),
              ]),

              // ── 개인정보 ──
              _SectionHeader(title: '개인정보'),
              _Card(children: [
                _ActionTile(
                  icon: Icons.privacy_tip_outlined,
                  label: '개인정보 처리방침',
                  onTap: () => _openLink(LinkConstants.privacyPolicy),
                ),
                _ActionTile(
                  icon: Icons.description_outlined,
                  label: '이용약관',
                  onTap: () => _openLink(LinkConstants.terms),
                ),
              ]),

              // ── 고객 지원 ──
              _SectionHeader(title: '고객 지원'),
              _Card(children: [
                _ActionTile(
                  icon: Icons.bug_report_outlined,
                  label: '문의하기 / 버그 제보',
                  onTap: () => _openLink(LinkConstants.contact),
                ),
              ]),

              // ── 앱 정보 ──
              _SectionHeader(title: '앱 정보'),
              _Card(children: [
                _InfoTile(
                    label: '앱 버전',
                    value: _appVersion.isEmpty ? '-' : _appVersion),
                _ActionTile(
                  icon: Icons.history,
                  label: '업데이트 내역',
                  onTap: () => _showUpdateHistory(context),
                ),
              ]),

              // ── 계정 관리 ──
              _SectionHeader(title: '계정 관리'),
              _Card(children: [
                _ActionTile(
                  icon: Icons.logout_rounded,
                  label: '로그아웃',
                  onTap: () => _showLogoutDialog(context),
                ),
                _ActionTile(
                  icon: Icons.person_remove_outlined,
                  label: '회원 탈퇴',
                  color: N2.red,
                  onTap: () => _showWithdrawDialog(context),
                ),
              ]),

            ],
          ),
      ),
    );
  }

  /// GOOGLE → Google
  String _providerName(String? p) {
    if (p == null || p.isEmpty) return '-';
    final low = p.toLowerCase();
    return low[0].toUpperCase() + low.substring(1);
  }

  void _showEditNicknameDialog(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final controller = TextEditingController(text: auth.user?.nickname ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: N2.creamLight,
          title: const Text('프로필 수정',
              style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
          content: TextField(
            controller: controller,
            maxLength: 12,
            style: const TextStyle(color: N2.ink),
            decoration: InputDecoration(
              labelText: '닉네임',
              labelStyle: const TextStyle(color: N2.inkSub),
              hintText: '2~12자로 입력해주세요',
              hintStyle:
              TextStyle(color: N2.inkSub.withOpacity(0.5)),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: isSaving
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: Text('취소',
                  style:
                  TextStyle(color: N2.inkSub)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: N2.orange,
                  foregroundColor: N2.ink),
              onPressed: isSaving
                  ? null
                  : () async {
                final nickname = controller.text.trim();
                if (nickname.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('닉네임을 입력해주세요.')),
                  );
                  return;
                }
                setDialogState(() => isSaving = true);
                final success =
                await auth.updateNickname(nickname);
                setDialogState(() => isSaving = false);
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(success
                        ? '닉네임이 변경되었습니다.'
                        : (auth.errorMessage ??
                        '닉네임 변경에 실패했습니다.')),
                    backgroundColor: success
                        ? N2.green
                        : N2.red,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    margin:
                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  ),
                );
              },
              child: isSaving
                  ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: N2.ink))
                  : const Text('저장'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '-';
    try {
      final dt = DateTime.parse(dateStr);
      return '${dt.year}.${dt.month.toString().padLeft(2, '0')}.${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return '-';
    }
  }

  void _showUpdateHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: const Text('업데이트 내역',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _UpdateHistoryItem(version: 'v1.0.0', note: '첫 출시'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기',
                style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: const Text('로그아웃',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        content: Text(
            context.read<AuthProvider>().isGuest
                ? '게스트는 로그아웃하면 지금까지 한 기록을 다시 볼 수 없어요.\n기록을 남기려면 먼저 구글 계정을 연결해 주세요.\n\n로그아웃 하시겠습니까?'
                : '로그아웃 하시겠습니까?',
            style: const TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('취소',
                style:
                TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              // 로그아웃 전에 지난 걸음을 이 계정으로 저장
              await context.read<StepProvider>().sendPendingBeforeLogout();
              if (!context.mounted) return;
              await context.read<AuthProvider>().logout();
              if (!context.mounted) return;
              resetUserData(context);
              context.go('/login');
            },
            child: const Text('로그아웃',
                style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showWithdrawDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: const Text('회원 탈퇴',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        // 게스트는 다시 로그인할 방법이 없어서 복구 안내를 빼고 바로 못 찾는다고 알림 (2026-12-28)
        content: Text(
            context.read<AuthProvider>().isGuest
                ? '게스트로 쓴 운동 기록과 신발코인을 다시 볼 수 없게 되고, 30일 뒤 모두 삭제돼요.\n게스트는 다시 들어올 방법이 없어 복구할 수 없어요.\n\n정말 탈퇴하시겠습니까?'
                : '탈퇴하면 30일 뒤 운동 기록, 캐릭터, 재화 등 모든 데이터가 삭제되며 그 뒤에는 복구할 수 없습니다.\n30일 안에 다시 로그인하면 복구할 수 있어요.\n\n정말 탈퇴하시겠습니까?',
            style: const TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('취소',
                style:
                TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final ok = await context.read<AuthProvider>().withdraw();
              if (!context.mounted) return;
              // 실패하면 계정이 그대로이므로 로그인 화면으로 보내지 않고 안내
              if (!ok) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('탈퇴에 실패했습니다. 잠시 후 다시 시도해주세요.'),
                  backgroundColor: Colors.red,
                ));
                return;
              }
              resetUserData(context);
              context.go('/login');
            },
            child: const Text('탈퇴',
                style: TextStyle(color: N2.red)),
          ),
        ],
      ),
    );
  }
}

// ── 섹션 헤더 ──
// 게스트에게만: 구글 계정을 연결하면 기록이 안전하고 모험·캐릭터가 열림
class _GuestLinkCard extends StatelessWidget {
  const _GuestLinkCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: N2.box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('지금은 게스트로 쓰고 있어요',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: N2.ink)),
          const SizedBox(height: 6),
          const Text(
              '앱을 지우거나 폰을 바꾸면 기록을 찾을 수 없어요.\n구글 계정을 연결하면 기록과 신발코인이 그대로 이어지고 모험·캐릭터도 열려요.',
              style: TextStyle(fontSize: 13.5, color: N2.inkSub, height: 1.5)),
          const SizedBox(height: 12),
          N2Button(
            label: '구글 계정 연결',
            kind: N2ButtonKind.orange,
            height: 48,
            onPressed: () => linkGuestToGoogle(context),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Text(title,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: N2.inkSub)),
    );
  }
}

// ── 카드 (시안 N2: 크림 + 1px 갈색 선, 줄 사이 옅은 선) ──
class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: N2.box(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: List.generate(children.length * 2 - 1, (i) {
            if (i.isEven) return children[i ~/ 2];
            return const Divider(
                height: 1.5, thickness: 1.5, color: Color(0xFFE6CFAB));
          }),
        ),
      ),
    );
  }
}

// ── 정보 표시 ──
class _InfoTile extends StatelessWidget {
  final String label;
  final String value;
  const _InfoTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500, color: N2.inkSub)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: N2.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 탭하면 이동/실행 ──
class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = N2.ink,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color == N2.ink ? N2.line : color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: color)),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20, color: N2.inkSub),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 토글 스위치 (주황 알약 + 크림 동그라미) ──
class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: N2.line),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: N2.ink)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(2),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  gradient: value ? N2.orangeGradient : null,
                  color: value ? null : const Color(0xFFE3D3B8),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: N2.line),
                ),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    gradient: N2.creamGradient,
                    shape: BoxShape.circle,
                    border: Border.all(color: N2.line),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 업데이트 내역 항목 ──
class _UpdateHistoryItem extends StatelessWidget {
  final String version;
  final String note;
  const _UpdateHistoryItem({required this.version, required this.note});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(version,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: N2.ink)),
          const SizedBox(height: 2),
          Text(note,
              style: TextStyle(
                  fontSize: 13, color: N2.inkSub)),
        ],
      ),
    );
  }
}
// ── 화면 모드: 기본 / 집중모드 (누르면 바로 바뀜. 집중모드 = 홈만, 하단 바 없음) ──
class _ModeCard extends StatelessWidget {
  const _ModeCard();

  @override
  Widget build(BuildContext context) {
    final focus = context.watch<ViewModeProvider>().isFocus;
    void choose(bool f) {
      if (f == focus) return;
      context.read<MainProvider>().setIndex(0); // 돌아왔을 때 홈부터
      context.read<ViewModeProvider>().setFocus(f);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: N2.box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ModeOption(
                    selected: !focus,
                    title: '기본',
                    sub: '홀리, 코인, 모험까지 전부',
                    preview: const _BasicPreview(),
                    onTap: () => choose(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeOption(
                    selected: focus,
                    title: '집중모드',
                    sub: '운동 기능만 깔끔하게',
                    preview: const _FocusPreview(),
                    onTap: () => choose(true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('집중모드에서는 캐릭터와 코인, 하단 바가 숨겨져요. 운동 기록은 그대로예요.',
              style: TextStyle(fontSize: 12, height: 1.45, color: N2.inkSub)),
        ],
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  final bool selected;
  final String title;
  final String sub;
  final Widget preview;
  final VoidCallback onTap;

  const _ModeOption({
    required this.selected,
    required this.title,
    required this.sub,
    required this.preview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: N2.creamLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? N2.orange : const Color(0xFFE6CFAB),
              width: selected ? 2.5 : 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 칸이 좁으면(아주 작은 폰) 그림이 넘치지 않게 120×75 크기로 그려서 줄여 넣음
            AspectRatio(
              aspectRatio: 1.6,
              child: LayoutBuilder(
                builder: (_, box) => box.maxHeight < 75
                    ? FittedBox(child: SizedBox(width: 120, height: 75, child: preview))
                    : preview,
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: N2.ink)),
              ),
              if (selected)
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                      color: N2.orange,
                      shape: BoxShape.circle,
                      border: Border.all(color: N2.line)),
                  child: const Icon(Icons.check_rounded, size: 15, color: N2.ink),
                ),
            ]),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 11, color: N2.inkSub)),
          ],
        ),
      ),
    );
  }
}

/// 기본 모드 작은 그림 (크림 화면 + 주황 패널 + 미어캣)
class _BasicPreview extends StatelessWidget {
  const _BasicPreview();

  @override
  Widget build(BuildContext context) {
    Widget bar(double h, Color c, {double? w}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(h / 2),
            border: Border.all(color: const Color(0xFFD9B98F), width: 0.8)));
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF5EEE3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE6CFAB)),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            bar(8, N2.creamLight, w: 18),
            const Spacer(),
            bar(8, N2.creamLight, w: 14),
            const SizedBox(width: 3),
            bar(8, N2.creamLight, w: 14),
          ]),
          const SizedBox(height: 6),
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.all(5),
              alignment: Alignment.bottomCenter,
              decoration: N2.box(gradient: N2.orangeGradient, radius: 6, shadow: const []),
              child: bar(6, N2.ink),
            ),
          ),
          const SizedBox(height: 5),
          bar(6, const Color(0xFFF8E2BF)),
          const SizedBox(height: 4),
          bar(6, const Color(0xFFF8E2BF)),
        ]),
        Positioned(
          right: -2,
          top: 2,
          child: Image.asset('assets/images/n2/meerkat_face_scarf.png', width: 22),
        ),
      ]),
    );
  }
}

/// 집중모드 작은 그림 (흰 카드 + 회색 줄 + 파란 버튼)
class _FocusPreview extends StatelessWidget {
  const _FocusPreview();

  @override
  Widget build(BuildContext context) {
    Widget bar(double h, Color c, {double? w}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(h / 2)));
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E8EB)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          bar(6, const Color(0xFF191F28), w: 14),
          const Spacer(),
          bar(6, const Color(0xFFE5E8EB), w: 18),
        ]),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(6)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                bar(5, const Color(0xFF191F28), w: 70),
                bar(4, const Color(0xFFB0B8C1), w: 80),
                bar(4, const Color(0xFFB0B8C1), w: 60),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        bar(6, const Color(0xFF3182F6)),
      ]),
    );
  }
}
