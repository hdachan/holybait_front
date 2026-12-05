import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../provider/auth_provider.dart';
import 'onboarding_screen.dart' show kOnboardingDoneKey;
import '../../../core/update/app_update.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    // 1. 버전 체크
    final shouldContinue = await _checkVersion();
    if (!shouldContinue || !mounted) return;

    // 2. JWT 체크
    await context.read<AuthProvider>().checkAuth();
    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    if (auth.status == AuthStatus.authenticated) {
      // 동의를 마치지 않은 유저는 동의 화면으로
      context.go(auth.needsConsent ? '/consent' : '/home');
    } else {
      // 온보딩을 한 번이라도 끝냈으면 바로 로그인, 아니면 온보딩
      final prefs = await SharedPreferences.getInstance();
      final onboardingDone = prefs.getBool(kOnboardingDoneKey) ?? false;
      if (!mounted) return;
      context.go(onboardingDone ? '/login' : '/onboarding');
    }
  }

  // 업데이트 확인: 규칙·팝업은 core/update/app_update.dart (앱으로 돌아올 때도 같은 확인)
  Future<bool> _checkVersion() => AppUpdate.checkAndPrompt(context);

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
          child: CircularProgressIndicator(color: Color(0xFFEF7910))),
    );
  }
}