import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../models/holly_model.dart';

// 홀리 API (대화 + 기억 탭 설정)
class HollyRemoteDataSource {
  final Dio _dio = ApiClient.dio;

  Future<HollyReply> chat(String message) async {
    final res = await _dio.post('/holly/chat', data: {'message': message});
    return HollyReply.fromJson(res.data);
  }

  Future<HollySettings> getSettings() async {
    final res = await _dio.get('/holly/settings');
    return HollySettings.fromJson(res.data);
  }

  /// 보낸 칸만 바뀜 (값이 null이면 지움)
  Future<HollySettings> updateSettings(Map<String, dynamic> changes) async {
    final res = await _dio.patch('/holly/settings', data: changes);
    return HollySettings.fromJson(res.data);
  }
}
