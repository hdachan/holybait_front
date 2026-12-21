import 'package:flutter/material.dart';
import '../../../data/datasources/planet_remote_ds.dart';
import '../../../data/models/planet_model.dart';

class PlanetProvider extends ChangeNotifier {
  final _remote = PlanetRemoteDataSource();

  List<PlanetModel> planets = [];
  bool isLoading = false;
  String? error;

  // 로그아웃 시 이전 계정 정보 비우기
  void reset() {
    planets = [];
    isLoading = false;
    error = null;
    notifyListeners();
  }

  // silent = 이미 보이는 목록은 그대로 두고 새 값으로만 바꿈 (배틀을 마치고 돌아왔을 때)
  Future<void> loadPlanets({bool silent = false}) async {
    isLoading = !silent || planets.isEmpty;
    error = null;
    notifyListeners();
    try {
      planets = await _remote.getPlanets();
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}