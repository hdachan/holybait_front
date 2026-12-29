/// 홀리 기억 탭 설정 (서버 /holly/settings, 계정별)
class HollySettings {
  static const basisPlate = 'PLATE'; // 한쪽 원판
  static const basisTotal = 'TOTAL'; // 바벨 포함

  final bool dropsetHidden;
  final String? weightBasis; // null = 안 정함
  final double? heightCm;
  final double? weightKg;
  final bool bodyConsented; // 키·몸무게 수집(선택)에 동의했는지
  final bool allInOne; // 루틴 운동을 한 화면에서 탭으로 넘기며 기록 (2026-12-28)

  const HollySettings({
    this.dropsetHidden = false,
    this.weightBasis,
    this.heightCm,
    this.weightKg,
    this.bodyConsented = false,
    this.allInOne = false,
  });

  factory HollySettings.fromJson(Map<String, dynamic> json) => HollySettings(
        dropsetHidden: json['dropsetHidden'] ?? false,
        weightBasis: json['weightBasis'],
        heightCm: (json['heightCm'] as num?)?.toDouble(),
        weightKg: (json['weightKg'] as num?)?.toDouble(),
        bodyConsented: json['bodyConsented'] ?? false,
        allInOne: json['allInOne'] ?? false,
      );
}

/// 누르면 message를 내가 말한 것처럼 보내는 버튼
class HollyChoice {
  final String label;
  final String message;
  const HollyChoice({required this.label, required this.message});
}

/// 확인 카드. 확인을 눌러야 changes가 서버에 저장됨
class HollyCard {
  final String title;
  final List<String> lines;
  final String note;
  final String confirmLabel;
  final String doneMessage;
  final Map<String, dynamic> changes;

  const HollyCard({
    required this.title,
    required this.lines,
    required this.note,
    required this.confirmLabel,
    required this.doneMessage,
    required this.changes,
  });

  factory HollyCard.fromJson(Map<String, dynamic> json) => HollyCard(
        title: json['title'] ?? '',
        lines: List<String>.from(json['lines'] ?? const []),
        note: json['note'] ?? '',
        confirmLabel: json['confirmLabel'] ?? '확인',
        doneMessage: json['doneMessage'] ?? '바꿨어요.',
        changes: Map<String, dynamic>.from(json['changes'] ?? const {}),
      );
}

class HollyReply {
  final String reply;
  final HollyCard? card;
  final List<HollyChoice> choices;
  const HollyReply({required this.reply, this.card, this.choices = const []});

  factory HollyReply.fromJson(Map<String, dynamic> json) => HollyReply(
        reply: json['reply'] ?? '',
        card: json['card'] == null ? null : HollyCard.fromJson(json['card']),
        choices: [
          for (final c in (json['choices'] as List? ?? const []))
            HollyChoice(label: c['label'] ?? '', message: c['message'] ?? ''),
        ],
      );
}
