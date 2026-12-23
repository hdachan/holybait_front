import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../../core/constants/api_constants.dart';
import '../../core/device/device_info.dart';
import '../models/auth_response.dart';
import '../models/user_model.dart';

class AuthRemoteDataSource {
  final Dio _dio = ApiClient.dio;

  // restore: 탈퇴 신청 30일 안인 계정을 복구하고 로그인
  Future<AuthResponse> loginWithGoogle(String idToken, {bool restore = false}) async {
    final res = await _dio.post(ApiConstants.login, data: {
      'provider':   'GOOGLE',
      'idToken':    idToken,
      'deviceInfo': deviceInfoLabel,
      if (restore) 'restore': true,
    });
    return AuthResponse.fromJson(res.data);
  }

  Future<UserModel> getMe() async {
    final res = await _dio.get(ApiConstants.me);
    return UserModel.fromJson(res.data);
  }

  Future<UserModel> updateNickname(String nickname) async {
    final res = await _dio.patch(ApiConstants.me, data: {'nickname': nickname});
    return UserModel.fromJson(res.data);
  }

  Future<void> completeConsent({required bool marketingAgreed}) async {
    await _dio.post('/auth/consent', data: {'marketingAgreed': marketingAgreed});
  }

  Future<void> updateMarketingConsent(bool marketingAgreed) async {
    await _dio.patch('/auth/consent/marketing',
        data: {'marketingAgreed': marketingAgreed});
  }

  Future<void> logout(String refreshToken) async {
    await _dio.post(ApiConstants.logout, data: {
      'refreshToken': refreshToken,
      'deviceInfo': deviceInfoLabel,
    });
  }

  Future<void> withdraw() async => await _dio.delete(ApiConstants.withdraw);
}