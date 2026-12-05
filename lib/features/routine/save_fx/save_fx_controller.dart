import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../data/datasources/item_remote_ds.dart';
import '../../adventure/battle_anim/battle_anim_config.dart';
import '../../adventure/battle_anim/battle_anim_player.dart';
import 'save_fx_config.dart';
import 'save_fx_painter.dart';

/// 운동 저장 이펙트 재생기
/// - prepare(): 화면을 열 때 설정과 '가방에서 착용한 이펙트'를 미리 읽어 둠 (못 읽으면 불꽃 베기)
/// - play(): 저장 성공 때 화면 맨 위 층(Overlay)에 그림. 터치는 그대로 아래로 통과
/// - 버튼 눌림(pressScale)·화면 흔들림(shake)은 화면 쪽에서 이 값을 읽어 적용
class SaveFxController {
  SaveFxController({required TickerProvider vsync})
      : anim = AnimationController(vsync: vsync);

  final AnimationController anim;
  SaveFxParams? _p;
  List<ui.Image> _frames = const [];
  OverlayEntry? _entry;
  double _scale = 1; // 실험실 1 = 화면 몇 px
  bool _disposed = false;

  /// 지금 쓰는 이펙트 이름 (확인용)
  String? get effectKey => _p?.key;

  double get _ms => anim.value * (_p?.totalMs ?? 1600);

  /// forceKey = 미리보기처럼 이펙트를 직접 고를 때 (가방을 안 읽음)
  Future<void> prepare({String? forceKey}) async {
    try {
      final config = await SaveFxConfig.load();
      String? equipped = forceKey;
      if (forceKey == null) {
        try {
          for (final item in await ItemRemoteDataSource().getMyItems()) {
            if (item.equipped) equipped = item.itemKey;
          }
        } catch (_) {
          // 가방을 못 읽으면 기본 이펙트
        }
      }
      final p = config.resolve(equipped);
      // 배틀 그림 모드면 배틀 이펙트 그림을 미리 읽음
      final frames = p.kind == 'battle'
          ? await BattleAnimImages.loadAll(
              BattleAnimAsset.effectPaths(p.key, p.i('frames', 10)))
          : const <ui.Image>[];
      if (_disposed) return;
      _p = p;
      _frames = frames;
    } catch (_) {
      // 설정 파일을 못 읽으면 이펙트 없이 저장만
    }
  }

  /// 저장 버튼 크기 (눌렸다 돌아옴)
  double get pressScale {
    final p = _p;
    if (p == null || !anim.isAnimating) return 1;
    return 1 - (p.n('pressDepth', 6) / 100) * SaveFxPainter.press(_ms);
  }

  /// 화면 흔들림 (px)
  Offset get shake {
    final p = _p;
    if (p == null || !anim.isAnimating) return Offset.zero;
    return SaveFxPainter.shakeAt(p, _ms) * _scale;
  }

  /// buttonKey = 저장 버튼에 붙인 GlobalKey (버튼 자리 = 이펙트 기준)
  void play(BuildContext context, GlobalKey buttonKey) {
    final p = _p;
    if (p == null || _disposed) return;
    final overlay = Overlay.maybeOf(context);
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    final buttonBox =
        buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (overlay == null ||
        overlayBox == null ||
        buttonBox == null ||
        !buttonBox.attached) return;

    final topLeft =
        overlayBox.globalToLocal(buttonBox.localToGlobal(Offset.zero));
    final button = topLeft & buttonBox.size;
    _scale = overlayBox.size.width / labWidth;
    final shape = SaveFxShape.build(p, labButtonTop - button.top / _scale);
    final frames = _frames;

    _remove();
    _entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: SaveFxPainter(
              repaint: anim,
              p: p,
              shape: shape,
              button: button,
              frames: frames,
              ms: () => _ms,
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    anim.duration = Duration(milliseconds: p.totalMs.round());
    anim.forward(from: 0).whenComplete(_remove);
  }

  void _remove() {
    _entry?.remove();
    _entry = null;
  }

  void dispose() {
    _disposed = true;
    _remove();
    anim.dispose();
  }
}
