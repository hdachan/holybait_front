import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/planet_model.dart';
import '../../adventure/provider/adventure_provider.dart';
import '../../adventure/screens/battle_screen.dart';
import '../../adventure/widgets/pending_battle_dialog.dart';
import '../../currency/provider/currency_provider.dart';
import '../provider/planet_provider.dart';
import '../../../core/widgets/press_bounce.dart';

class PlanetDetailScreen extends StatefulWidget {
  final PlanetModel planet;
  const PlanetDetailScreen({super.key, required this.planet});

  @override
  State<PlanetDetailScreen> createState() => _PlanetDetailScreenState();
}

class _PlanetDetailScreenState extends State<PlanetDetailScreen> {
  // 아직 안 깬 첫 스테이지부터 보여 줌 (다 깼으면 마지막)
  late int _currentPage = _firstPage();
  late final PageController _pageController = PageController(initialPage: _currentPage);

  int _firstPage() {
    final stages = widget.planet.stages;
    final i = stages.indexWhere((s) => s.unlocked && !s.cleared);
    return i >= 0 ? i : (stages.isEmpty ? 0 : stages.length - 1);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AdventureProvider>().loadStages();
      // 끝내지 않은 배틀이 있으면 이어서 하기 / 포기 팝업
      if (mounted) await checkPendingBattleAndPrompt(context);
      // 이어서 이겼으면 새로 열린 스테이지 반영
      if (mounted) context.read<PlanetProvider>().loadPlanets(silent: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdventureProvider>();
    final currency = context.watch<CurrencyProvider>();
    final characterLevel = provider.activeCharacter?.level ?? 1;
    // 배틀을 마치면 목록을 다시 불러오므로 항상 최신 행성을 씀
    final planet = context.watch<PlanetProvider>().planets.firstWhere(
        (p) => p.id == widget.planet.id,
        orElse: () => widget.planet);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF160d1f),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(widget.planet.name,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white)),
        centerTitle: true,
      ),
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      body: provider.isLoading
          ? const Center(
          child: CircularProgressIndicator(color: Color(0xFFF4A259)))
          : planet.stages.isEmpty
          ? const Center(
          child: Text('탐험 구역이 없습니다.',
              style: TextStyle(color: Colors.white54)))
          : Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            physics: const PageScrollPhysics(),
            itemCount: planet.stages.length,
            onPageChanged: (i) =>
                setState(() => _currentPage = i),
            itemBuilder: (_, i) {
              final stage = planet.stages[i];
              return _StagePage(
                stage: stage,
                characterLevel: characterLevel,
                canAfford: currency.shoeCoin >= stage.shoeCoinCost,
                onTap: () => _onStageTap(stage, currency),
              );
            },
          ),
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(planet.stages.length, (i) {
                final isActive = i == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isActive ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFF4A259)
                        : Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  void _onStageTap(PlanetStageModel stage, CurrencyProvider currency) async {
    if (currency.shoeCoin < stage.shoeCoinCost) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('신발코인이 부족합니다. (보유: ${currency.shoeCoin}개)'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ));
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1225),
        title: Text(stage.name,
            style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stage.description,
                style: const TextStyle(color: Colors.white70)),
            if (stage.expReward > 0) ...[
              const SizedBox(height: 12),
              const Text('이기면', style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                  '✨ 경험치 ${stage.expReward}   💰 골드 ${stage.goldReward}   🌿 재료 ${stage.materialReward}',
                  style: const TextStyle(color: Colors.white)),
            ],
            const SizedBox(height: 12),
            Row(children: [
              const Text('👟 신발코인 ',
                  style: TextStyle(color: Colors.white70)),
              Text('${stage.shoeCoinCost}개',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFF4A259))),
              const Text(' 소모',
                  style: TextStyle(color: Colors.white70)),
            ]),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('취소',
                style:
                TextStyle(color: Colors.white.withOpacity(0.5))),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF4A259),
                foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('탐험하기'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final provider = context.read<AdventureProvider>();
    final result = await provider.startBattle(stage.id);

    if (result == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(provider.error ?? '탐험 시작에 실패했습니다.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
        // 끝내지 않은 배틀 때문에 막혔을 수 있음 (시작 응답만 못 받은 경우 포함)
        await checkPendingBattleAndPrompt(context);
      }
      return;
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BattleScreen(battle: result)),
      ).then((_) {
        provider.loadStages();
        if (!mounted) return;
        context.read<CurrencyProvider>().load();
        context.read<PlanetProvider>().loadPlanets(silent: true);
      });
    }
  }
}

// ── 구역 페이지 ──
class _StagePage extends StatelessWidget {
  final PlanetStageModel stage;
  final int characterLevel;
  final bool canAfford;
  final VoidCallback onTap;

  const _StagePage({
    required this.stage,
    required this.characterLevel,
    required this.canAfford,
    required this.onTap,
  });

  bool get isLocked => !stage.unlocked;

  // 권장 레벨보다 낮아도 들어갈 수 있음 (표시만)
  bool get _isLowLevel => characterLevel < stage.maxLevel;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 배경 이미지
        Image.asset(
          'assets/images/adventure/${stage.imageKey}.png',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFF0D0A1A),
            // 배경 그림이 아직 없는 스테이지: 이름을 적은 네모 박스 (임시)
            child: Center(
              child: Container(
                width: 220,
                height: 160,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white24, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text('${stage.label}\n(배경 준비 중)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white38, fontSize: 18, height: 1.5)),
              ),
            ),
          ),
        ),

        // 딤드 그라디언트
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.2),
                Colors.black.withOpacity(0.75),
              ],
            ),
          ),
        ),

        // 잠금 오버레이
        if (isLocked) Container(color: Colors.black.withOpacity(0.5)),

        // 하단 콘텐츠
        Positioned(
          left: 24,
          right: 24,
          bottom: 80,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // 왼쪽: 설명
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF7910).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: const Color(0xFFEF7910).withOpacity(0.5)),
                      ),
                      child: Text(
                          stage.cleared ? '${stage.label}  ✓ 깸' : stage.label,
                          style: const TextStyle(
                              color: Color(0xFFEF7910),
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isLocked ? '????' : (stage.monsterName ?? stage.name),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isLocked ? '앞 스테이지를 이기면 열려요' : stage.description,
                      style: TextStyle(
                          color: isLocked
                              ? Colors.redAccent.withOpacity(0.8)
                              : Colors.white.withOpacity(0.7),
                          fontSize: 13,
                          height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                              '권장 Lv.${stage.maxLevel}',
                              style: TextStyle(
                                  color: _isLowLevel && !isLocked
                                      ? const Color(0xFFFF9B8A)
                                      : Colors.white.withValues(alpha: 0.6),
                                  fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Text('👟',
                                  style: TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text('${stage.shoeCoinCost}',
                                  style: TextStyle(
                                      color: canAfford
                                          ? const Color(0xFFF4A259)
                                          : Colors.red,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 16),

              // 오른쪽: 버튼
              if (!isLocked)
                PressBounce(style: PressStyles.wood, child: GestureDetector(
                  onTap: onTap,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/images/ui/select_ui.svg',
                        width: 110,
                        height: 42,
                      ),
                      const Text('탐험하기',
                          style: TextStyle(
                              color: Color(0xFF3E2723),
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                    ],
                  ),
                ))
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(12),
                    border:
                    Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: const Icon(Icons.lock,
                      color: Colors.white38, size: 24),
                ),
            ],
          ),
        ),
      ],
    );
  }
}