import 'package:flutter/foundation.dart';
import '../../data/models/workout_history_model.dart';
import '../../data/repositories/routine_repository.dart';

/// 연속 운동 🔥 (홈 왼쪽 위 칩 + 운동 결과 화면)
/// 규칙은 서버가 계산: 운동한 날만 셈, 하루 쉼은 괜찮고 이틀 연속 쉬면 끊김 (2026-12-07 사용자 결정)
/// 다시 불러오는 때: 홈 처음, 운동 저장 성공, 운동 결과 화면 열 때
class StreakProvider extends ChangeNotifier {
  final _repository = RoutineRepository();

  WorkoutSummaryModel? _summary;
  WorkoutSummaryModel? get summary => _summary;
  int get streakDays => _summary?.streakDays ?? 0;

  Future<void> load() async {
    try {
      _summary = await _repository.getWorkoutSummary();
      notifyListeners();
    } catch (_) {
      // 실패하면 이전 값 유지 (처음이면 0)
    }
  }

  void reset() {
    _summary = null;
    notifyListeners();
  }
}
