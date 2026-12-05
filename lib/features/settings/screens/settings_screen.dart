import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../auth/provider/auth_provider.dart';
import '../../step/step_provider.dart';
import '../../../core/session/reset_user_data.dart';
import '../../../core/constants/link_constants.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/n2.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationEnabled = true;
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _loadNotificationEnabled();
  }

  Future<void> _loadNotificationEnabled() async {
    final enabled = await PushService.isEnabled();
    if (mounted) setState(() => _notificationEnabled = enabled);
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
      child: SafeArea(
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
              // ── 계정 정보 ──
              _SectionHeader(title: '계정 정보'),
              _Card(children: [
                _InfoTile(label: '닉네임', value: user?.nickname ?? '-'),
                _InfoTile(label: '이메일', value: user?.email ?? '-'),
                _InfoTile(label: '로그인 방식', value: _providerName(user?.provider)),
                _InfoTile(label: '가입일', value: _formatDate(user?.createdAt)),
              ]),

              // ── 계정 ──
              _SectionHeader(title: '계정'),
              _Card(children: [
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
        content: const Text('로그아웃 하시겠습니까?',
            style: TextStyle(color: N2.inkSub)),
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
        content: const Text('탈퇴하면 운동 기록, 캐릭터, 재화 등 모든 데이터가 삭제되며 복구할 수 없습니다.\n정말 탈퇴하시겠습니까?',
            style: TextStyle(color: N2.inkSub)),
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