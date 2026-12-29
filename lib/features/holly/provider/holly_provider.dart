import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/error/server_error.dart';
import '../../../data/datasources/holly_remote_ds.dart';
import '../../../data/models/holly_model.dart';

enum HollyCardState { waiting, saving, done, declined }

/// 대화 한 줄 (내 말 또는 홀리의 답)
class HollyMessage {
  final bool mine;
  final String text;
  final HollyCard? card;
  final List<HollyChoice> choices;
  HollyCardState cardState = HollyCardState.waiting;

  HollyMessage.me(this.text)
      : mine = true,
        card = null,
        choices = const [];
  HollyMessage.holly(this.text, {this.card, this.choices = const []}) : mine = false;
}

/// 홀리 (2026-12-13)
/// - 대화: 서버에 저장 안 함, 앱을 끄거나 로그아웃하면 사라짐
/// - 기억 탭 설정: 서버에 계정별 저장. 드롭세트 숨김은 운동 기록 화면에서 바로 써야 해서 폰에도 복사해 둠
class HollyProvider extends ChangeNotifier {
  HollyProvider({HollyRemoteDataSource? ds}) : _ds = ds ?? HollyRemoteDataSource();

  static const _cacheKey = 'holly_dropset_hidden';
  static const _allKey = 'holly_all_in_one';
  final HollyRemoteDataSource _ds;

  HollySettings _settings = const HollySettings();
  bool _loaded = false;
  bool _loading = false;
  bool _sending = false;
  int _session = 0; // 로그아웃하면 올라감 → 이전 계정의 늦은 응답을 버림
  final List<HollyMessage> _messages = [];

  HollySettings get settings => _settings;
  bool get loaded => _loaded; // 서버 값을 받았는지 (기억 탭)
  bool get loading => _loading;
  bool get sending => _sending;
  List<HollyMessage> get messages => List.unmodifiable(_messages);
  bool get dropsetHidden => _settings.dropsetHidden;
  bool get allInOne => _settings.allInOne;

  /// 키·몸무게를 처음 저장할 때인지 → 화면이 동의 창을 먼저 띄움 (지우기는 동의 필요 없음)
  bool needsBodyConsent(Map<String, dynamic> changes) =>
      !_settings.bodyConsented &&
      (changes['heightCm'] != null || changes['weightKg'] != null);

  Future<void> load() async {
    if (_loading) return;
    final session = _session;
    _loading = true;
    notifyListeners();
    try {
      if (!_loaded) {
        final prefs = await SharedPreferences.getInstance();
        if (session != _session) return;
        final hidden = prefs.getBool(_cacheKey) ?? false;
        final all = prefs.getBool(_allKey) ?? false;
        if (!_loaded && (hidden || all)) {
          _settings = HollySettings(dropsetHidden: hidden, allInOne: all);
          notifyListeners();
        }
      }
      final s = await _ds.getSettings();
      if (session == _session) await _apply(s);
    } catch (_) {
      // 실패하면 이전 값 유지
    } finally {
      if (session == _session) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// 성공하면 null, 실패하면 보여 줄 문구
  Future<String?> update(Map<String, dynamic> changes) async {
    final session = _session;
    try {
      final s = await _ds.updateSettings(changes);
      if (session == _session) await _apply(s);
      return null;
    } catch (e) {
      return serverErrorMessage(e) ?? '저장하지 못했어요. 잠시 후 다시 해주세요.';
    }
  }

  Future<void> _apply(HollySettings s) async {
    _settings = s;
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cacheKey, s.dropsetHidden);
    await prefs.setBool(_allKey, s.allInOne);
  }

  Future<void> send(String text) async {
    final message = text.trim();
    if (message.isEmpty || _sending) return;
    final session = _session;
    _messages.add(HollyMessage.me(message));
    _sending = true;
    notifyListeners();
    HollyMessage answer;
    try {
      final r = await _ds.chat(message);
      answer = HollyMessage.holly(r.reply, card: r.card, choices: r.choices);
    } catch (e) {
      answer = HollyMessage.holly(
          serverErrorMessage(e) ?? '지금은 대답을 못 하고 있어요. 잠시 후 다시 말해주세요.');
    }
    if (session != _session) return;
    _sending = false;
    _messages.add(answer);
    notifyListeners();
  }

  Future<void> confirmCard(HollyMessage m, {bool bodyConsent = false}) async {
    if (m.card == null || m.cardState != HollyCardState.waiting) return;
    final session = _session;
    m.cardState = HollyCardState.saving;
    notifyListeners();
    final error = await update(
        {...m.card!.changes, if (bodyConsent) 'bodyConsent': true});
    if (session != _session) return;
    m.cardState = error == null ? HollyCardState.done : HollyCardState.waiting;
    _messages.add(HollyMessage.holly(error ?? m.card!.doneMessage));
    notifyListeners();
  }

  void declineCard(HollyMessage m) {
    if (m.cardState != HollyCardState.waiting) return;
    m.cardState = HollyCardState.declined;
    _messages.add(HollyMessage.holly('알겠어요. 그대로 둘게요.'));
    notifyListeners();
  }

  void reset() {
    _session++;
    _settings = const HollySettings();
    _loaded = false;
    _loading = false;
    _sending = false;
    _messages.clear();
    notifyListeners();
    SharedPreferences.getInstance().then((p) {
      p.remove(_cacheKey);
      p.remove(_allKey);
    });
  }
}
