import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../view_mode/view_mode_provider.dart';

/// 집중모드 디자인 (시안 holyhabit_focus_holly / focus, 2026-12-08)
/// 흰 카드 + 회색 바탕 + 파란 포인트(토스형), 글꼴 Pretendard
class F {
  F._();

  static const font = 'Pretendard';

  static const bg = Color(0xFFF2F4F6); // 바탕 · 입력칸
  static const card = Color(0xFFFFFFFF);
  static const line = Color(0xFFE5E8EB); // 테두리 · 구분선
  static const ink = Color(0xFF191F28); // 본문
  static const ink2 = Color(0xFF4E5968); // 버튼 글씨
  static const sub = Color(0xFF8B95A1); // 보조 글씨
  static const faint = Color(0xFFB0B8C1); // 화살표 · ✕
  static const radio = Color(0xFFD1D6DB); // 고르기 동그라미
  static const blue = Color(0xFF3182F6);
  static const blueSoft = Color(0xFFE8F3FF);
  static const red = Color(0xFFF04452);

  static TextStyle t(double size,
          {FontWeight weight = FontWeight.w500, Color color = ink, double? height}) =>
      TextStyle(
          fontFamily: font,
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: size >= 20 ? -0.5 : -0.2);

  static BoxDecoration cardBox({double radius = 20}) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: line),
      );

  static InputDecoration input({String? hint, String? suffix}) => InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: t(15, color: faint),
        suffixText: suffix,
        suffixStyle: t(15, color: sub),
        filled: true,
        fillColor: bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: blue, width: 1.5)),
      );
}

/// 지금 집중모드인지 (화면이 다시 그려지도록 watch)
bool isFocusMode(BuildContext context) => context.watch<ViewModeProvider>().isFocus;

/// 흰 머리 칸: ← · 오른쪽 버튼 / 큰 제목 / 회색 설명 (아래에 옅은 선)
class FocusHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  const FocusHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: F.card,
        border: Border(bottom: BorderSide(color: F.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  if (onBack != null)
                    IconButton(
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22, color: F.ink),
                    ),
                  const Spacer(),
                  ...actions,
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: F.t(26, weight: FontWeight.w700)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: F.t(15, color: F.sub)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 머리 칸 오른쪽 작은 버튼 (저장 = 연한 파랑, 그 외 = 회색 알약)
class FocusPill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool blue;
  final Widget? leading;

  const FocusPill(this.label, {super.key, this.onTap, this.blue = false, this.leading});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: blue ? F.blueSoft : F.bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          Text(label,
              style: F.t(14,
                  weight: blue ? FontWeight.w700 : FontWeight.w600,
                  color: blue ? F.blue : F.ink2)),
        ]),
      ),
    );
  }
}

/// 아래 큰 버튼 (파랑 / 꺼지면 회색)
class FocusButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool soft; // 연한 파랑 (+ 세트 추가 같은 보조 버튼)
  final double height;

  const FocusButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.soft = false,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final bg = soft ? F.blueSoft : (enabled ? F.blue : F.line);
    final fg = soft ? F.blue : (enabled ? Colors.white : F.faint);
    return GestureDetector(
      onTap: enabled ? onPressed : null,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
            : Text(label, style: F.t(17, weight: FontWeight.w700, color: fg)),
      ),
    );
  }
}

/// 가운데 팝업 (시안: 흰 카드, 위 아이콘, 제목·설명, 회색/파랑 버튼 두 개)
Future<bool?> showFocusDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String cancel,
  required String ok,
  Widget? icon,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (ctx) => Dialog(
      backgroundColor: F.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon, const SizedBox(height: 16)],
            Text(title,
                textAlign: TextAlign.center, style: F.t(21, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: F.t(15, color: F.ink2, height: 1.5)),
            const SizedBox(height: 18),
            const Divider(height: 1, color: F.line),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, false),
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: F.bg, borderRadius: BorderRadius.circular(14)),
                    child: Text(cancel, style: F.t(16, weight: FontWeight.w600, color: F.ink2)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, true),
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: F.blue, borderRadius: BorderRadius.circular(14)),
                    child: Text(ok,
                        style: F.t(16, weight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}
