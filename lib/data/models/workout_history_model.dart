// 운동 기록 화면(workout_history_screen, workout_history_detail_screen)에서 쓰는 모델

class WorkoutSummaryModel {
  final int thisWeekCount;

  /// 지금 연속 운동 (운동한 날만 셈, 이틀 연속 쉬면 끊김. 2026-12-07 서버 규칙)
  final int streakDays;
  final int totalExercises;
  final int bestStreakDays;

  /// 마지막 운동 날짜 "yyyy-MM-dd" (없으면 null)
  final String? lastWorkoutDate;

  WorkoutSummaryModel({
    required this.thisWeekCount,
    required this.streakDays,
    required this.totalExercises,
    this.bestStreakDays = 0,
    this.lastWorkoutDate,
  });

  factory WorkoutSummaryModel.fromJson(Map<String, dynamic> json) =>
      WorkoutSummaryModel(
        thisWeekCount: json['thisWeekCount'] ?? 0,
        streakDays: json['streakDays'] ?? 0,
        totalExercises: json['totalExercises'] ?? 0,
        bestStreakDays: json['bestStreakDays'] ?? 0,
        lastWorkoutDate: json['lastWorkoutDate']?.toString(),
      );
}

/// 운동 결과(통계·리포트) 화면용: 운동 기록 1개 (GET /workouts/days)
class WorkoutDayEntry {
  final DateTime date; // 날짜만 (자정 기준)
  final int hour; // 처음 저장한 시각의 '시' (시간대 통계용)
  final int exerciseId;
  final String exerciseName;
  final String target;

  /// 저장할 때 쓴 루틴. 루틴을 고치거나 지워서 연결이 끊겼으면 null
  final String? routineName;

  WorkoutDayEntry({
    required this.date,
    required this.hour,
    required this.exerciseId,
    required this.exerciseName,
    required this.target,
    this.routineName,
  });

  factory WorkoutDayEntry.fromJson(Map<String, dynamic> json) {
    final time = (json['time'] ?? '00:00').toString();
    return WorkoutDayEntry(
      date: DateTime.parse(json['date'].toString()),
      hour: int.tryParse(time.split(':').first) ?? 0,
      exerciseId: json['exerciseId'],
      exerciseName: json['exerciseName'] ?? '',
      target: json['target'] ?? '',
      routineName: json['routineName']?.toString(),
    );
  }
}

class WorkoutHistoryModel {
  final int exerciseId;
  final String exerciseName;
  final String target;
  final String lastLoggedDate;
  final int totalSessions;

  WorkoutHistoryModel({
    required this.exerciseId,
    required this.exerciseName,
    required this.target,
    required this.lastLoggedDate,
    required this.totalSessions,
  });

  factory WorkoutHistoryModel.fromJson(Map<String, dynamic> json) =>
      WorkoutHistoryModel(
        exerciseId: json['exerciseId'],
        exerciseName: json['exerciseName'],
        target: json['target'] ?? '',
        lastLoggedDate: json['lastLoggedDate'] ?? '',
        totalSessions: json['totalSessions'] ?? 0,
      );
}
class WorkoutHistoryDetailModel {
  final String loggedDate;
  final int totalSets;
  final List<SetDetailModel> sets;

  WorkoutHistoryDetailModel({
    required this.loggedDate,
    required this.totalSets,
    required this.sets,
  });

  factory WorkoutHistoryDetailModel.fromJson(Map<String, dynamic> json) =>
      WorkoutHistoryDetailModel(
        loggedDate: json['loggedDate'] ?? '',
        totalSets: json['totalSets'] ?? 0,
        sets: (json['sets'] as List? ?? [])
            .map((s) => SetDetailModel.fromJson(s))
            .toList(),
      );
}

class SetDetailModel {
  final int setNumber;
  final double? weightKg;
  final int? reps;
  final bool isDropset;

  SetDetailModel({
    required this.setNumber,
    this.weightKg,
    this.reps,
    required this.isDropset,
  });

  factory SetDetailModel.fromJson(Map<String, dynamic> json) =>
      SetDetailModel(
        setNumber: json['setNumber'] ?? 0,
        weightKg: json['weightKg'] != null
            ? double.tryParse(json['weightKg'].toString())
            : null,
        reps: json['reps'],
        isDropset: json['isDropset'] ?? false,
      );
}