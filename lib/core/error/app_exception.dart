enum AuthErrorCode {
  accessTokenExpired('401_001'),
  accessTokenInvalid('401_002'),
  refreshTokenExpired('401_003'),
  refreshTokenReused('401_004'),
  otherDeviceLogin('401_005'), // 같은 계정으로 다른 기기에서 로그인함 (한 계정 한 기기, 2026-12-30)
  userBanned('403_001'),
  userDeleted('403_002'),
  withdrawPending('403_003'), // 탈퇴 신청 30일 안 → 복구할지 물어봄
  unknown('UNKNOWN');

  final String code;
  const AuthErrorCode(this.code);

  static AuthErrorCode fromCode(String? code) {
    return AuthErrorCode.values.firstWhere(
          (e) => e.code == code,
      orElse: () => AuthErrorCode.unknown,
    );
  }
}

class AppException implements Exception {
  final String message;
  final AuthErrorCode? errorCode;

  AppException(this.message, {this.errorCode});

  @override
  String toString() => 'AppException: $message (${errorCode?.code})';
}