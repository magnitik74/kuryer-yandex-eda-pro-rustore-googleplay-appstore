import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/locale_service.dart';
import '../../theme/app_theme.dart';
import '../main_screen.dart';
import '../onboarding/onboarding_v51_screen.dart';

/// Clean Neo-Fintech v5.1 SplashScreen:
/// - Pure #FFFFFF canvas with subtle golden studio glow (no flat yellow wall)
/// - 3D "Еда" thermal box hero badge + crisp GolosText typography + loading bar
/// - Pre-caches WebP textures during splash so Home/Onboarding open at 60 FPS on budget Android
/// - Active WebView resume is handled directly in main.dart via onGenerateInitialRoutes
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _opacityAnim;
  late final Animation<double> _progressAnim;
  bool _startedPrecache = false;
  bool _navigated = false;
  Timer? _safetyTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.bgPrimary,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _scaleAnim = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
      ),
    );
    _opacityAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.50, curve: Curves.easeOut),
      ),
    );
    _progressAnim = Tween<double>(begin: 0.15, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeInOutCubic,
      ),
    );
    _animController.forward();

    // Hard safety cap so splash never stalls on slow flash storage
    _safetyTimer = Timer(const Duration(milliseconds: 1150), _navigateNext);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_startedPrecache) {
      _startedPrecache = true;
      _warmUpAndNavigate();
    }
  }

  Future<void> _warmUpAndNavigate() async {
    final bool onboarded = LocaleService().hasCompletedOnboarding;
    final List<String> assetsToWarm = onboarded
        ? const [
            'assets/v51/hero_eda_box.webp',
            'assets/v51/mode_auto.webp',
            'assets/v51/mode_bike.webp',
            'assets/v51/mode_walk.webp',
            'assets/v51/mode_scooter.webp',
          ]
        : const [
            'assets/v51/hero_eda_box.webp',
            'assets/v51/onb_1_courier.webp',
            'assets/v51/onb_2_fleet.webp',
          ];

    await Future.wait<void>([
      Future<void>.delayed(const Duration(milliseconds: 700)),
      ...assetsToWarm.map(
        (path) => precacheImage(AssetImage(path), context).catchError((_) {}),
      ),
    ]);
    _navigateNext();
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  void _navigateNext() {
    if (!mounted || _navigated) return;
    _navigated = true;
    _safetyTimer?.cancel();
    final Widget nextScreen = LocaleService().hasCompletedOnboarding
        ? const MainScreen()
        : const OnboardingV51Screen();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => nextScreen,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 220),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle studio golden radial ambient glow behind hero badge
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.18),
                radius: 0.78,
                colors: [
                  Color(0x38FFD600),
                  Color(0x0DFFD600),
                  Color(0x00FFFFFF),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _opacityAnim.value,
                        child: Transform.scale(
                          scale: _scaleAnim.value,
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 124,
                          height: 124,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(34),
                            border: Border.all(
                              color: AppColors.brandPrimary,
                              width: 2.2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x141F1714),
                                blurRadius: 24,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/v51/hero_eda_box.webp',
                            cacheWidth: 288,
                            filterQuality: FilterQuality.medium,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Курьер PRO Еда',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 26,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Подключение и выход на доход',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 14.5,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 3),
                  // Sleek minimal golden progress capsule
                  AnimatedBuilder(
                    animation: _progressAnim,
                    builder: (context, _) {
                      return Container(
                        width: 72,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderDefault,
                          borderRadius: AppRadius.rPill,
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: _progressAnim.value,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.brandPrimary,
                              borderRadius: AppRadius.rPill,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
