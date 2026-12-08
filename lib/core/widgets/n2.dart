import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../features/currency/provider/currency_provider.dart';

/// 시안 N2 (2026-12-06): 크림·주황·갈색 플랫 + 위쪽만 살짝 밝은 명암 + 1px 갈색 선
/// 주황은 브랜드 색 #F4A259 (사용자 결정, 시안 #F3AC51 대신)
class N2 {
  N2._();

  static const line = Color(0xFF5A3A20);
  static const ink = Color(0xFF2B1A10);
  static const inkSub = Color(0xFF7A5A3A);
  static const cream = Color(0xFFFDE8C5);
  static const creamLight = Color(0xFFFFF6E6);
  static const orange = Color(0xFFF4A259);
  static const orangeLight = Color(0xFFF8C27C);
  static const bg = Color(0xFFF5EEE3);
  static const chip = Color(0xFFEADBC4);
  static const green = Color(0xFF49711D);
  static const red = Color(0xFFD9483B);

  static const creamGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [creamLight, cream, cream],
    stops: [0, 0.55, 1],
  );
  static const orangeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [orangeLight, orange, orange],
    stops: [0, 0.5, 1],
  );
  static const darkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF4A3220), ink, ink],
    stops: [0, 0.6, 1],
  );
  static const brownCardGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF5E3C1C), Color(0xFF42270A), Color(0xFF42270A)],
    stops: [0, 0.55, 1],
  );

  /// 화면 배경 (캐릭터·모험은 가운데가 밝은 원형)
  static const radialBg = RadialGradient(
    center: Alignment(0, -0.16),
    radius: 0.9,
    colors: [Color(0xFFFFFDF8), Color(0xFFF8F1E6), Color(0xFFF0E5D3), Color(0xFFE3D3B8)],
    stops: [0, 0.45, 0.72, 1],
  );

  /// 아래로 딱 떨어지는 그림자 (버튼·작은 카드)
  static const dropShadow = [
    BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2)),
  ];

  /// 흐린 그림자 (홈 루틴 카드)
  static const softShadow = [
    BoxShadow(color: Color(0x295A3A20), offset: Offset(0, 2), blurRadius: 5),
  ];

  static BoxDecoration box({
    Gradient gradient = creamGradient,
    double radius = 16,
    List<BoxShadow> shadow = dropShadow,
    Color border = line,
    double borderWidth = 1,
  }) =>
      BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: borderWidth),
        boxShadow: shadow,
      );

  // ── 아이콘 (시안 HTML 안의 SVG 그대로) ──
  static const fruitSvg =
      '<svg viewBox="0 0 24 24"><path d="M12 6.4 C12.2 4.6 13.2 3.2 14.8 2.6" fill="none" stroke="#5A3A20" stroke-width="1.6" stroke-linecap="round"/><path d="M12.8 5.6 C14.6 3.6 17.8 3.8 18.8 5 C17.4 6.9 14.6 7.2 12.8 5.6 Z" fill="#5F8A30" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M12 6.6 C7.2 6.2 3.6 9.6 3.6 14 C3.6 18.6 7.4 21.6 12 21.6 C16.6 21.6 20.4 18.6 20.4 14 C20.4 9.6 16.8 6.2 12 6.6 Z" fill="#F39A4C" stroke="#5A3A20" stroke-width="1.6" stroke-linejoin="round"/><path d="M12 6.8 C13.4 9.8 13.4 18 12 21.4 C16.4 21.4 20.2 18.4 20.2 14 C20.2 9.8 16.6 6.6 12 6.8 Z" fill="#DE7A32"/><path d="M12 7 C11.1 10.6 11.1 17.4 12 21.4" fill="none" stroke="#5A3A20" stroke-width="1" stroke-linecap="round"/><ellipse cx="7.6" cy="11.4" rx="1.6" ry="2.2" transform="rotate(25 7.6 11.4)" fill="#FFFFFF" fill-opacity="0.7"/></svg>';
  static const pebbleSvg =
      '<svg viewBox="0 0 24 24"><path d="M3.4 14.2 C3.2 10.2 7.6 7.4 12.6 7.6 C17.8 7.8 21 10.6 20.7 14 C20.4 17.6 16.4 19.4 11.8 19.2 C7 19 3.6 17.6 3.4 14.2 Z" fill="#A3B1B4" stroke="#5A3A20" stroke-width="1.6" stroke-linejoin="round"/><path d="M4.4 15.6 C6 17.8 9 18.4 11.8 18.4 C15.6 18.5 19 17.2 19.8 15 C17.6 16.4 14.8 16.8 11.8 16.7 C8.8 16.6 6.2 16.3 4.4 15.6 Z" fill="#83959A"/><path d="M7.4 10.6 C9 9.6 11.2 9.2 13.2 9.3" fill="none" stroke="#FFFFFF" stroke-opacity="0.85" stroke-width="1.5" stroke-linecap="round"/><path d="M17.4 4.2 C16.6 5.4 16.2 6.1 16.2 6.6 a1.2 1.2 0 0 0 2.4 0 C18.6 6.1 18.2 5.4 17.4 4.2 Z" fill="#7FC4E0" stroke="#5A3A20" stroke-width="1"/></svg>';
  static const cartSvg =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#5A3A20" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 4h2l2 11h11l2-8H6"/><circle cx="9" cy="19" r="1.5"/><circle cx="17" cy="19" r="1.5"/></svg>';
  static const bagSvg =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#5A3A20" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="7" width="14" height="13" rx="3"/><path d="M9 7V5a3 3 0 0 1 6 0v2M5 12h14"/></svg>';
  static const questSvg =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#5A3A20" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4V3h6v1M9 10h6M9 14h6M9 18h3"/></svg>';
  static const compassLineSvg =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#FDE8C5" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M15.5 8.5l-2 5-5 2 2-5z"/></svg>';
  static const compassNeedleSvg =
      '<svg viewBox="0 0 24 24"><g transform="rotate(45 12 12)"><path d="M12 3 L14.5 12 L12 21 L9.5 12 Z" fill="#2B1A10"/><path d="M12 3 L14.5 12 L9.5 12 Z" fill="#D9483B"/></g><circle cx="12" cy="12" r="1.6" fill="#F4C542" stroke="#5A3A20" stroke-width="1"/></svg>';
  static const levelFlagSvg =
      '<svg viewBox="0 0 58 62"><defs><linearGradient id="lvg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6E9A3A"/><stop offset="0.5" stop-color="#49711D"/><stop offset="1" stop-color="#49711D"/></linearGradient></defs><path d="M5 1 H53 V56 L29 48 L5 56 Z" fill="url(#lvg)" stroke="#5A3A20" stroke-width="0.75" stroke-linejoin="round"/></svg>';
  static const nameplateSvg =
      '<svg viewBox="0 0 216 62"><path d="M8 9 L58 6 L63 12 L70 5 L176 7 L196 6 L203 13 L197 19 L209 26 L200 33 L211 41 L202 48 L207 55 L10 57 L5 45 L9 33 L4 22 Z" transform="translate(0 3)" fill="#5A3A20" fill-opacity="0.35"/><path d="M8 9 L58 6 L63 12 L70 5 L176 7 L196 6 L203 13 L197 19 L209 26 L200 33 L211 41 L202 48 L207 55 L10 57 L5 45 L9 33 L4 22 Z" fill="#C88A55" stroke="#6E4628" stroke-width="2" stroke-linejoin="round"/><circle cx="17" cy="19" r="2.6" fill="#5A3A20"/><circle cx="17" cy="45" r="2.6" fill="#5A3A20"/><circle cx="186" cy="19" r="2.6" fill="#5A3A20"/><circle cx="186" cy="45" r="2.6" fill="#5A3A20"/></svg>';

  /// 불꽃 (연속 운동 · 운동한 날, 시안 home_result)
  static const flameSvg =
      '<svg viewBox="0 0 24 24"><path d="M12 2.6 C12.8 5.6 15.6 7.2 17.2 9.6 C18.8 12 19.2 14.2 18.6 16.4 C17.8 19.4 15.2 21.4 12 21.4 C8.8 21.4 6.2 19.4 5.4 16.4 C4.8 14 5.6 11.4 7.4 9.6 C7.6 11.2 8.4 12.2 9.4 12.6 C9 9.2 10.2 5.4 12 2.6 Z" fill="#F07A3A" stroke="#5A3A20" stroke-width="1.3" stroke-linejoin="round"/><path d="M12 10.2 C12.6 12 14.6 13 15.2 15 C15.8 17.4 14.2 19.6 12 19.6 C9.8 19.6 8.2 17.8 8.8 15.6 C9.1 14.6 9.8 13.9 10.5 13.6 C10.6 14.6 11 15.2 11.6 15.4 C11.2 13.6 11.4 11.6 12 10.2 Z" fill="#F8C27C"/><path d="M12 15.2 C12.5 16.2 13.4 16.6 13.4 17.6 C13.4 18.5 12.8 19.1 12 19.1 C11.2 19.1 10.6 18.5 10.6 17.6 C10.6 16.8 11.4 16.2 12 15.2 Z" fill="#FFF6E6"/><path d="M8.6 8.4 C8.2 9.2 8 10 8.1 10.8" fill="none" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="1.2" stroke-linecap="round"/></svg>';

  static Widget svg(String s, double size) =>
      SvgPicture.string(s, width: size, height: size);
}

/// 숫자에 쉼표 (1240 → 1,240)
String n2Comma(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// 상단 재화: 열매 = 골드, 조약돌 = 신발코인 (사용자 결정 2026-12-06)
class N2CurrencyRow extends StatelessWidget {
  const N2CurrencyRow({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<CurrencyProvider>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _pill(N2.fruitSvg, c.gold),
        const SizedBox(width: 8),
        _pill(N2.pebbleSvg, c.shoeCoin),
      ],
    );
  }

  Widget _pill(String icon, int value) => Container(
        height: 32,
        padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
        decoration: N2.box(radius: 16, shadow: const []),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            N2.svg(icon, 24),
            const SizedBox(width: 6),
            Text(n2Comma(value),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w900, color: N2.ink)),
          ],
        ),
      );
}

/// 화면 맨 위 줄: 왼쪽 제목, 오른쪽 재화
class N2Header extends StatelessWidget {
  final String? title;

  /// 제목 대신 왼쪽에 둘 것 (홈 🔥 연속 운동 칩)
  final Widget? leading;
  const N2Header({super.key, this.title, this.leading});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      child: Row(
        children: [
          if (leading != null) leading!,
          if (title != null)
            Text(title!,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                    color: N2.ink)),
          const Spacer(),
          const N2CurrencyRow(),
        ],
      ),
    );
  }
}

/// 40×40 크림 아이콘 버튼 (뒤로가기·＋ 등)
class N2IconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onTap;
  final double size;
  final double radius;
  const N2IconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 40,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: N2.box(radius: radius),
        child: icon,
      ),
    );
  }
}

/// 글 입력칸 (시안: 연한 크림 + 1px 갈색 선 + 안쪽 그림자 느낌)
InputDecoration n2InputDecoration({required String hint, Widget? prefix, Widget? suffix}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
        fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFFB9A58A)),
    filled: true,
    fillColor: const Color(0xFFFFF8EC),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    prefixIcon: prefix,
    suffixIcon: suffix,
    border: border(N2.line, 1),
    enabledBorder: border(N2.line, 1),
    focusedBorder: border(N2.orange, 1.6),
  );
}

/// 동그란 알약 칩 (부위 고르기). 고르면 주황
class N2Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double height;
  final bool check; // 고른 칩 앞에 ✓
  const N2Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.height = 34,
    this.check = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: height,
        padding: EdgeInsets.fromLTRB(selected && check ? 10 : 14, 0, 14, 0),
        decoration: selected
            ? N2.box(gradient: N2.orangeGradient, radius: height / 2, shadow: const [])
            : BoxDecoration(
                color: const Color(0xFFFFF8EC),
                borderRadius: BorderRadius.circular(height / 2),
                border: Border.all(color: N2.line),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected && check) ...[
              const Icon(Icons.check_rounded, size: 16, color: N2.ink),
              const SizedBox(width: 4),
            ],
            Text(label,
                style: TextStyle(
                    fontSize: height >= 36 ? 14 : 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? N2.ink : N2.line)),
          ],
        ),
      ),
    );
  }
}

/// 큰 버튼 (진한 / 주황 / 크림). 비활성이면 점선 느낌의 옅은 칸
enum N2ButtonKind { dark, orange, cream }

class N2Button extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final N2ButtonKind kind;
  final double height;
  final Widget? leading;
  final Widget? child;
  const N2Button({
    super.key,
    required this.label,
    this.onPressed,
    this.kind = N2ButtonKind.dark,
    this.height = 52,
    this.leading,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final gradient = switch (kind) {
      N2ButtonKind.dark => N2.darkGradient,
      N2ButtonKind.orange => N2.orangeGradient,
      N2ButtonKind.cream => N2.creamGradient,
    };
    final fg = kind == N2ButtonKind.dark ? N2.cream : N2.ink;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: enabled
            ? N2.box(gradient: gradient, radius: 14)
            : BoxDecoration(
                color: const Color(0xFFEFE4D2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD9C7AA), width: 1.5),
              ),
        child: child ??
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Text(label,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: enabled ? fg : const Color(0xFFB9A585))),
              ],
            ),
      ),
    );
  }
}

/// 뒤로가기 화살표 (시안 ← 버튼)
class N2BackButton extends StatelessWidget {
  final VoidCallback? onTap;
  const N2BackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return N2IconButton(
      onTap: onTap ?? () => Navigator.maybePop(context),
      icon: const Icon(Icons.arrow_back_rounded, size: 22, color: N2.ink),
    );
  }
}
