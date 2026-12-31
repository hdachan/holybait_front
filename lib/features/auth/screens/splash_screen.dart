import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../provider/auth_provider.dart';
import 'onboarding_screen.dart' show kOnboardingDoneKey;
import '../../../core/update/app_update.dart';
import '../../../core/widgets/shard_loader.dart';
import '../../../router.dart' show kFromSplash;

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  // 스플래시 = 조각 모으기 로더 (앱을 켤 때마다, 사용자 결정 2026-12-31)
  // 로더가 다 붙고 빛난 뒤 다음 화면으로 감 (다음 화면이 0.9초 페이드로 로더 위에 드러남)
  late final Future<void> _ready;
  String? _route;

  @override
  void initState() {
    super.initState();
    _ready = _prepare();
  }

  Future<void> _prepare() async {
    // 1. 버전 체크 (강제 업데이트·점검이면 여기서 멈춤 → 로더는 조각 2개가 둥실 떠서 기다림)
    final shouldContinue = await _checkVersion();
    if (!shouldContinue || !mounted) return Completer<void>().future;

    // 2. JWT 체크
    await context.read<AuthProvider>().checkAuth();
    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    if (auth.status == AuthStatus.authenticated) {
      // 동의를 마치지 않은 유저는 동의 화면으로
      _route = auth.needsConsent ? '/consent' : '/home';
    } else {
      // 온보딩을 한 번이라도 끝냈으면 바로 로그인, 아니면 온보딩
      final prefs = await SharedPreferences.getInstance();
      final onboardingDone = prefs.getBool(kOnboardingDoneKey) ?? false;
      _route = onboardingDone ? '/login' : '/onboarding';
    }
  }

  // 업데이트 확인: 규칙·팝업은 core/update/app_update.dart (앱으로 돌아올 때도 같은 확인)
  Future<bool> _checkVersion() => AppUpdate.checkAndPrompt(context);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ShardLoader(
        ready: _ready,
        onFinish: () {
          if (mounted && _route != null) context.go(_route!, extra: kFromSplash);
        },
      ),
    );
  }
}
