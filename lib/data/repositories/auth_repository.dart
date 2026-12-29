import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../datasources/auth_remote_ds.dart';
import '../datasources/auth_local_ds.dart';
import '../models/user_model.dart';
import '../models/auth_response.dart';

class AuthRepository {
  final _remote = AuthRemoteDataSource();
  final _local  = AuthLocalDataSource();
  static const _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  final _googleSignIn = GoogleSignIn(
    clientId: _googleClientId,
    // Android: 서버(웹 클라이언트 ID)용 idToken 을 받아 서버의 idToken 검증 경로로 로그인
    // (웹은 serverClientId 를 지원하지 않음)
    serverClientId: kIsWeb || _googleClientId.isEmpty ? null : _googleClientId,
    scopes: ['email', 'profile'],
  );

  Future<bool> hasToken() async {
    final token = await _local.getAccessToken();
    return token != null;
  }

  // 로그인 → needsConsent 반환
  Future<bool> loginWithGoogle() async {
    final token = await _googleToken();
    _lastToken = token;
    final authResponse = await _remote.loginWithGoogle(token);

    await _local.saveTokens(
      accessToken:  authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );

    return authResponse.needsConsent;
  }

  // 로그인 없이 둘러보기 → needsConsent 반환 (2026-12-28)
  Future<bool> loginAsGuest() async {
    final authResponse = await _remote.loginAsGuest();
    await _local.saveTokens(
      accessToken:  authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );
    return authResponse.needsConsent;
  }

  // 게스트 → 구글 연결
  // - 처음엔 choice 없이 보냄 → 그 구글이 이미 가입돼 있으면 conflict(두 계정 숫자)만 오고 토큰은 없음
  // - 사용자가 고르면 choice(EXISTING/GUEST)로 방금 고른 구글 토큰 그대로 다시 보냄
  String? _linkToken;
  Future<AuthResponse> linkGoogle({String? choice}) async {
    final token = choice != null && _linkToken != null ? _linkToken! : await _googleToken();
    _linkToken = token;
    final authResponse = await _remote.linkGoogle(token, choice: choice);
    if (authResponse.conflict != null) return authResponse; // 고를 때까지 토큰 그대로
    _linkToken = null;
    await _local.saveTokens(
      accessToken:  authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );
    return authResponse;
  }

  // 구글 계정을 골라 서버에 보낼 토큰을 받음
  Future<String> _googleToken() async {
    GoogleSignInAccount? googleUser;

    if (kIsWeb) {
      googleUser = await _googleSignIn.signInSilently();
      googleUser ??= await _googleSignIn.signIn();
    } else {
      // 이전에 고른 구글 계정을 지워서 매번 계정 선택 창을 띄움 (다른 계정으로 바꿀 수 있게)
      await _googleSignIn.signOut();
      googleUser = await _googleSignIn.signIn();
    }

    if (googleUser == null) throw Exception('Google 로그인 취소');

    final googleAuth = await googleUser.authentication;
    final token = googleAuth.idToken ?? googleAuth.accessToken;
    if (token == null) throw Exception('토큰 없음');
    return token;
  }

  // 방금 로그인에 쓴 구글 토큰 (탈퇴 복구 때 다시 고르지 않고 그대로 씀)
  String? _lastToken;

  // 탈퇴 신청 30일 안인 계정 복구 + 로그인 → needsConsent 반환
  Future<bool> restoreWithdrawal() async {
    final token = _lastToken;
    if (token == null) throw Exception('다시 로그인해 주세요.');
    final authResponse = await _remote.loginWithGoogle(token, restore: true);
    await _local.saveTokens(
      accessToken:  authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );
    return authResponse.needsConsent;
  }

  Future<UserModel> getMe() => _remote.getMe();

  Future<UserModel> updateNickname(String nickname) =>
      _remote.updateNickname(nickname);

  Future<void> completeConsent({required bool marketingAgreed}) =>
      _remote.completeConsent(marketingAgreed: marketingAgreed);

  Future<void> updateMarketingConsent(bool value) =>
      _remote.updateMarketingConsent(value);

  Future<void> logout() async {
    final refreshToken = await _local.getRefreshToken();
    if (refreshToken != null) await _remote.logout(refreshToken);
    await _local.clearAll();
    await _googleSignIn.signOut();
  }

  Future<void> withdraw() async {
    await _remote.withdraw();
    await _local.clearAll();
    await _googleSignIn.signOut();
  }
}