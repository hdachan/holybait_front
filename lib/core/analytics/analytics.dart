import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 앱 사용 통계 (Firebase Analytics, 2026-12-22)
// - 화면 이동(screen_view)과 중요한 행동 몇 개만 보냄. 유저 번호·이메일은 안 보냄
// - 광고 ID는 안 씀 (AndroidManifest 의 google_analytics_adid_collection_enabled=false)
// - 설정 '앱 사용 통계 보내기'를 끄면 보내지 않음 (기기에 저장, 기본 켜짐)
// - 웹이나 Firebase 초기화 실패 시 아무것도 안 함
// - **출시 빌드에서만 켜짐**: --dart-define=ANALYTICS=true 로 빌드해야 보냄 (테스트 APK는 안 보냄)
//   매니페스트 firebase_analytics_collection_enabled=false 라 앱이 켜지기 전 자동 기록(첫 실행 등)도 안 감
class Analytics {
  static const _enabledKey = 'analytics_enabled';

  static const bool _build = bool.fromEnvironment('ANALYTICS');
  static bool get _ready => _build && !kIsWeb && Firebase.apps.isNotEmpty;
  static FirebaseAnalytics get _fa => FirebaseAnalytics.instance;

  // main()에서 Firebase 초기화 다음에 호출
  static Future<void> init() async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    if (!_build) {
      // 테스트 빌드: 예전에 출시 빌드를 깔았던 폰이라도 확실히 끔
      try {
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
      } catch (_) {}
      return;
    }
    try {
      await _fa.setAnalyticsCollectionEnabled(await isEnabled());
    } catch (e) {
      debugPrint('Analytics 초기화 실패: $e');
    }
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  static Future<void> setEnabled(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, on);
    if (!_ready) return;
    try {
      await _fa.setAnalyticsCollectionEnabled(on);
    } catch (_) {}
  }

  static String? _lastScreen;

  static void screen(String name) {
    if (!_ready || name == _lastScreen) return;
    _lastScreen = name;
    _fa.logScreenView(screenName: name, screenClass: name).catchError((_) {});
  }

  // 이름은 영어 소문자_밑줄 (GA 규칙), 값은 숫자·짧은 글자만
  static void event(String name, [Map<String, Object>? params]) {
    if (!_ready) return;
    _fa.logEvent(name: name, parameters: params).catchError((_) {});
  }

  // 행동 이름 모음 (GA 화면에서 이 이름으로 보임)
  static void signUp() => event('sign_up', {'method': 'google'});
  static void workoutSaved(int exercises, int coins) =>
      event('workout_save', {'exercises': exercises, 'coins': coins});
  static void battleStart(int stageId) => event('battle_start', {'stage_id': stageId});
  static void battleEnd(bool win, int stageId) =>
      event(win ? 'battle_win' : 'battle_lose', {'stage_id': stageId});
  static void gacha() => event('gacha');
  static void evolve() => event('evolve');
}

// 화면 이름을 자동으로 보냄: 새 화면이 열리거나 닫혀서 앞 화면으로 돌아올 때
// 화면 이름 = 그 화면 위젯 이름 (예: RoutineDetailScreen). 팝업·아래 창은 안 셈
// 하단 탭(홈·모험·캐릭터·설정)은 MainScreen 이 따로 보냄
class AnalyticsObserver extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) => _track(route);

  @override
  void didPop(Route route, Route? previousRoute) {
    if (previousRoute != null) _track(previousRoute);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (newRoute != null) _track(newRoute);
  }

  void _track(Route route) {
    if (route is! PageRoute) return;
    // 화면이 그려진 다음에 이름을 찾음
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final name = _screenName(route);
      if (name == null) return;
      if (name == 'MainScreen') {
        Analytics.screen(mainTabName ?? 'MainScreen');
      } else {
        Analytics.screen(name);
      }
    });
  }

  // MainScreen 이 지금 보이는 탭 이름을 적어 둠 (예: tab_home)
  static String? mainTabName;

  static String? _screenName(PageRoute route) {
    final ctx = route.subtreeContext;
    if (ctx == null) return route.settings.name;
    String? found;
    int depth = 0;
    void visit(Element e) {
      if (found != null || depth > 60) return;
      final t = e.widget.runtimeType.toString();
      if (t.endsWith('Screen') || t == 'FocusHome') {
        found = t;
        return;
      }
      depth++;
      e.visitChildElements(visit);
      depth--;
    }
    (ctx as Element).visitChildElements(visit);
    return found ?? route.settings.name;
  }
}
