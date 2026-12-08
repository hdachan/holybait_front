import 'package:flutter/material.dart';
import '../../core/widgets/n2.dart';

/// 하단 탭 'AI' (2026-12-07 사용자 요청: 자리만 만들고 내용은 비워 둠. 사용자가 직접 채울 예정)
/// 예전 이 자리의 '기록' 탭(WorkoutHistoryScreen)은 홈 🔥 → 운동 결과 화면으로 대신함
class AiScreen extends StatelessWidget {
  const AiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(color: N2.bg, child: SizedBox.expand());
  }
}
