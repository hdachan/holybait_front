import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/n2.dart';

/// 화면 크기 관련 (2026-12-31, 사용자 결정)
/// - 폰은 세로로 고정. 폴드를 편 화면·태블릿(짧은 쪽 600 이상)은 고정하지 않음
/// - 키가 아주 낮으면(화면 나누기 등) 안내를 덮어 씌움
class ScreenGuard {
  ScreenGuard._();

  /// 폰이면 세로 고정. main() 에서 runApp 전에 부름 (웹은 안 함)
  static Future<void> lockPhonePortrait() async {
    if (kIsWeb) return;
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return;
    final v = views.first;
    final size = v.physicalSize / v.devicePixelRatio;
    final shortest = math.min(size.width, size.height);
    if (shortest > 0 && shortest < 600) {
      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
    }
  }
}

/// 화면 키가 이보다 낮으면 안내를 보여 줌 (배틀 화면이 안 들어가는 높이)
const double kMinScreenHeight = 480;

/// 키가 아주 낮을 때 화면 위에 안내를 덮음. 밑의 화면은 그대로 살아 있어서
/// 창을 다시 키우면 하던 화면이 그대로 나옴
class SmallScreenGuard extends StatelessWidget {
  final Widget child;
  const SmallScreenGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final tooSmall = h > 0 && h < kMinScreenHeight;
    return Stack(
      children: [
        child,
        if (tooSmall)
          Positioned.fill(
            child: Material(
              color: N2.cream,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.open_in_full_rounded,
                            size: 40, color: N2.orange),
                        SizedBox(height: 12),
                        Text('화면이 너무 작아요',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: N2.ink)),
                        SizedBox(height: 6),
                        Text('앱 창을 더 크게 하거나\n화면 나누기를 끝내 주세요',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                                color: N2.inkSub)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
