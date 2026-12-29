class AuthResponse {
  final String accessToken;
  final String refreshToken;
  final bool needsConsent; // true면 동의 화면 표시
  // 게스트 → 구글 연결 때만: true = 이미 가입한 구글 계정으로 들어감, false = 게스트 계정에 구글을 붙임
  final bool? switchedAccount;
  // 게스트 연결에서 그 구글이 이미 가입돼 있을 때만: 두 계정 숫자 (토큰은 비어 있음)
  final LinkConflict? conflict;

  AuthResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.needsConsent,
    this.switchedAccount,
    this.conflict,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
    accessToken:  json['accessToken'] ?? '',
    refreshToken: json['refreshToken'] ?? '',
    needsConsent: json['needsConsent'] ?? false,
    switchedAccount: json['switchedAccount'] as bool?,
    conflict: json['conflict'] is Map
        ? LinkConflict.fromJson(Map<String, dynamic>.from(json['conflict']))
        : null,
  );
}

class AccountSummary {
  final int workoutDays, shoeCoin, gold, characterCount, topLevel;
  const AccountSummary(this.workoutDays, this.shoeCoin, this.gold, this.characterCount, this.topLevel);

  factory AccountSummary.fromJson(Map<String, dynamic>? j) => AccountSummary(
        (j?['workoutDays'] ?? 0) as int,
        (j?['shoeCoin'] ?? 0) as int,
        (j?['gold'] ?? 0) as int,
        (j?['characterCount'] ?? 0) as int,
        (j?['topLevel'] ?? 0) as int,
      );
}

class LinkConflict {
  final AccountSummary guest, existing;
  const LinkConflict(this.guest, this.existing);

  factory LinkConflict.fromJson(Map<String, dynamic> j) => LinkConflict(
        AccountSummary.fromJson(j['guest'] is Map ? Map<String, dynamic>.from(j['guest']) : null),
        AccountSummary.fromJson(j['existing'] is Map ? Map<String, dynamic>.from(j['existing']) : null),
      );
}