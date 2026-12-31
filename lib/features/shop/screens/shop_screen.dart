import 'package:dio/dio.dart';
import '../../../core/analytics/analytics.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../currency/provider/currency_provider.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../widgets/effect_shop_section.dart';
import '../../../core/widgets/max_width.dart';

/// 상점 = "갑판 시장" (시안 N2 ShopDeckB2, 2026-12-08)
/// 나무 갑판 판자 위에 "WANTED 선원 모집" 쪽지 + 주황 모집 버튼 (= 캐릭터 뽑기, 골드 = 열매)
/// 아래는 기존 공격 이펙트 판매 칸 (시안에 없어 그대로, 색만 맞춤)
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  // 갑판 시장 제목 옆 해(나침반) 아이콘 — 시안 SVG 그대로
  static const _sunSvg =
      '<svg viewBox="0 0 24 24"><g stroke="#5A3A20" stroke-width="1.6" stroke-linecap="round"><path d="M12 1.8v4M12 18.2v4M1.8 12h4M18.2 12h4M4.8 4.8l2.8 2.8M16.4 16.4l2.8 2.8M4.8 19.2l2.8-2.8M16.4 7.6l2.8-2.8"/></g><circle cx="12" cy="12" r="6.4" fill="none" stroke="#5A3A20" stroke-width="2.6"/><circle cx="12" cy="12" r="6.4" fill="none" stroke="#C88A55" stroke-width="1.2"/><circle cx="12" cy="12" r="2.2" fill="#F3AC51" stroke="#5A3A20" stroke-width="1.2"/></svg>';

  // 선원 모집소 닻 아이콘
  static const _anchorSvg =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#5A3A20" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="5" r="2.2"/><path d="M12 7.2V21M8 11h8M4.5 14.5c0 3.6 3.4 6.5 7.5 6.5s7.5-2.9 7.5-6.5"/></svg>';

  @override
  Widget build(BuildContext context) {
    final gachaCost = context.watch<AdventureProvider>().gachaCost;

    return Scaffold(
      backgroundColor: N2.bg,
      body: MaxSafeArea(
        bottom: false,
        child: Column(
          children: [
            // 위: ← 갑판 시장 · 재화
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Row(
                children: [
                  const N2BackButton(),
                  const SizedBox(width: 8),
                  N2.svg(_sunSvg, 26),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text('갑판 시장',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: N2.ink)),
                  ),
                  Transform.scale(
                    scale: 0.92,
                    alignment: Alignment.centerRight,
                    child: const N2CurrencyRow(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    16, 8, 16, 28 + MediaQuery.of(context).viewPadding.bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    _sectionTitle(_anchorSvg, '선원 모집소', '새 캐릭터를 만나요'),
                    const SizedBox(height: 12),
                    _DeckBoard(
                      gachaCost: gachaCost,
                      onRecruit: () => _onGacha(context),
                    ),
                    const SizedBox(height: 24),
                    // 공격 이펙트 (인앱결제) — 아직 없는 것만
                    const EffectShopSection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _sectionTitle(String svg, String title, String sub) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          N2.svg(svg, 20),
          const SizedBox(width: 6),
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: N2.ink)),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(sub,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
          ),
        ],
      );

  // 크림 알림창 (골드 부족·슬롯 부족)
  static Future<void> _notice(BuildContext context, String title, String body) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: N2.creamLight,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: N2.line)),
        title: Text(title,
            style: const TextStyle(
                color: N2.ink, fontSize: 18, fontWeight: FontWeight.w700)),
        content: Text(body, style: const TextStyle(color: N2.inkSub)),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: N2.orange, foregroundColor: N2.ink),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  Future<void> _onGacha(BuildContext context) async {
    final currency = context.read<CurrencyProvider>();
    final adventure = context.read<AdventureProvider>();

    // 골드 부족 체크
    if (currency.gold < adventure.gachaCost) {
      _notice(context, '열매가 부족해요', '열매가 부족합니다.\n모험을 통해 열매를 모아보세요!');
      return;
    }

    // 슬롯 꽉 찬 경우 체크
    if (adventure.myCharacters.length >= adventure.slotCount) {
      _notice(context, '자리가 없어요', '슬롯이 꽉 찼습니다.\n캐릭터 화면에서 슬롯을 확장해주세요!');
      return;
    }

    try {
      final res = await ApiClient.dio.post('/shop/gacha');
      final data = res.data as Map<String, dynamic>;
      Analytics.gacha();

      if (!context.mounted) return;

      // 골드 즉시 갱신 + 캐릭터 목록 갱신
      currency.load();
      await adventure.loadStages();
      if (!context.mounted) return;

      // 결과 팝업
      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0x8C2B1A10),
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 32),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
            decoration: N2.box(radius: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('새 선원이 탔어요!',
                    style: TextStyle(
                        color: N2.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5)),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  decoration: N2.box(gradient: N2.orangeGradient, radius: 14),
                  child: Text(data['characterName'] ?? '',
                      style: const TextStyle(
                          color: N2.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 10),
                Text('남은 열매 ${n2Comma((data['remainingGold'] as num?)?.toInt() ?? 0)}',
                    style: const TextStyle(color: N2.inkSub, fontSize: 12)),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: N2Button(
                    label: '확인',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.response?.data is Map
          ? e.response?.data['message'] ?? '모집에 실패했습니다.'
          : '모집에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ));
    }
  }
}

/// 나무 갑판 판자 + WANTED 쪽지 + 모집 버튼
class _DeckBoard extends StatelessWidget {
  final int gachaCost;
  final VoidCallback onRecruit;
  const _DeckBoard({required this.gachaCost, required this.onRecruit});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD9A46C), Color(0xFFC88A55)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: N2.line),
        boxShadow: const [
          BoxShadow(color: Color(0x335A3A20), offset: Offset(0, 3), blurRadius: 8),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: CustomPaint(
          painter: _PlankPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 위 양쪽 못
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_Nail(), _Nail()],
                ),
                const SizedBox(height: 2),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: _WantedPoster(),
                ),
                const SizedBox(height: 18),
                PressBounce(
                  style: PressStyles.reward,
                  child: N2Button(
                    label: '',
                    kind: N2ButtonKind.orange,
                    height: 56,
                    onPressed: onRecruit,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        N2.svg(N2.fruitSvg, 24),
                        const SizedBox(width: 6),
                        Text('${n2Comma(gachaCost)}으로 모집하기',
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: N2.ink)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WantedPoster extends StatelessWidget {
  const _WantedPoster();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -1.5 * 3.1415926 / 180,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
            decoration: BoxDecoration(
              color: N2.creamLight,
              border: Border.all(color: N2.line),
              borderRadius: BorderRadius.circular(4),
              boxShadow: const [
                BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 4)),
              ],
            ),
            child: Column(
              children: [
                const Text('WANTED',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: Color(0xFFB5701F))),
                const SizedBox(height: 4),
                const Text('선원 모집',
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                        height: 1.1,
                        color: N2.ink)),
                const SizedBox(height: 10),
                // 누가 올지 모르는 실루엣 + ?
                Container(
                  width: 150,
                  height: 140,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1E3CB),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  foregroundDecoration: const _DashedRect(),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Opacity(
                        opacity: 0.62,
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                              Colors.black, BlendMode.srcIn),
                          child: Image.asset('assets/images/n2/meerkat_idle.png',
                              height: 128, fit: BoxFit.contain),
                        ),
                      ),
                      const Positioned(
                        top: 30,
                        child: Text('?',
                            style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                color: N2.cream)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text('우리 배에 탈 새 동료를 찾아요',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
                const SizedBox(height: 4),
                // 시안 문구 "이미 탄 선원이 오면 선원 조각으로 바뀌어요"는 서버에 조각 기능이 없어 사실대로 바꿈
                const Text('같은 선원이 또 올 수도 있어요',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500, color: N2.inkSub)),
              ],
            ),
          ),
          // 빨간 압정
          Positioned(
            top: -7,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  center: Alignment(-0.3, -0.3),
                  colors: [Color(0xFFF8C27C), Color(0xFFD9483B)],
                  stops: [0, 0.7],
                ),
                border: Border.all(color: N2.line),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Nail extends StatelessWidget {
  const _Nail();

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF8C6A4A),
          border: Border.all(color: N2.line),
        ),
      );
}

/// 판자 이음새: 42px마다 가로 줄
class _PlankPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x475A3A20)
      ..strokeWidth = 1;
    for (double y = 41.5; y < size.height; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    // 위쪽 밝은 줄
    canvas.drawLine(const Offset(0, 1), Offset(size.width, 1),
        Paint()
          ..color = const Color(0x4DFFFFFF)
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 점선 네모 (실루엣 칸)
class _DashedRect extends Decoration {
  const _DashedRect();
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DashedRectPainter();
}

class _DashedRectPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final rrect = RRect.fromRectAndRadius(
        (offset & cfg.size!).deflate(0.5), const Radius.circular(10));
    final paint = Paint()
      ..color = N2.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in (Path()..addRRect(rrect)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
      }
    }
  }
}
