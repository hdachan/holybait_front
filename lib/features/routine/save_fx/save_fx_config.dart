import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 운동 저장 이펙트 설정 (assets/battle/save_fx.json)
/// 값은 '운동 저장 이펙트 실험실'(claude.ai 아티팩트)에서 정한 것 그대로.
/// 좌표는 실험실 화면(폭 360) 기준이고, 저장 버튼 윗선이 y = 580.
class SaveFxConfig {
  static const assetPath = 'assets/battle/save_fx.json';

  final String defaultKey;
  final Map<String, SaveFxParams> effects;

  SaveFxConfig(this.defaultKey, this.effects);

  static Future<SaveFxConfig>? _loading;

  /// 한 번만 읽고 계속 씀
  static Future<SaveFxConfig> load() => _loading ??= () async {
        final raw = jsonDecode(await rootBundle.loadString(assetPath))
            as Map<String, dynamic>;
        final effects = (raw['effects'] as Map<String, dynamic>).map((k, v) =>
            MapEntry(k, SaveFxParams(k, Map<String, dynamic>.from(v as Map))));
        return SaveFxConfig(raw['default'] as String? ?? 'fire_slash', effects);
      }();

  /// 착용한 이펙트 → 없거나 모르는 이름이면 기본(불꽃 베기)
  SaveFxParams resolve(String? key) =>
      effects[key] ?? effects[defaultKey] ?? effects.values.first;
}

/// 이펙트 하나의 값 (실험실 조절판 이름 그대로)
class SaveFxParams {
  final String key;
  final Map<String, dynamic> _m;

  SaveFxParams(this.key, this._m);

  double n(String k, [double d = 0]) {
    final v = _m[k];
    return v is num ? v.toDouble() : d;
  }

  int i(String k, [int d = 0]) {
    final v = _m[k];
    return v is num ? v.round() : d;
  }

  bool b(String k) => _m[k] == true;

  String s(String k, [String d = '']) {
    final v = _m[k];
    return v is String ? v : d;
  }

  /// bolt = 번개 / press = 버튼용 모양 / battle = 배틀 그림 그대로
  String get kind => s('kind', 'press');
  bool get isBolt => kind == 'bolt';
  double get totalMs => n('totalMs', 1600);

  /// 맞는 순간 (빛줄기·별·번쩍이 이때부터)
  double get hitMs {
    if (isBolt) return n('boltStartMs') + n('boltGrowMs');
    if (kind == 'press') return n('boltStartMs') + 60;
    return n('boltStartMs') + n('fxMs') * n('hitAt');
  }

  /// 색: 번개는 번개 색, 나머지는 이 이펙트의 3색
  SaveFxTheme get theme {
    if (isBolt)
      return SaveFxTheme.bolt[s('color', 'gold')] ?? SaveFxTheme.bolt['gold']!;
    final outer = hex(s('colOuter', '#ff6a2a'));
    final mid = hex(s('colMid', '#ffc861'));
    return SaveFxTheme(
      outer: outer,
      mid: mid,
      core: hex(s('colCore', '#ffffff')),
      glow: mid,
      tint: Color.fromARGB(255, (outer.r * 255 * 0.55).round(),
          (outer.g * 255 * 0.55).round(), (outer.b * 255 * 0.55).round()),
    );
  }

  static Color hex(String h) =>
      Color(int.parse(h.replaceFirst('#', ''), radix: 16) | 0xFF000000);
}

class SaveFxTheme {
  final Color outer, mid, core, glow, tint;

  const SaveFxTheme({
    required this.outer,
    required this.mid,
    required this.core,
    required this.glow,
    required this.tint,
  });

  /// 실험실 번개 색 3가지
  static const bolt = {
    'gold': SaveFxTheme(
        outer: Color(0xFFFF9D2E),
        mid: Color(0xFFFFD77A),
        core: Color(0xFFFFFBEA),
        glow: Color(0xFFFFC45A),
        tint: Color(0xFF7846C8)),
    'blue': SaveFxTheme(
        outer: Color(0xFF3D6BFF),
        mid: Color(0xFF9CC8FF),
        core: Color(0xFFFFFFFF),
        glow: Color(0xFF78A0FF),
        tint: Color(0xFF3246B4)),
    'purple': SaveFxTheme(
        outer: Color(0xFF9B5CFF),
        mid: Color(0xFFD2B0FF),
        core: Color(0xFFFFFFFF),
        glow: Color(0xFFBE8CFF),
        tint: Color(0xFF6E32C8)),
  };
}
