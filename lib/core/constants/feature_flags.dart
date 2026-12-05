/// 기능 켜고 끄기 (앱 안에 고정 → 바꾸면 새 APK 필요)
class FeatureFlags {
  /// 걸음 수 기능 (사용자 결정 2026-12-06: 화면에서는 빼 두고 로직 파일은 남김, 나중에 다시 켬)
  /// - false: 홈 걸음 탭 없음, 걸음 센서·서버 전송 안 함, 구역의 '누적 N보' 잠금·표시 안 함
  /// - 다시 켜려면 true + 홈 화면에 걸음 탭·StepProvider.init 다시 연결 (home_screen.dart 머리 주석 참고)
  static const bool steps = false;
}
