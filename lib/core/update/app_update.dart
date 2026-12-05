import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../network/api_client.dart';

/// 앱 업데이트 확인 (2026-12-05: 스플래시에만 있던 코드를 여기로 모음)
///
/// 언제 확인하나
/// - 앱을 켤 때 (SplashScreen)
/// - 다른 앱을 보다가 돌아올 때 (startWatching, 30초에 1번까지)
///
/// 업데이트 규칙 (사용자 결정, 서버 AppSettingService 주석과 같음)
/// - 최신 버전과 앞자리·가운데 자리가 다르면 강제 업데이트 (예: 1.0.x → 1.1.0)
/// - 마지막 자리만 다르면 팝업 없음 (예: 1.0.0 → 1.0.3, 스토어 자동 업데이트에 맡김)
/// - minVersion 미만도 강제
///
/// 2026-12-05 같은 응답으로 점검 모드·공지도 받음 (관리자 사이트에서 켬)
/// - 점검 중이면 "점검 중" 창(닫을 수 없음, [다시 확인]). 서버도 일반 요청을 503_001 로 거절 → 인터셉터가 같은 창을 띄움
/// - 공지는 홈(MainScreen)에 들어갈 때·앱으로 돌아올 때 기기마다 공지 번호당 1번
///
/// 모든 서버 요청에는 `X-App-Version` 헤더로 이 앱 버전이 붙음 (ApiClient).
/// 지금 서버는 읽지 않음 → 나중에 서버 API가 크게 바뀔 때 예전 앱 요청을 거절하는 데 씀
class AppUpdate {
  AppUpdate._();

  static const playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.holyhabit.holyhabit';
  static const appStoreUrl = 'https://apps.apple.com/app/holyhabit/id000000000';

  static String? _version;

  /// 이 앱 버전 (예: "1.0.1"). init() 전이나 읽기 실패면 null
  static String? get version => _version;

  /// main()에서 한 번. 실패해도 앱은 그대로 실행
  static Future<void> init() async {
    try {
      _version = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      _version = null;
    }
  }

  static bool _dialogShowing = false;
  static DateTime? _lastCheck;

  /// 서버에 버전을 물어보고, 강제 업데이트면 팝업을 띄움.
  /// 반환: 계속 진행해도 되면 true (강제 업데이트면 false). 서버 확인 실패면 true
  static Future<bool> checkAndPrompt(BuildContext context) async {
    _lastCheck = DateTime.now();
    final current = _version;
    if (current == null) return true;
    try {
      final res = await ApiClient.dio.get('/app/version');
      _rememberNotice(res.data['notice']);
      if (res.data['maintenance'] == true && context.mounted) {
        // 점검이 끝날 때까지 기다림 (다시 확인 → 꺼져 있으면 닫힘)
        await showMaintenance(context, res.data['maintenanceMessage'] as String?);
      }
      final minVersion = res.data['minVersion'] as String;
      final latestVersion = res.data['latestVersion'] as String;
      if (!needsForceUpdate(current, minVersion, latestVersion)) return true;
      if (context.mounted) await _showForceDialog(context);
      return false;
    } catch (_) {
      return true;
    }
  }

  static bool needsForceUpdate(String current, String minVersion, String latestVersion) {
    return _isOlderMajorMinor(current, latestVersion) || _isOlderVersion(current, minVersion);
  }

  // 앞자리·가운데 자리만 비교 (1.0.x < 1.1.0 이면 true, 1.0.0 vs 1.0.3 은 false)
  static bool _isOlderMajorMinor(String current, String target) {
    final c = current.split('.').map(int.parse).toList();
    final t = target.split('.').map(int.parse).toList();
    for (int i = 0; i < 2; i++) {
      if (c[i] < t[i]) return true;
      if (c[i] > t[i]) return false;
    }
    return false;
  }

  // 버전 비교 (1.0.0 형식)
  static bool _isOlderVersion(String current, String target) {
    final c = current.split('.').map(int.parse).toList();
    final t = target.split('.').map(int.parse).toList();
    for (int i = 0; i < 3; i++) {
      if (c[i] < t[i]) return true;
      if (c[i] > t[i]) return false;
    }
    return false;
  }

  /// 다른 앱을 보다가 돌아올 때도 확인 (main()에서 한 번 호출)
  static void startWatching(GlobalKey<NavigatorState> navigatorKey) {
    WidgetsBinding.instance.addObserver(_ResumeWatcher(navigatorKey));
  }

  // ══════════ 점검 모드 ══════════

  static bool _maintenanceShowing = false;

  /// "점검 중" 창. 점검이 끝났다고 확인될 때까지 닫히지 않음.
  /// [restart] = 닫힌 뒤 스플래시부터 다시 (쓰던 화면의 실패한 요청을 새로 불러오려고)
  static Future<void> showMaintenance(BuildContext context, String? message, {bool restart = false}) async {
    if (_maintenanceShowing) return;
    _maintenanceShowing = true;
    String text = message ?? '더 좋은 서비스를 위해 점검 중이에요. 잠시 후 다시 접속해 주세요.';
    String? hint;
    bool checking = false;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (ctx, setState) => AlertDialog(
              backgroundColor: const Color(0xFF1C0E04),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.build_rounded, color: Color(0xFFF4A259), size: 22),
                  SizedBox(width: 8),
                  Text('점검 중이에요',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text,
                      style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14, height: 1.5)),
                  if (hint != null) ...[
                    const SizedBox(height: 10),
                    Text(hint!, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
                  ],
                ],
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: checking
                        ? null
                        : () async {
                            setState(() => checking = true);
                            bool stillOn = true;
                            try {
                              final res = await ApiClient.dio.get('/app/version');
                              stillOn = res.data['maintenance'] == true;
                              if (stillOn) {
                                text = (res.data['maintenanceMessage'] as String?) ?? text;
                                hint = '아직 점검 중이에요. 조금 뒤에 다시 눌러 주세요.';
                              }
                            } catch (_) {
                              hint = '서버에 연결할 수 없어요. 조금 뒤에 다시 눌러 주세요.';
                            }
                            if (!stillOn) {
                              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                              return;
                            }
                            if (ctx.mounted) setState(() => checking = false);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF4A259),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(checking ? '확인 중…' : '다시 확인',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      _maintenanceShowing = false;
    }
    if (restart && context.mounted) {
      try {
        GoRouter.of(context).go('/');
      } catch (_) {}
    }
  }

  // ══════════ 앱 안 공지 ══════════

  static const _noticeSeenKey = 'notice_seen_id';
  static Map<String, dynamic>? _notice;
  static bool _homeReady = false;
  static bool _noticeShowing = false;

  static void _rememberNotice(dynamic notice) {
    _notice = notice is Map ? Map<String, dynamic>.from(notice) : null;
  }

  /// MainScreen 이 열려 있는 동안 true → 앱으로 돌아올 때도 공지를 띄움
  static void setHomeReady(bool ready) => _homeReady = ready;

  /// 아직 이 기기에서 안 본 공지면 팝업 (공지 번호당 1번)
  static Future<void> showNoticeIfNew(BuildContext context) async {
    final notice = _notice;
    if (notice == null || _noticeShowing || _dialogShowing || _maintenanceShowing) return;
    final id = (notice['id'] as num?)?.toInt();
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getInt(_noticeSeenKey) == id) return;
    if (!context.mounted || _noticeShowing) return;
    _noticeShowing = true;
    await prefs.setInt(_noticeSeenKey, id);
    try {
      await showDialog<void>(
        context: context,
        useRootNavigator: true,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF1C0E04),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.campaign_rounded, color: Color(0xFFF4A259), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text((notice['title'] as String?) ?? '공지',
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Text((notice['message'] as String?) ?? '',
                style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14, height: 1.5)),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF4A259),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text('확인', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      );
    } finally {
      _noticeShowing = false;
    }
  }

  static Future<void> _showForceDialog(BuildContext context) async {
    if (_dialogShowing) return;
    _dialogShowing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false, // 뒤로가기로도 닫히지 않음
          child: AlertDialog(
            backgroundColor: const Color(0xFF1C0E04),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Text('🚀', style: TextStyle(fontSize: 22)),
                SizedBox(width: 8),
                Text('업데이트 알림',
                    style: TextStyle(
                        color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text(
              '더 나은 서비스를 위해\n업데이트가 필요해요.',
              style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 14, height: 1.5),
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final url = Uri.parse(
                      Theme.of(dialogContext).platform == TargetPlatform.iOS
                          ? appStoreUrl
                          : playStoreUrl,
                    );
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF7910),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text('업데이트 하러 가기',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      _dialogShowing = false;
    }
  }
}

class _ResumeWatcher with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> navigatorKey;
  _ResumeWatcher(this.navigatorKey);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // 너무 자주 묻지 않기 (스플래시 확인 직후·잠깐 알림창 내렸다 올린 경우 등)
    final last = AppUpdate._lastCheck;
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 30)) return;
    final context = navigatorKey.currentContext;
    if (context == null) return;
    _checkOnResume(context);
  }

  Future<void> _checkOnResume(BuildContext context) async {
    final ok = await AppUpdate.checkAndPrompt(context);
    final ctx = navigatorKey.currentContext;
    if (!ok || ctx == null || !AppUpdate._homeReady) return;
    await AppUpdate.showNoticeIfNew(ctx);
  }
}
