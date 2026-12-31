import 'core/view_mode/view_mode_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'features/adventure/provider/adventure_provider.dart';
import 'features/auth/provider/auth_provider.dart';
import 'features/main/provider/main_provider.dart';
import 'features/routine/provider/routine_provider.dart';
import 'features/currency/provider/currency_provider.dart';
import 'features/step/step_provider.dart';
import 'features/planet/provider/planet_provider.dart';
import 'features/quest/provider/quest_provider.dart';
import 'features/workout_result/streak_provider.dart';
import 'features/holly/provider/holly_provider.dart';
import 'router.dart';
import 'core/push/push_service.dart';
import 'core/analytics/analytics.dart';
import 'core/update/app_update.dart';
import 'features/tutorial/routine_tutorial.dart';
import 'core/screen/screen_guard.dart';

// 전역 navigatorKey (auth_interceptor에서 팝업 띄울 때 사용)
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// 전역 안내(스낵바)용 — 인터넷 연결 안내 등 화면과 관계없이 띄울 때
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScreenGuard.lockPhonePortrait(); // 폰은 세로 고정 (폴드 폄·태블릿은 그대로)
  await PushService.init();
  await Analytics.init(); // 앱 사용 통계 (Firebase 초기화 다음)
  // 이 앱 버전 읽기 (서버 요청 헤더·업데이트 확인용) + 앱으로 돌아올 때 업데이트 확인
  await AppUpdate.init();
  AppUpdate.startWatching(navigatorKey);
  runApp(const HolyHabitApp());
}

class HolyHabitApp extends StatelessWidget {
  const HolyHabitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => MainProvider()),
        ChangeNotifierProvider(create: (_) => RoutineProvider()),
        ChangeNotifierProvider(create: (_) => CurrencyProvider()),
        ChangeNotifierProvider(create: (_) => AdventureProvider()),
        ChangeNotifierProvider(create: (_) => StepProvider()),
        ChangeNotifierProvider(create: (_) => PlanetProvider()),
        ChangeNotifierProvider(create: (_) => QuestProvider()),
        ChangeNotifierProvider(create: (_) => StreakProvider()),
        ChangeNotifierProvider(create: (_) => HollyProvider()),
        // 화면 모드(기본/집중모드). 폰에 저장된 값을 앱 시작 때 읽음
        ChangeNotifierProvider(create: (_) => ViewModeProvider()..load()),
      ],
      child: MaterialApp.router(
        title: 'HolyHabit',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: scaffoldMessengerKey,
        theme: ThemeData(
          fontFamily: 'Paperlogy',
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF1E3A5F),
          ),
          useMaterial3: true,
        ),
        routerConfig: router,
        // 따라하기 튜토리얼 층 (모든 화면 위) + 키가 아주 낮으면 안내
        builder: (context, child) => SmallScreenGuard(
            child: TutorialLayer(child: child ?? const SizedBox())),
      ),
    );
  }
}