import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 화면 모드: 기본 / 집중모드 (2026-12-08 사용자 결정)
/// - 집중모드 = 운동만 하는 모드. 홀리·하단 바·모험·캐릭터가 숨고, 운동 화면은 흰 바탕·파란색(토스형)
/// - 이 폰에만 저장 (SharedPreferences `view_mode`). 계정과 상관없음
class ViewModeProvider extends ChangeNotifier {
  static const _key = 'view_mode';

  bool _focus = false;
  bool get isFocus => _focus;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _focus = prefs.getString(_key) == 'focus';
    notifyListeners();
  }

  Future<void> setFocus(bool value) async {
    if (_focus == value) return;
    _focus = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value ? 'focus' : 'basic');
  }
}
