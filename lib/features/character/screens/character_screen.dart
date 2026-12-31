import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../currency/provider/currency_provider.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../../../data/models/adventure_model.dart';
import '../../../core/network/api_client.dart';
import '../../shop/screens/shop_screen.dart';
import '../../bag/screens/bag_screen.dart';
import '../../quest/screens/quest_sheet.dart';
import '../../quest/provider/quest_provider.dart';
import '../../../core/widgets/press_bounce.dart';
import '../../../core/widgets/n2.dart';
import '../widgets/evolve_sheet.dart';
import '../widgets/stat_detail_sheet.dart';
import '../../../core/widgets/max_width.dart';

/// 캐릭터 (2026-12-06 시안 N2)
/// 레벨 깃발 + 경험치 막대 / 왼쪽 상점, 오른쪽 가방·퀘스트 / 캐릭터(누르면 통통 + 하트) /
/// 착용하기 / 능력치 천 띠 / 슬롯
class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

/// 캐릭터 그림. 홀리(미어캣)는 시안 N2 그림 (사용자 결정 2026-12-06)
String characterImagePath(String? key) {
  switch (key) {
    case 'char_holy':
      return 'assets/images/n2/meerkat_idle.png';
    case 'char_smart': // 나본
      return 'assets/images/characters/smart/smart.webp';
    case 'char_builder': // 차바르
      return 'assets/images/characters/builder/builder.webp';
    case 'char_manly': // 기보르 (전 테토남)
      return 'assets/images/characters/manly/manly.webp';
    default:
      return 'assets/images/characters/$key.png'; // 그림이 아직 없으면 화면에서 이름 박스로 보임
  }
}

/// 캐릭터 그림. 파일이 없으면 이름을 적은 네모 박스 (임시)
class CharacterImage extends StatelessWidget {
  final String? imageKey;
  final String name;
  final double? width;
  final double? height;
  const CharacterImage(
      {super.key, required this.imageKey, required this.name, this.width, this.height});

  @override
  Widget build(BuildContext context) => Image.asset(
        characterImagePath(imageKey),
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          width: width ?? (height == null ? null : height! * 0.75),
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF3E6D3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: N2.line),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name.replaceAll(' ', '\n'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: N2.inkSub)),
          ),
        ),
      );
}

class _CharacterScreenState extends State<CharacterScreen> {
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      context.read<CurrencyProvider>().load();
      context.read<QuestProvider>().refreshAllBadges();
      await context.read<AdventureProvider>().loadStages();
      if (!mounted) return;
      final characters = context.read<AdventureProvider>().myCharacters;
      final activeIndex = characters.indexWhere((c) => c.isActive);
      if (activeIndex >= 0) {
        setState(() => _currentPage = activeIndex);
      }
    });
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? N2.red : N2.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _onDeleteCharacter(CharacterStatModel stat) async {
    final adventure = context.read<AdventureProvider>();
    if (adventure.myCharacters.length <= 1) {
      _snack('마지막 캐릭터는 삭제할 수 없습니다.', error: true);
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: const Text('캐릭터 삭제',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        content: Text(
            '${stat.characterName}을(를) 삭제하시겠습니까?\n삭제한 캐릭터는 복구할 수 없습니다.',
            style: const TextStyle(color: N2.inkSub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소', style: TextStyle(color: N2.inkSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제', style: TextStyle(color: N2.red)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await ApiClient.dio.delete('/adventures/character/${stat.statId}');
      await adventure.loadStages();
      setState(() => _currentPage = 0);
      if (mounted) _snack('캐릭터가 삭제되었습니다.');
    } catch (_) {
      if (mounted) _snack('캐릭터 삭제에 실패했습니다.', error: true);
    }
  }

  Future<void> _onSelectCharacter(int statId) async {
    final adventure = context.read<AdventureProvider>();
    if (adventure.activeCharacter?.statId == statId) return;
    final ok = await adventure.selectCharacter(statId);
    if (mounted) {
      _snack(ok ? '캐릭터가 변경되었습니다.' : '캐릭터 변경에 실패했습니다. 잠시 후 다시 시도해주세요.',
          error: !ok);
    }
  }

  // 세부 스탯 (다시 돌리기로 캐릭터 수가 줄면 보던 캐릭터의 자리를 다시 찾음)
  Future<void> _openStats(CharacterStatModel stat) async {
    await showStatDetailSheet(context, stat);
    if (!mounted) return;
    final i = context
        .read<AdventureProvider>()
        .myCharacters
        .indexWhere((c) => c.statId == stat.statId);
    if (i >= 0 && i != _currentPage) setState(() => _currentPage = i);
  }

  void _openShop() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()))
        .then((_) {
      if (!mounted) return;
      context.read<CurrencyProvider>().load();
      context.read<AdventureProvider>().loadStages();
    });
  }

  @override
  Widget build(BuildContext context) {
    final adventure = context.watch<AdventureProvider>();
    final characters = adventure.myCharacters;
    final currentStat = characters.isNotEmpty && _currentPage < characters.length
        ? characters[_currentPage]
        : null;
    final hasQuest = context.watch<QuestProvider>().hasClaimable;

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: N2.radialBg),
      child: MaxSafeArea(
        bottom: false,
        child: Column(
          children: [
            const N2Header(title: '캐릭터'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: adventure.isLoading && characters.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: N2.ink))
                    : currentStat == null
                        ? _buildError(adventure)
                        : Column(
                            children: [
                              const SizedBox(height: 8),
                              _LevelBar(stat: currentStat),
                              const SizedBox(height: 16),
                              // 캐릭터 무대
                              Expanded(
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Flexible(
                                            child: _TapCharacter(
                                              key: ValueKey(currentStat.statId),
                                              stat: currentStat,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              _EquipButton(
                                                stat: currentStat,
                                                onTap: () => _onSelectCharacter(
                                                    currentStat.statId),
                                              ),
                                              if (!currentStat.isEvolved) ...[
                                                const SizedBox(width: 10),
                                                _EvolveButton(
                                                    onTap: () => showEvolveSheet(
                                                        context, currentStat)),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    // 왼쪽: 상점 (+ 착용 중이 아닌 캐릭터는 삭제)
                                    Positioned(
                                      left: 0,
                                      top: 10,
                                      child: Column(
                                        children: [
                                          _SideButton(
                                              svg: N2.cartSvg, onTap: _openShop),
                                          if (!currentStat.isActive) ...[
                                            const SizedBox(height: 12),
                                            _SideButton(
                                              icon: Icons.delete_outline_rounded,
                                              onTap: () =>
                                                  _onDeleteCharacter(currentStat),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    // 오른쪽: 가방, 퀘스트
                                    Positioned(
                                      right: 0,
                                      top: 10,
                                      child: Column(
                                        children: [
                                          _SideButton(
                                            svg: N2.bagSvg,
                                            onTap: () => Navigator.of(context).push(
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        const BagScreen())),
                                          ),
                                          const SizedBox(height: 12),
                                          _SideButton(
                                            svg: N2.questSvg,
                                            badge: hasQuest,
                                            onTap: () => showQuestSheet(context),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              _StatsStrip(
                                  stat: currentStat,
                                  onTap: () => _openStats(currentStat)),
                              const SizedBox(height: 12),
                              _Slots(
                                characters: characters,
                                currentIndex: _currentPage,
                                onTap: (i) => setState(() => _currentPage = i),
                              ),
                            ],
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(AdventureProvider adventure) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: N2.inkSub, size: 40),
          const SizedBox(height: 12),
          const Text('캐릭터 정보를 불러올 수 없습니다.',
              style: TextStyle(color: N2.inkSub)),
          TextButton.icon(
            onPressed: () => adventure.loadStages(),
            icon: const Icon(Icons.refresh, color: N2.ink),
            label: const Text('다시 시도', style: TextStyle(color: N2.ink)),
          ),
        ],
      ),
    );
  }
}

// ── 경험치 채움: 값이 바뀌면 0.6초 동안 늘어나고, 2.8초마다 빛이 지나감 ──
class _ExpFill extends StatefulWidget {
  final double progress;
  const _ExpFill({required this.progress});

  @override
  State<_ExpFill> createState() => _ExpFillState();
}

class _ExpFillState extends State<_ExpFill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800))
    ..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final p = widget.progress.clamp(0.0, 1.0);
    return Stack(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: p),
          duration: Duration(milliseconds: reduce ? 0 : 600),
          curve: const Cubic(.3, .7, .3, 1),
          builder: (context, v, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              heightFactor: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xFF9BD25C),
                              Color(0xFF6FAF3A),
                              Color(0xFF5F8A30)
                            ],
                            stops: [0, 0.5, 1],
                          ),
                        ),
                      ),
                    ),
                    // 위쪽 밝은 줄
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 2,
                      child: Container(color: const Color(0x73FFFFFF)),
                    ),
                    if (!reduce) _shineLayer(),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 막대 안쪽 위 그림자
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 5,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(6)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.22),
                    Colors.transparent
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 빛: 채움 폭의 30% 크기, 왼쪽 -35% → 115% (앞 60% 동안), 나머지는 쉼
  Widget _shineLayer() {
    return Positioned.fill(
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return AnimatedBuilder(
          animation: _shine,
          builder: (context, _) {
            final t = (_shine.value / 0.6).clamp(0.0, 1.0);
            final e = Curves.easeInOut.transform(t);
            final left = w * (-0.35 + 1.5 * e);
            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: w * 0.3,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.skewX(-0.35),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0x00FFFFFF),
                            Color(0xBFFFFFFF),
                            Color(0x00FFFFFF)
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      }),
    );
  }
}

// ── 레벨: 초록 깃발 + 경험치 막대 (누르면 숫자) ──
class _LevelBar extends StatelessWidget {
  final CharacterStatModel stat;
  const _LevelBar({required this.stat});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.fromLTRB(78, 0, 14, 0),
              alignment: Alignment.center,
              decoration: N2.box(
                radius: 10,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF0C88E), Color(0xFFE2B073), Color(0xFFD7A263)],
                  stops: [0, 0.55, 1],
                ),
              ),
              child: Tooltip(
                message: '${stat.exp} / ${stat.requiredExp}',
                triggerMode: TooltipTriggerMode.tap,
                child: Container(
                  height: 24,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A3020),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: N2.line, width: 0.75),
                  ),
                  child: _ExpFill(progress: stat.expProgress),
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            top: -1,
            child: SizedBox(
              width: 58,
              height: 62,
              child: Stack(
                children: [
                  SvgFlag.flag,
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 5,
                    height: 44,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('LV',
                            style: TextStyle(
                                fontSize: 9,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: Color(0xFFFFF6E8))),
                        const SizedBox(height: 1),
                        Text('${stat.level}',
                            style: const TextStyle(
                                fontSize: 20,
                                height: 1,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFFF6E8))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SvgFlag {
  static final flag = N2.svg(N2.levelFlagSvg, 58);
}

// ── 48×48 크림 버튼 (상점·가방·퀘스트) ──
class _SideButton extends StatelessWidget {
  final String? svg;
  final IconData? icon;
  final bool badge;
  final VoidCallback onTap;
  const _SideButton({this.svg, this.icon, this.badge = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressBounce(
      style: PressStyles.round,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: N2.box(radius: 14),
              child: svg != null
                  ? N2.svg(svg!, 22)
                  : Icon(icon, size: 22, color: N2.line),
            ),
            if (badge)
              Positioned(
                top: -6,
                right: -6,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: N2.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: N2.line, width: 1),
                  ),
                  child: const Text('!',
                      style: TextStyle(
                          fontSize: 10,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          color: Colors.white)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── 캐릭터: 누르면 통통 튀고 하트가 뜸 (시안 HTML 동작) ──
class _TapCharacter extends StatefulWidget {
  final CharacterStatModel stat;
  const _TapCharacter({super.key, required this.stat});

  @override
  State<_TapCharacter> createState() => _TapCharacterState();
}

class _TapCharacterState extends State<_TapCharacter>
    with TickerProviderStateMixin {
  late final AnimationController _boing = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500));
  late final AnimationController _heart = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  // 숨쉬기 (살짝 위아래)
  late final AnimationController _breath = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat(reverse: true);

  // 눌렸다(0.88) → 늘어나며 튀어오름(1.08) → 제자리
  static final _squash = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.88), weight: 20),
    TweenSequenceItem(tween: Tween(begin: 0.88, end: 1.08), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 50),
  ]);
  static final _jump = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 20),
    TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -24.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30),
    TweenSequenceItem(
        tween: Tween(begin: -24.0, end: 0.0).chain(CurveTween(curve: Curves.bounceOut)),
        weight: 50),
  ]);

  @override
  void dispose() {
    _boing.dispose();
    _heart.dispose();
    _breath.dispose();
    super.dispose();
  }

  void _tap() {
    _boing.forward(from: 0);
    _heart.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _tap,
      child: LayoutBuilder(builder: (context, c) {
        final h = c.maxHeight.isFinite ? c.maxHeight.clamp(80.0, 192.0) : 192.0;
        return SizedBox(
          height: h + 6,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // 발밑 그림자
              Positioned(
                bottom: 0,
                child: Container(
                  width: 120,
                  height: 18,
                  decoration: BoxDecoration(
                    color: N2.line.withOpacity(0.18),
                    borderRadius: const BorderRadius.all(Radius.elliptical(60, 9)),
                  ),
                ),
              ),
              Positioned(
                bottom: 5,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_boing, _breath]),
                  builder: (_, child) {
                    final t = _boing.value;
                    final squash = _squash.transform(t);
                    final jump = _jump.transform(t);
                    final breathe = 1 + 0.025 * _breath.value;
                    return Transform.translate(
                      offset: Offset(0, jump),
                      child: Transform.scale(
                        alignment: Alignment.bottomCenter,
                        scaleX: 2 - squash,
                        scaleY: squash * breathe,
                        child: child,
                      ),
                    );
                  },
                  child: CharacterImage(
                    imageKey: widget.stat.imageKey,
                    name: widget.stat.characterName,
                    height: h,
                  ),
                ),
              ),
              // 하트
              AnimatedBuilder(
                animation: _heart,
                builder: (_, __) {
                  final v = _heart.value;
                  if (v == 0 || v == 1) return const SizedBox.shrink();
                  return Positioned(
                    bottom: h * 0.75 + 40 * v,
                    right: 0,
                    left: 70,
                    child: Opacity(
                      opacity: (1 - v).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.6 + 0.6 * Curves.easeOut.transform(v.clamp(0, 0.4) / 0.4),
                        child: N2.svg(
                            '<svg viewBox="0 0 24 24"><path d="M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.5-7 10-7 10z" fill="#E5484D" stroke="#5A3A20" stroke-width="1.5" stroke-linejoin="round"/></svg>',
                            30),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ── 착용하기 (진한 버튼) ──
class _EquipButton extends StatelessWidget {
  final CharacterStatModel stat;
  final VoidCallback onTap;
  const _EquipButton({required this.stat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final active = stat.isActive;
    final button = Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: N2.box(gradient: N2.darkGradient, radius: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          active
              ? const Icon(Icons.check_circle_outline_rounded,
                  size: 18, color: Color(0xFF9BD25C))
              : N2.svg(N2.compassLineSvg, 18),
          const SizedBox(width: 8),
          Text(active ? '착용 중' : '착용하기',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: active ? const Color(0xFF9BD25C) : N2.cream)),
        ],
      ),
    );
    if (active) return button;
    return PressBounce(
      style: PressStyles.wood,
      child: GestureDetector(onTap: onTap, child: button),
    );
  }
}

// ── 전직 (주황 버튼). 전직한 캐릭터에는 안 보임 ──
class _EvolveButton extends StatelessWidget {
  final VoidCallback onTap;
  const _EvolveButton({required this.onTap});

  @override
  Widget build(BuildContext context) => PressBounce(
        style: PressStyles.wood,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: N2.box(gradient: N2.orangeGradient, radius: 14),
            child: const Text('전직',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: N2.ink)),
          ),
        ),
      );
}

// ── 능력치: 햇빛에 바랜 천 띠 ──
class _StatsStrip extends StatelessWidget {
  final CharacterStatModel stat;
  final VoidCallback onTap;
  const _StatsStrip({required this.stat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // 누르면 세부 스탯 (시작보다 +얼마, 만렙까지 %). 손가락을 대면 꾹 눌림 (착용하기와 같은 '꾹 버튼')
    return PressBounce(
      style: PressStyles.wood,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Semantics(
          button: true,
          label: '세부 스탯 보기',
          child: _strip(),
        ),
      ),
    );
  }

  Widget _strip() {
    return SizedBox(
      height: 52,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF4E8CF), Color(0xFFEADBBC)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: N2.line),
                boxShadow: const [
                  BoxShadow(color: Color(0x4D5A3A20), offset: Offset(0, 2)),
                ],
              ),
              child: CustomPaint(painter: _DashedInner()),
            ),
          ),
          // 테이프 조각
          Positioned(
            top: -6,
            right: 14,
            child: Transform.rotate(
              angle: 0.12,
              child: Container(
                width: 30,
                height: 17,
                decoration: BoxDecoration(
                  color: const Color(0xFFB0A67D),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: N2.line.withOpacity(0.7)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 1)),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                _stat('assets/images/n2/heart.png', '체력', '${stat.hp}'),
                _stat('assets/images/n2/icon_sword.png', '공격력', '${stat.atk}'),
                _stat('assets/images/n2/icon_leaf_medal.png', '방어력', '${stat.def}'),
                _stat(
                    'assets/images/n2/icon_battle_swords.png',
                    '더블어택',
                    stat.doubleAttackChance == null
                        ? '-'
                        : '${(stat.doubleAttackChance! * 100).round()}%'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 예전엔 칸마다 이름 말풍선(Tooltip)이 떴는데, 이제 띠 전체를 누르면 세부 스탯이 뜸
  Widget _stat(String icon, String name, String value) => Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(icon,
                width: 26, height: 26, fit: BoxFit.contain, semanticLabel: name),
            const SizedBox(width: 6),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w900, color: N2.ink)),
          ],
        ),
      );
}

/// 안쪽 점선 테두리 (천 바느질 느낌)
class _DashedInner extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = N2.line.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(2.75), const Radius.circular(9));
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, (d + 4).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 점선 테두리 칸 (빈 슬롯)
class _DashedBox extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCDB892)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), const Radius.circular(12));
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── 슬롯 (한 줄에 5칸, 넘으면 옆으로 밀기) ──
class _Slots extends StatelessWidget {
  final List<CharacterStatModel> characters;
  final int currentIndex;
  final void Function(int) onTap;

  const _Slots({
    required this.characters,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final adventure = context.watch<AdventureProvider>();
    // 가진 슬롯 + 살 수 있는 칸 1개
    final displayCount =
        adventure.nextSlotCost >= 0 ? adventure.slotCount + 1 : adventure.slotCount;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: N2.chip,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(builder: (context, c) {
        const gap = 8.0;
        final w = (c.maxWidth - gap * 4) / 5;
        final h = w * 4 / 3;
        return SizedBox(
          height: h + 2,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: displayCount,
            separatorBuilder: (_, __) => const SizedBox(width: gap),
            itemBuilder: (context, i) {
              final hasChar = i < characters.length;
              if (!hasChar) {
                final purchasable = i == adventure.slotCount;
                return GestureDetector(
                  onTap: purchasable
                      ? () => _showExpandDialog(context, adventure)
                      : null,
                  child: CustomPaint(
                    painter: _DashedBox(),
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: purchasable
                          ? const Icon(Icons.add_rounded,
                              size: 22, color: N2.inkSub)
                          : null,
                    ),
                  ),
                );
              }
              final ch = characters[i];
              final selected = i == currentIndex;
              return PressBounce(
                style: PressStyles.card,
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: w,
                        height: h,
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        decoration: selected
                            ? N2.box(
                                gradient: N2.orangeGradient,
                                radius: 12,
                                border: N2.orange,
                                borderWidth: 2.5)
                            : N2.box(radius: 12),
                        // 상반신만: 칸보다 크게 그리고 위쪽에 맞춤 → 아래(다리)는 칸 밖으로 잘림 (사용자 요청 2026-12-28)
                        child: OverflowBox(
                          maxWidth: w * 1.12,
                          maxHeight: double.infinity,
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.only(top: h * 0.06),
                            child: CharacterImage(
                                imageKey: ch.imageKey,
                                name: ch.characterName,
                                width: w * 1.12),
                          ),
                        ),
                      ),
                      // 착용 중 표시
                      if (ch.isActive)
                        Positioned(
                          top: -5,
                          right: -5,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: N2.green,
                              shape: BoxShape.circle,
                              border: Border.all(color: N2.line),
                            ),
                            child: const Icon(Icons.check_rounded,
                                size: 12, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      }),
    );
  }

  void _showExpandDialog(BuildContext context, AdventureProvider adventure) {
    final currentSlot = adventure.slotCount;
    final cost = adventure.nextSlotCost;

    if (cost == -1) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('슬롯이 이미 최대입니다.')));
      return;
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: N2.creamLight,
        title: const Text('슬롯 확장',
            style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('슬롯을 ${currentSlot + 1}개로 확장합니다.',
                style: const TextStyle(color: N2.inkSub)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                N2.svg(N2.fruitSvg, 20),
                const Text(' 골드 ', style: TextStyle(color: N2.inkSub)),
                Text('${n2Comma(cost)}개',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: N2.ink)),
                const Text(' 소모', style: TextStyle(color: N2.inkSub)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: N2.inkSub)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: N2.orange, foregroundColor: N2.ink),
            onPressed: () async {
              Navigator.pop(context);
              final result = await adventure.expandSlot();
              if (!context.mounted) return;
              if (result != null) {
                context.read<CurrencyProvider>().load();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('슬롯이 ${result.slotCount}개로 확장되었습니다!'),
                  backgroundColor: N2.green,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                ));
              } else {
                final errMsg = adventure.error ?? '';
                final msg = errMsg.contains('골드') || errMsg.contains('403')
                    ? '골드가 부족합니다.\n모험을 통해 골드를 모아보세요!'
                    : errMsg.contains('최대')
                        ? '슬롯이 이미 최대입니다.'
                        : '슬롯 확장에 실패했습니다.';
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    backgroundColor: N2.creamLight,
                    title: const Text('슬롯 확장 실패',
                        style: TextStyle(color: N2.ink, fontWeight: FontWeight.w700)),
                    content: Text(msg, style: const TextStyle(color: N2.inkSub)),
                    actions: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: N2.orange, foregroundColor: N2.ink),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('확인'),
                      ),
                    ],
                  ),
                );
              }
            },
            child: const Text('구매'),
          ),
        ],
      ),
    );
  }
}
