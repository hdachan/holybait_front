import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../main/provider/main_provider.dart';
import '../../../data/repositories/routine_repository.dart';
import '../../../data/models/workout_history_model.dart';
import 'workout_history_detail_screen.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key, this.isTab = false});

  /// 하단 탭 '기록'으로 쓰는 중 (탭 번호 [tabIndex])
  final bool isTab;
  static const tabIndex = 2;

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  final _repository = RoutineRepository();
  List<WorkoutHistoryModel> _exercises = [];
  WorkoutSummaryModel? _summary;
  bool _isLoading = true;

  MainProvider? _main;
  bool _wasShown = false;

  @override
  void initState() {
    super.initState();
    if (widget.isTab) {
      // 탭은 앱 시작 때 같이 만들어지므로, 처음 보일 때와 다시 들어올 때마다 불러옴
      _main = context.read<MainProvider>()..addListener(_onTabChanged);
      _onTabChanged();
    } else {
      _load();
    }
  }

  void _onTabChanged() {
    final shown = _main!.currentIndex == WorkoutHistoryScreen.tabIndex;
    if (shown && !_wasShown) _load();
    _wasShown = shown;
  }

  @override
  void dispose() {
    _main?.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _repository.getWorkoutSummary(),
        _repository.getExerciseHistory(),
      ]);
      _summary = results[0] as WorkoutSummaryModel;
      _exercises = results[1] as List<WorkoutHistoryModel>;
    } catch (_) {
      _exercises = [];
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F1FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('운동 기록',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.black)),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16, 8, 16, 8 + MediaQuery.of(context).viewPadding.bottom), // 하단 내비게이션 바만큼 띄움
          children: [
            // 통계 카드
            if (_summary != null) _SummaryCard(summary: _summary!),
            const SizedBox(height: 12),

            // 운동 종목 목록
            if (_exercises.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Column(
                    children: [
                      Icon(Icons.history,
                          size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('운동 기록이 없습니다.',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('운동을 기록하면 여기에 표시돼요.',
                          style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else
              ..._exercises
                  .map((e) => _ExerciseCard(item: e))
                  .toList(),
          ],
        ),
      ),
    );
  }
}

// ── 통계 카드 ──
class _SummaryCard extends StatelessWidget {
  final WorkoutSummaryModel summary;
  const _SummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            label: '이번 주 운동',
            value: '${summary.thisWeekCount}회',
            icon: '💪',
          ),
          _Divider(),
          _StatItem(
            label: '연속 운동',
            value: '${summary.streakDays}일'
                '${summary.streakDays >= 3 ? ' 🔥' : ''}',
            icon: '📅',
          ),
          _Divider(),
          _StatItem(
            label: '총 종목',
            value: '${summary.totalExercises}개',
            icon: '🏋️',
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final String icon;
  const _StatItem(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(icon, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 6),
        Text(value,
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label,
            style:
            const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 48,
      color: Colors.grey.withOpacity(0.2),
    );
  }
}

// ── 운동 종목 카드 ──
class _ExerciseCard extends StatelessWidget {
  final WorkoutHistoryModel item;
  const _ExerciseCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.withOpacity(0.15)),
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.fitness_center_rounded,
              size: 22, color: Colors.blue),
        ),
        title: Text(item.exerciseName,
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 15)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Text(item.target,
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade500)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${item.totalSessions}회',
                    style: const TextStyle(
                        fontSize: 11, color: Colors.grey)),
              ),
            ],
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Icon(Icons.chevron_right,
                color: Colors.grey, size: 20),
            Text(item.lastLoggedDate,
                style: const TextStyle(
                    fontSize: 11, color: Colors.grey)),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WorkoutHistoryDetailScreen(
              exerciseId: item.exerciseId,
              exerciseName: item.exerciseName,
            ),
          ),
        ),
      ),
    );
  }
}
