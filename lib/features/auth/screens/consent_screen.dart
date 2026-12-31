import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../provider/auth_provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/widgets/n2.dart';
import '../../../core/constants/link_constants.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _ageAgreed = false; // 만 14세 이상 (처리방침 3항, 이용약관 제4조)
  bool _termsAgreed = false;
  bool _privacyAgreed = false;
  bool _marketingAgreed = false;
  bool _isSaving = false;

  bool get _canProceed => _ageAgreed && _termsAgreed && _privacyAgreed;
  bool get _allAgreed => _canProceed && _marketingAgreed;

  void _toggleAll(bool value) {
    setState(() {
      _ageAgreed = value;
      _termsAgreed = value;
      _privacyAgreed = value;
      _marketingAgreed = value;
    });
  }

  Future<void> _onConfirm() async {
    if (!_canProceed || _isSaving) return;
    setState(() => _isSaving = true);

    final auth = context.read<AuthProvider>();
    final success = await auth.completeConsent(marketingAgreed: _marketingAgreed);
    if (!mounted) return;

    if (success) {
      context.go('/home');
    } else {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(auth.errorMessage ?? '동의 처리에 실패했습니다.'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  // 시안 holyhabit_map_consent.zip consent (2026-12-30): 크림 배경, 로고, 전체 동의 카드 + 항목 카드
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.5, -0.6),
            radius: 1.3,
            colors: [Color(0xFFFFFDF8), Color(0xFFF8F1E6), Color(0xFFF0E5D3), Color(0xFFE3D3B8)],
            stops: [0, .4, .7, 1],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 36),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SvgPicture.asset('assets/images/ui/holyhabit_logo.svg', height: 50),
                        ),
                        const SizedBox(height: 22),
                        const Text('홀리해빗에\n오신 걸 환영해요!',
                            style: TextStyle(
                                fontSize: 27, height: 1.3, fontWeight: FontWeight.w900, letterSpacing: -.6, color: N2.ink)),
                        const SizedBox(height: 10),
                        const Text('시작하기 전에 약관을 확인해 주세요',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: N2.line)),
                        const SizedBox(height: 24),
                        // 전체 동의
                        GestureDetector(
                          onTap: () => _toggleAll(!_allAgreed),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBF3),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _allAgreed ? const Color(0xFFF3AC51) : N2.line,
                                  width: _allAgreed ? 2 : 1),
                              boxShadow: const [BoxShadow(color: Color(0x405A3A20), offset: Offset(0, 3))],
                            ),
                            child: Row(children: [
                              _CheckCircle(checked: _allAgreed, size: 28),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text('전체 동의하기',
                                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: N2.ink)),
                              ),
                              const Text('선택 항목 포함',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: N2.inkSub)),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBF3),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFE3D2B6)),
                          ),
                          child: Column(children: [
                            _ConsentRow(
                              required: true,
                              label: '만 14세 이상이에요',
                              checked: _ageAgreed,
                              onChanged: (v) => setState(() => _ageAgreed = v),
                            ),
                            const _Divider(),
                            _ConsentRow(
                              required: true,
                              label: '서비스 이용약관',
                              checked: _termsAgreed,
                              onChanged: (v) => setState(() => _termsAgreed = v),
                              onDetail: () => _openUrl(LinkConstants.terms),
                            ),
                            const _Divider(),
                            _ConsentRow(
                              required: true,
                              label: '개인정보 처리방침',
                              checked: _privacyAgreed,
                              onChanged: (v) => setState(() => _privacyAgreed = v),
                              onDetail: () => _openUrl(LinkConstants.privacyPolicy),
                            ),
                            const _Divider(),
                            _ConsentRow(
                              required: false,
                              label: '마케팅 정보 받기',
                              sub: '이벤트 소식',
                              checked: _marketingAgreed,
                              onChanged: (v) => setState(() => _marketingAgreed = v),
                              onDetail: () => _openUrl(LinkConstants.marketing),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                // 시작 버튼 (필수 3개 전에는 꺼짐)
                GestureDetector(
                  onTap: _canProceed && !_isSaving ? _onConfirm : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 56,
                    alignment: Alignment.center,
                    decoration: _canProceed
                        ? BoxDecoration(
                            gradient: N2.orangeGradient,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: N2.line),
                            boxShadow: const [BoxShadow(color: Color(0x595A3A20), offset: Offset(0, 2))],
                          )
                        : BoxDecoration(
                            color: const Color(0xFFE3D3B8),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFD2BE9C)),
                          ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: N2.ink))
                        : Text(_canProceed ? '동의하고 시작하기' : '필수 항목에 동의해 주세요',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: _canProceed ? N2.ink : const Color(0xFF9A7A5A))),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('링크를 열 수 없습니다.')),
        );
      }
    }
  }
}

// ── 동의 항목 줄 ──
class _ConsentRow extends StatelessWidget {
  final bool required;
  final String label;
  final String? sub;
  final bool checked;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onDetail; // 없으면 > 안 보임

  const _ConsentRow({
    required this.required,
    required this.label,
    this.sub,
    required this.checked,
    required this.onChanged,
    this.onDetail,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!checked),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(children: [
          _CheckCircle(checked: checked, size: 24),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: required ? const Color(0xFFFDE8C5) : const Color(0xFFEFE6D8),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: required ? const Color(0xFFF3AC51) : const Color(0xFFCDB89A)),
            ),
            child: Text(required ? '필수' : '선택',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: required ? const Color(0xFFC77A1E) : const Color(0xFF9A7A5A))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: N2.ink)),
              if (sub != null)
                Text(sub!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: N2.inkSub)),
            ]),
          ),
          if (onDetail != null)
            GestureDetector(
              onTap: onDetail,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(12, 6, 2, 6),
                child: Icon(Icons.chevron_right_rounded, color: N2.line, size: 24),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Container(height: 1, color: const Color(0xFFEADBC4));
}

// ── 체크 동그라미 ──
class _CheckCircle extends StatelessWidget {
  final bool checked;
  final double size;
  const _CheckCircle({required this.checked, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked ? const Color(0xFFF3AC51) : Colors.white,
        border: Border.all(color: checked ? N2.line : const Color(0xFFC9A97C), width: 2),
      ),
      child: checked ? Icon(Icons.check_rounded, size: size * .65, color: N2.ink) : null,
    );
  }
}
