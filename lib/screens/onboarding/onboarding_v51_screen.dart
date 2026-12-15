import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/locale_service.dart';
import '../../services/telemetry_service.dart';
import '../../theme/app_theme.dart';
import '../main_screen.dart';

/// 3-screen Clean Neo-Fintech onboarding matching docs/DESIGN_SYSTEM.md:
/// - Slide 1: Photorealistic studio courier ("Еда") on pure white #FFFFFF
/// - Slide 2: Studio 3D e-bike + car + emerald pin
/// - Slide 3: Alpha 3D "Еда" thermal box + 3D Conditions Bento (moved off Home)
class OnboardingV51Screen extends StatefulWidget {
  const OnboardingV51Screen({super.key});

  @override
  State<OnboardingV51Screen> createState() => _OnboardingV51ScreenState();
}

class _OnboardingV51ScreenState extends State<OnboardingV51Screen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    TelemetryService().trackEvent('onboarding_started');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool skipped}) async {
    HapticFeedback.lightImpact();
    TelemetryService().trackEvent(
      skipped ? 'onboarding_skipped' : 'onboarding_completed',
      {'page': _page + 1},
    );
    await LocaleService().completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const MainScreen(),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 220),
      ),
    );
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_page < 2) {
      _pageController.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish(skipped: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String ctaLabel = _page < 2 ? 'Далее' : 'Выбрать формат и начать';

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Курьер PRO Еда',
                    style: AppTypography.bodyS.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _finish(skipped: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Text(
                        'Пропустить',
                        style: AppTypography.bodyS.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _buildVisualSlide(
                    assetPath: 'assets/v51/onb_1_courier.webp',
                    title: 'Подключаем к сервису доставки Еда',
                    subtitle: 'Доставляйте заказы из ресторанов и кафе рядом с домом — опыт не нужен',
                  ),
                  _buildVisualSlide(
                    assetPath: 'assets/v51/onb_2_fleet.webp',
                    title: 'Пешком, на вело, электро или авто',
                    subtitle: 'Выбирайте свой район и свободные слоты от 2 часов в день',
                  ),
                  _buildSlide3Conditions(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 6,
                        width: active ? 24 : 6,
                        decoration: BoxDecoration(
                          color: active ? AppColors.textPrimary : const Color(0xFFDDD8CF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandPrimary,
                        foregroundColor: AppColors.textPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      child: Text(
                        ctaLabel,
                        style: AppTypography.button.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualSlide({
    required String assetPath,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Center(
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.headingL.copyWith(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.12,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyM.copyWith(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildSlide3Conditions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 168, maxWidth: 168),
                child: Image.asset(
                  'assets/v51/hero_eda_box.webp',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              children: [
                _ConditionRow(
                  iconAsset: 'assets/v51/icon_start.webp',
                  title: 'Быстрый старт',
                  subtitle: 'Заполнение анкеты занимает 3 минуты',
                ),
                SizedBox(height: 14),
                _ConditionRow(
                  iconAsset: 'assets/v51/icon_calendar.webp',
                  title: 'Свободное расписание',
                  subtitle: 'Слоты от 2 часов в вашем районе',
                ),
                SizedBox(height: 14),
                _ConditionRow(
                  iconAsset: 'assets/v51/icon_wallet.webp',
                  title: 'Выплаты каждый день',
                  subtitle: 'И 100% чаевых от клиентов',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Начните зарабатывать сегодня',
            textAlign: TextAlign.center,
            style: AppTypography.headingL.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.12,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ConditionRow extends StatelessWidget {
  final String iconAsset;
  final String title;
  final String subtitle;

  const _ConditionRow({
    required this.iconAsset,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(iconAsset, width: 42, height: 42, fit: BoxFit.contain),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.bodyM.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTypography.bodyS.copyWith(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
