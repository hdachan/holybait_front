import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/widgets/n2.dart';
import '../../../data/models/adventure_model.dart';
import '../../adventure/provider/adventure_provider.dart';
import 'reroll_flow.dart';

/// 캐릭터 세부 스탯 (시안 N2 CharStatSheetB2, 2026-12-08)
/// 캐릭터 화면 능력치 띠를 누르면 아래에서 올라옴.
/// 능력치마다: 지금 값 · 시작보다 +얼마 · 레벨업 운(오를 수 있는 양 중 위치)
Future<void> showStatDetailSheet(BuildContext context, CharacterStatModel stat) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x732B1A10),
    builder: (_) => _StatDetailSheet(initial: stat),
  );
}

class _StatDetailSheet extends StatelessWidget {
  final CharacterStatModel initial;
  const _StatDetailSheet({required this.initial});

  @override
  Widget build(BuildContext context) {
    // 다시 돌리면 바뀐 값이 바로 보이게 목록에서 다시 찾음
    final stat = context.watch<AdventureProvider>().myCharacters.firstWhere(
        (c) => c.statId == initial.statId,
        orElse: () => initial);
    final g = stat.growth;
    final info = stat.hasGrowthInfo;
    final bottom = MediaQuery.of(context).viewPadding.bottom;

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + bottom),
      decoration: const BoxDecoration(
        color: Color(0xFFFDF4E4),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: N2.line)),
        boxShadow: [
          BoxShadow(
              color: Color(0x2E2B1A10), offset: Offset(0, -4), blurRadius: 16),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                  color: const Color(0xFFCDB89A),
                  borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 12),
            _header(context, stat),
            const SizedBox(height: 12),
            _StatCard(
              icon: 'assets/images/n2/icon_sword.png',
              name: '공격',
              value: stat.atk,
              level: stat.level,
              base: stat.baseAtk,
              growthMin: info ? g![0] : null,
              growthMax: info ? g![1] : null,
              gains: [for (final e in stat.gains) e[1]],
              onReroll: () => startReroll(context, stat, RerollStat.atk),
            ),
            const SizedBox(height: 10),
            _StatCard(
              icon: 'assets/images/n2/icon_leaf_medal.png',
              name: '방어',
              value: stat.def,
              level: stat.level,
              base: stat.baseDef,
              growthMin: info ? g![2] : null,
              growthMax: info ? g![3] : null,
              gains: [for (final e in stat.gains) e[2]],
              onReroll: () => startReroll(context, stat, RerollStat.def),
            ),
            const SizedBox(height: 10),
            _StatCard(
              icon: 'assets/images/n2/heart.png',
              name: '체력',
              value: stat.maxHp,
              level: stat.level,
              base: stat.baseHp,
              growthMin: info ? g![4] : null,
              growthMax: info ? g![5] : null,
              gains: [for (final e in stat.gains) e[3]],
              onReroll: () => startReroll(context, stat, RerollStat.hp),
            ),
            const SizedBox(height: 10),
            _doubleAttack(stat),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, CharacterStatModel stat) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(stat.characterName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: N2.ink)),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, 0.6],
                        colors: [Color(0xFF6E9A3A), Color(0xFF49711D)],
                      ),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: N2.line),
                    ),
                    child: Text('Lv ${stat.level}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFFF6E8))),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A3020),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: N2.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: stat.expProgress,
                        heightFactor: 1,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0, 0.6],
                              colors: [Color(0xFF9BD25C), Color(0xFF6FAF3A)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                      stat.maxLevel != null && stat.level >= stat.maxLevel!
                          ? 'MAX'
                          : '${stat.exp} / ${stat.requiredExp}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: N2.inkSub)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        N2IconButton(
          onTap: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, color: N2.line, size: 20),
        ),
      ],
    );
  }

  Widget _doubleAttack(CharacterStatModel stat) {
    final c = stat.doubleAttackChance;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EC),
        borderRadius: BorderRadius.circular(16),
      ),
      foregroundDecoration: _DashedBorder(),
      child: Row(
        children: [
          Image.asset('assets/images/n2/icon_battle_swords.png',
              width: 32, height: 32, fit: BoxFit.contain),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('더블어택 확률',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700, color: N2.ink)),
                SizedBox(height: 1),
                Text('공격할 때 한 번 더 때릴 확률',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w500, color: N2.inkSub)),
              ],
            ),
          ),
          Text(c == null ? '-' : '${(c * 100).round()}%',
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: N2.ink)),
        ],
      ),
    );
  }
}

/// 능력치 카드 하나 (2026-12-08 사용자 요청으로 쉽게 바꿈)
/// ① 지금 값 + 시작보다 +얼마
/// ② 레벨업 운: 레벨업으로 오를 수 있는 양(최저~최고) 중 내가 오른 양의 위치 (막대 + ● + 한 줄 설명)
class _StatCard extends StatelessWidget {
  final String icon;
  final String name;
  final int value;
  final int level;
  final int? base;
  final int? growthMin;
  final int? growthMax;
  final List<int> gains; // 레벨업마다 오른 양
  final VoidCallback onReroll;

  const _StatCard({
    required this.icon,
    required this.name,
    required this.value,
    required this.level,
    this.base,
    this.growthMin,
    this.growthMax,
    this.gains = const [],
    required this.onReroll,
  });

  @override
  Widget build(BuildContext context) {
    final hasInfo =
        base != null && growthMin != null && growthMax != null;
    final gain = base == null ? null : value - base!;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: N2.box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ① 이름 · 지금 값 · +얼마
          Row(
            children: [
              Image.asset(icon, width: 30, height: 30, fit: BoxFit.contain),
              const SizedBox(width: 8),
              Expanded(
                child: Text(name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: N2.ink)),
              ),
              Text('$value',
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: N2.ink)),
              if (gain != null) ...[
                const SizedBox(width: 8),
                _chip(gain >= 0 ? '+$gain' : '$gain', const Color(0xFFE3EFCF),
                    N2.green, const Color(0xFF3E6317)),
              ],
            ],
          ),
          if (hasInfo) ...[
            const SizedBox(height: 10),
            _luck(),
          ],
          if (gains.isNotEmpty) ...[
            const SizedBox(height: 10),
            _gainRow(),
          ],
        ],
      ),
    );
  }

  // ③ 레벨업마다 오른 양 + 다시 돌리기 (제일 낮은 칸이 빨간색 = 다시 돌릴 칸)
  Widget _gainRow() {
    final low = gains.reduce((a, b) => a < b ? a : b);
    final done = low >= growthMax!;
    final lowIndex = gains.indexOf(low);
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < gains.length; i++)
                Container(
                  constraints: const BoxConstraints(minWidth: 26),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: !done && i == lowIndex
                        ? const Color(0xFFF7DDD8)
                        : gains[i] >= growthMax!
                            ? const Color(0xFFE3EFCF)
                            : const Color(0xFFF3E6D3),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                        color: !done && i == lowIndex
                            ? const Color(0xFFA8392E)
                            : const Color(0x335A3A20)),
                  ),
                  child: Text('+${gains[i]}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: N2.ink)),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (done)
          const Text('모두 최고!',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: N2.green))
        else
          SizedBox(
            width: 104,
            child: N2Button(
                label: '다시 돌리기', height: 36, kind: N2ButtonKind.orange, onPressed: onReroll,
                child: const Text('다시 돌리기',
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: N2.ink))),
          ),
      ],
    );
  }

  // ② 레벨업 운
  Widget _luck() {
    final ups = level - 1; // 레벨업 횟수
    if (ups <= 0) {
      return Text('아직 레벨업 전이에요. 레벨업할 때마다 +$growthMin~$growthMax씩 올라요',
          style: _small);
    }
    // 시작값은 빼고 "레벨업으로 오른 양"만 비교 (사용자 요청: 위 +얼마와 같은 숫자로)
    final gain = value - base!;
    final low = ups * growthMin!;
    final high = ups * growthMax!;
    final p = high == low ? 1.0 : ((gain - low) / (high - low)).clamp(0.0, 1.0);
    final (label, bg, fg) = _luckLabel(p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('레벨업 운', style: _title),
            const SizedBox(width: 8),
            _chip(label, bg, fg, fg),
          ],
        ),
        const SizedBox(height: 8),
        // 최저 ━━━●━━ 최고
        SizedBox(
          height: 22,
          child: LayoutBuilder(builder: (_, c) {
            final x = c.maxWidth * p;
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFEAD9BD),
                      Color(0xFFF8C27C),
                      Color(0xFF9BD25C),
                    ]),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: N2.line),
                  ),
                ),
                Positioned(
                  left: (x - 11).clamp(0.0, c.maxWidth - 22),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: N2.line, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 1)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('최저 +$low', style: _small),
            Text('최고 +$high', style: _small),
          ],
        ),
      ],
    );
  }

  // 운 점수 → 한 줄 말 (가운데 50%가 평균)
  static (String, Color, Color) _luckLabel(double p) {
    if (p >= 0.8) return ('아주 잘 올랐어요', const Color(0xFFE3EFCF), const Color(0xFF3E6317));
    if (p >= 0.5) return ('평균보다 좋아요', const Color(0xFFFFF0D6), const Color(0xFFB5701F));
    if (p >= 0.2) return ('평균보다 조금 아쉬워요', const Color(0xFFF3E6D3), N2.inkSub);
    return ('아쉽게 올랐어요', const Color(0xFFF7DDD8), const Color(0xFFA8392E));
  }

  static Widget _chip(String text, Color bg, Color border, Color fg) => Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: border),
        ),
        child: Text(text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );

  static const _title =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: N2.ink);
  static const _small =
      TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: N2.inkSub);
}

/// 점선 테두리 (더블어택 칸)
class _DashedBorder extends Decoration {
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DashedPainter();
}

class _DashedPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size!;
    final rrect = RRect.fromRectAndRadius(
        (offset & size).deflate(0.5), const Radius.circular(16));
    final paint = Paint()
      ..color = N2.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()..addRRect(rrect);
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }
}
