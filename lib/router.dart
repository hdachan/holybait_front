import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'features/auth/provider/auth_provider.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/consent_screen.dart';
import 'features/auth/screens/onboarding_screen.dart';
import 'features/main/main_screen.dart';
import 'features/routine/screens/routine_detail_screen.dart';
import 'data/models/routine_model.dart';
import 'main.dart' show navigatorKey;
import 'core/analytics/analytics.dart';
import 'core/widgets/shard_loader.dart' show fadeFromSplash;

/// 스플래시에서 넘어갈 때 go(..., extra: kFromSplash) → 다음 화면이 0.9초 페이드로 드러남 (조각 로더 시안, 2026-12-31)
const kFromSplash = 'fromSplash';

Page<void> _page(GoRouterState state, Widget child) => state.extra == kFromSplash
    ? CustomTransitionPage<void>(
        key: state.pageKey,
        child: child,
        transitionDuration: fadeFromSplash,
        transitionsBuilder: (_, a, __, c) =>
            FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeInOut), child: c),
      )
    : MaterialPage<void>(key: state.pageKey, child: child);

final GoRouter router = GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: '/',
  observers: [AnalyticsObserver()], // 화면 이동 통계
  routes: [
    GoRoute(path: '/',            builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/onboarding',  pageBuilder: (_, s) => _page(s, const OnboardingScreen())),
    GoRoute(path: '/login',       pageBuilder: (_, s) => _page(s, const LoginScreen())),
    GoRoute(path: '/consent',     pageBuilder: (_, s) => _page(s, const ConsentScreen())),
    GoRoute(path: '/home',        pageBuilder: (_, s) => _page(s, const MainScreen())),
    GoRoute(
      path: '/routine/:id',
      builder: (context, state) {
        final routine = state.extra as RoutineModel;
        return RoutineDetailScreen(routine: routine);
      },
    ),
  ],
  redirect: (context, state) {
    if (state.matchedLocation == '/home') {
      final auth = context.read<AuthProvider>();
      if (auth.user == null) return '/';
      // 동의 전에는 홈 진입 불가 (웹 새로고침·직접 이동 포함)
      if (auth.needsConsent) return '/consent';
    }
    return null;
  },
);