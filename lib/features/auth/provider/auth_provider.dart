import 'package:flutter/material.dart';
import '../../../core/analytics/analytics.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/user_model.dart';
import '../../../data/models/auth_response.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/server_error.dart';
import 'package:dio/dio.dart';

// 게스트 → 구글 연결 결과 (2026-12-28)
enum GuestLinkResult { linked, switched, needsConfirm, cancelled, failed }

enum AuthStatus { initial, loading, authenticated, unauthenticated, banned, deleted, withdrawPending, error }

class AuthProvider extends ChangeNotifier {
  final _repository = AuthRepository();

  AuthStatus _status = AuthStatus.initial;
  UserModel?  _user;
  String?     _errorMessage;
  bool        _needsConsent = false;

  AuthStatus get status       => _status;
  UserModel? get user         => _user;
  String?    get errorMessage => _errorMessage;
  bool get isAuthenticated    => _status == AuthStatus.authenticated;
  bool get needsConsent       => _needsConsent;
  bool get marketingAgreed    => _user?.marketingAgreed ?? false;
  bool get isGuest            => _user?.isGuest ?? false; // 로그인 없이 둘러보기

  Future<void> checkAuth() async {
    _set(AuthStatus.loading);
    try {
      if (await _repository.hasToken()) {
        _user = await _repository.getMe();
        // 기존 유저도 동의 안 했으면 동의 화면으로
        _needsConsent = !(_user?.consentCompleted ?? false);
        _set(AuthStatus.authenticated);
      } else {
        _set(AuthStatus.unauthenticated);
      }
    } catch (_) {
      _set(AuthStatus.unauthenticated);
    }
  }

  Future<void> loginWithGoogle() async {
    _set(AuthStatus.loading);
    try {
      _needsConsent = await _repository.loginWithGoogle();
      _user = await _repository.getMe();
      _set(AuthStatus.authenticated);
    } on DioException catch (e) {
      // 정지·탈퇴 계정 — 서버가 code 로 알려줌 → 로그인 화면이 안내 표시
      final code = serverErrorCode(e);
      if (code == AuthErrorCode.userBanned.code) {
        _set(AuthStatus.banned);
        return;
      }
      if (code == AuthErrorCode.userDeleted.code) {
        _set(AuthStatus.deleted);
        return;
      }
      if (code == AuthErrorCode.withdrawPending.code) {
        _set(AuthStatus.withdrawPending);
        return;
      }

      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown) {
        _errorMessage = '서버에 연결할 수 없습니다.\n잠시 후 다시 시도해주세요.';
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        _errorMessage = '연결 시간이 초과됐습니다.\n네트워크 상태를 확인해주세요.';
      } else {
        _errorMessage = '로그인 중 오류가 발생했습니다.';
      }
      _set(AuthStatus.error);
    } on AppException catch (e) {
      switch (e.errorCode) {
        case AuthErrorCode.userBanned:
          _set(AuthStatus.banned);
        case AuthErrorCode.userDeleted:
          _set(AuthStatus.deleted);
        case AuthErrorCode.refreshTokenReused:
          _errorMessage = '비정상적인 접근이 감지됐습니다.\n다시 로그인해주세요.';
          _set(AuthStatus.error);
        default:
          _errorMessage = '로그인에 실패했습니다.\n다시 시도해주세요.';
          _set(AuthStatus.error);
      }
    } catch (e) {
      if (e.toString().contains('Google 로그인 취소')) {
        _set(AuthStatus.unauthenticated);
        return;
      }
      _errorMessage = '알 수 없는 오류가 발생했습니다.';
      _set(AuthStatus.error);
    }
  }

  // 로그인 없이 둘러보기 (2026-12-28) → 동의 화면부터
  Future<void> loginAsGuest() async {
    _set(AuthStatus.loading);
    try {
      _needsConsent = await _repository.loginAsGuest();
      _user = await _repository.getMe();
      _set(AuthStatus.authenticated);
    } on DioException catch (e) {
      _errorMessage = e.response?.statusCode == 429
          ? '잠시 후 다시 해 주세요.'
          : '서버에 연결할 수 없습니다.\n잠시 후 다시 시도해주세요.';
      _set(AuthStatus.error);
    } catch (_) {
      _errorMessage = '알 수 없는 오류가 발생했습니다.';
      _set(AuthStatus.error);
    }
  }

  // 게스트 계정에 구글 연결. 성공하면 토큰만 바뀌고, 화면은 부른 쪽이 처음부터 다시 불러옴
  // 이미 가입한 구글일 때 두 계정 숫자 (needsConfirm 일 때만)
  LinkConflict? linkConflict;

  Future<GuestLinkResult> linkGoogle({String? choice}) async {
    try {
      final r = await _repository.linkGoogle(choice: choice);
      linkConflict = r.conflict;
      if (r.conflict != null) return GuestLinkResult.needsConfirm;
      return r.switchedAccount == true ? GuestLinkResult.switched : GuestLinkResult.linked;
    } on DioException catch (e) {
      final code = serverErrorCode(e);
      if (code == AuthErrorCode.userBanned.code) {
        _errorMessage = '그 구글 계정은 정지된 계정이에요.';
      } else if (code == AuthErrorCode.withdrawPending.code) {
        _errorMessage = '그 구글 계정은 탈퇴 신청한 계정이에요.\n로그아웃 후 그 계정으로 로그인하면 복구할 수 있어요.';
      } else if (code == AuthErrorCode.userDeleted.code) {
        _errorMessage = '탈퇴한 구글 계정이에요.';
      } else {
        _errorMessage = serverErrorMessage(e) ?? '연결하지 못했어요. 다시 해 주세요.';
      }
      return GuestLinkResult.failed;
    } catch (e) {
      if (e.toString().contains('Google 로그인 취소')) return GuestLinkResult.cancelled;
      _errorMessage = '연결하지 못했어요. 다시 해 주세요.';
      return GuestLinkResult.failed;
    }
  }

  // 동의 완료 — 서버 저장에 성공했을 때만 true
  Future<bool> completeConsent({required bool marketingAgreed}) async {
    try {
      await _repository.completeConsent(marketingAgreed: marketingAgreed);
      _needsConsent = false;
      Analytics.signUp(); // 동의까지 끝낸 = 가입 완료
      _user = await _repository.getMe();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = '동의 처리에 실패했습니다.';
      notifyListeners();
      return false;
    }
  }

  // 서버의 최신 내 정보로 갱신 (걸음 저장 후 누적 걸음 반영 등)
  Future<void> refreshUser() async {
    try {
      _user = await _repository.getMe();
      notifyListeners();
    } catch (_) {
      // 실패하면 기존 정보 유지
    }
  }

  // 마케팅 동의 업데이트
  Future<bool> updateMarketingConsent(bool value) async {
    try {
      await _repository.updateMarketingConsent(value);
      _user = await _repository.getMe();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateNickname(String nickname) async {
    try {
      final updated = await _repository.updateNickname(nickname);
      _user = updated;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      final serverMsg = e.response?.data is Map
          ? e.response?.data['message']
          : null;
      _errorMessage = serverMsg ?? '닉네임 변경에 실패했습니다.';
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = '닉네임 변경에 실패했습니다.';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _set(AuthStatus.loading);
    try {
      await _repository.logout();
    } catch (_) {} finally {
      _user = null;
      _needsConsent = false;
      _set(AuthStatus.unauthenticated);
    }
  }

  // 세션 만료·정지 등으로 서버가 로그인을 끊었을 때 (토큰은 인터셉터가 이미 지움)
  void clearSession() {
    _user = null;
    _needsConsent = false;
    _set(AuthStatus.unauthenticated);
  }

  // 탈퇴 신청 30일 안인 계정 복구 → 성공하면 로그인 상태
  Future<void> restoreWithdrawal() async {
    _set(AuthStatus.loading);
    try {
      _needsConsent = await _repository.restoreWithdrawal();
      _user = await _repository.getMe();
      _set(AuthStatus.authenticated);
    } catch (_) {
      _errorMessage = '복구에 실패했습니다.\n다시 로그인해 주세요.';
      _set(AuthStatus.error);
    }
  }

  // 탈퇴 — 서버 처리에 성공했을 때만 true (실패하면 로그인 상태 유지)
  Future<bool> withdraw() async {
    _set(AuthStatus.loading);
    try {
      await _repository.withdraw();
      _user = null;
      _set(AuthStatus.unauthenticated);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _set(AuthStatus.authenticated);
      return false;
    }
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}