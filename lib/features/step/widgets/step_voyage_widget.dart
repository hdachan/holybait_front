import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../auth/provider/auth_provider.dart';
import '../step_provider.dart';

// ── 걸음 수 카드 (오늘 걸음 | 총 걸음) ──
// 예전 바다·배 그림(assets/images/home/step_bg.jpg, boat_character.png)은 화면에서만 뺌. 파일은 남아 있음
// 밝은 배경용 색 (2026-12-01 홈 흰 배경): 진한 갈색 글자, 크림색 카드
const _ink = Color(0xFF3B2414);
const _cream = Color(0xFFFFF3DF);

class StepVoyageWidget extends StatelessWidget {
  const StepVoyageWidget({super.key});

  String _formatSteps(int steps) {
    if (steps >= 10000) return '${(steps / 10000).toStringAsFixed(1)}만';
    return steps.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final step = context.watch<StepProvider>();
    final totalSteps = auth.user?.totalSteps ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ink.withOpacity(0.12), width: 1.75),
      ),
      child: Row(
        children: [
          Expanded(child: _stat('오늘 걸은 걸음 수', '${_formatSteps(step.todaySteps)}보')),
          Container(width: 1, height: 36, color: _ink.withOpacity(0.15)),
          Expanded(child: _stat('총 걸음 수', '${_formatSteps(totalSteps)}보')),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: _ink.withOpacity(0.6))),
        const SizedBox(height: 6),
        Text(value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _ink)),
      ],
    );
  }
}
