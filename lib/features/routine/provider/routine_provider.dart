import 'package:flutter/material.dart';

import '../../../data/models/exercise_model.dart';
import '../../../data/models/routine_model.dart';
import '../../../data/repositories/routine_repository.dart';


class RoutineProvider extends ChangeNotifier {
  final _repository = RoutineRepository();

  List<RoutineModel> _routines = [];
  List<ExerciseModel> _exercises = [];
  List<ExerciseModel> _selectedExercises = [];
  bool _isLoading = false;
  String? _error;

  List<RoutineModel> get routines => _routines;
  List<ExerciseModel> get exercises => _exercises;
  List<ExerciseModel> get selectedExercises => _selectedExercises;
  bool get isLoading => _isLoading;

  // 로그아웃 시 이전 계정 정보 비우기
  void reset() {
    _routines = [];
    _exercises = [];
    _selectedExercises = [];
    _isLoading = false;
    _error = null;
    notifyListeners();
  }
  String? get error => _error;

  // 루틴 목록 조회
  Future<void> loadRoutines() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _routines = await _repository.getRoutines();
    } catch (e) {
      _error = '루틴을 불러오지 못했습니다.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // 운동 목록 조회
  Future<void> loadExercises({String? target, String? keyword}) async {
    try {
      _exercises = await _repository.getExercises(target: target, keyword: keyword);
      notifyListeners();
    } catch (e) {
      _error = '운동 목록을 불러오지 못했습니다.';
      notifyListeners();
    }
  }

  // 운동 선택/해제
  void toggleExercise(ExerciseModel exercise) {
    if (_selectedExercises.any((e) => e.id == exercise.id)) {
      _selectedExercises.removeWhere((e) => e.id == exercise.id);
    } else {
      _selectedExercises.add(exercise);
    }
    notifyListeners();
  }

  // 선택한 운동 순서 바꾸기 (ReorderableListView의 onReorder 값 그대로)
  void reorderSelected(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final item = _selectedExercises.removeAt(oldIndex);
    _selectedExercises.insert(newIndex, item);
    notifyListeners();
  }

  // 선택 초기화
  void clearSelected() {
    _selectedExercises = [];
    notifyListeners();
  }

  /// '다른 루틴에서 불러오기': 그 루틴의 운동을 순서대로 뒤에 붙임 (이미 고른 운동은 건너뜀). 붙인 개수 반환
  // only: 넣을 운동 번호 (null = 전부)
  int addFromRoutine(RoutineModel routine, {Set<int>? only}) {
    final ex = [...routine.exercises]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    var added = 0;
    for (final re in ex) {
      if (only != null && !only.contains(re.exerciseId)) continue;
      if (_selectedExercises.any((e) => e.id == re.exerciseId)) continue;
      _selectedExercises.add(ExerciseModel(
        id: re.exerciseId,
        name: re.exerciseName,
        target: re.target,
        isCustom: false,
      ));
      added++;
    }
    notifyListeners();
    return added;
  }

  // 기존 루틴 운동으로 선택 세팅 (수정 모드)
  void setSelectedFromRoutine(RoutineModel routine) {
    _selectedExercises = routine.exercises
        .map((re) => ExerciseModel(
              id: re.exerciseId,
              name: re.exerciseName,
              target: re.target,
              isCustom: false,
            ))
        .toList();
    notifyListeners();
  }

  // 루틴 추가
  Future<bool> createRoutine(String name) async {
    try {
      final ids = _selectedExercises.map((e) => e.id).toList();
      final routine = await _repository.createRoutine(name, ids);
      _routines.insert(0, routine);
      clearSelected();
      notifyListeners();
      return true;
    } catch (e) {
      _error = '루틴 저장에 실패했습니다.';
      notifyListeners();
      return false;
    }
  }

  // 루틴 수정
  Future<bool> updateRoutine(int routineId, String name) async {
    try {
      final ids = _selectedExercises.map((e) => e.id).toList();
      final updated = await _repository.updateRoutine(routineId, name, ids);
      final idx = _routines.indexWhere((r) => r.id == routineId);
      if (idx != -1) _routines[idx] = updated;
      clearSelected();
      notifyListeners();
      return true;
    } catch (e) {
      _error = '루틴 수정에 실패했습니다.';
      notifyListeners();
      return false;
    }
  }

  // 루틴 삭제
  Future<void> deleteRoutine(int routineId) async {
    try {
      await _repository.deleteRoutine(routineId);
      _routines.removeWhere((r) => r.id == routineId);
      notifyListeners();
    } catch (e) {
      _error = '루틴 삭제에 실패했습니다.';
      notifyListeners();
    }
  }

  // 커스텀 운동 추가
  Future<void> addCustomExercise(String name, String target) async {
    try {
      final exercise = await _repository.createCustomExercise(name, target);
      _exercises.insert(0, exercise);
      notifyListeners();
    } catch (e) {
      _error = '운동 추가에 실패했습니다.';
      notifyListeners();
    }
  }

  // 내가 추가한 운동 수정 → 목록·선택한 운동에도 바로 반영. 성공하면 수정된 운동
  Future<ExerciseModel?> updateCustomExercise(
      int exerciseId, String name, String target) async {
    try {
      final updated =
          await _repository.updateCustomExercise(exerciseId, name, target);
      _exercises = [
        for (final e in _exercises) e.id == exerciseId ? updated : e
      ];
      _selectedExercises = [
        for (final e in _selectedExercises) e.id == exerciseId ? updated : e
      ];
      notifyListeners();
      return updated;
    } catch (e) {
      return null;
    }
  }

  // 내가 추가한 운동 삭제(숨기기) → 운동 목록에서 빠짐. 성공하면 true
  Future<bool> deleteCustomExercise(int exerciseId) async {
    try {
      await _repository.deleteCustomExercise(exerciseId);
      _exercises = _exercises.where((e) => e.id != exerciseId).toList();
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }
}
