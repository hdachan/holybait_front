import 'package:flutter/material.dart';
import '../../../core/widgets/n2.dart';

/// 키·몸무게를 처음 저장할 때 받는 선택 동의 (2026-12-14, 개인정보 처리방침 2항 (2))
/// 동의 = true / 안 할래요 = false / 바깥을 누르거나 뒤로가기 = null
/// 문구를 바꾸면 노션 처리방침도 같이 맞추기
Future<bool?> showBodyConsentDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: N2.creamLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('[선택] 키·몸무게 수집 동의',
          style:
              TextStyle(color: N2.ink, fontSize: 18, fontWeight: FontWeight.w700)),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Line('모으는 정보', '키, 몸무게'),
            _Line('쓰는 곳', '운동 맞춤 정보 제공'),
            _Line('보관 기간', '직접 지우거나 탈퇴할 때까지'),
            SizedBox(height: 4),
            Text('동의하지 않아도 앱을 그대로 쓸 수 있어요. 저장한 뒤에는 기억 탭에서 언제든 지울 수 있어요.',
                style: TextStyle(fontSize: 13, height: 1.45, color: N2.inkSub)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('안 할래요', style: TextStyle(color: N2.inkSub)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: N2.orange, foregroundColor: N2.ink),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('동의하고 저장'),
        ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  final String name;
  final String value;
  const _Line(this.name, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 84,
          child: Text(name, style: const TextStyle(fontSize: 14, color: N2.inkSub)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: N2.ink)),
        ),
      ]),
    );
  }
}
