import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding/stat_webview_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'services/locale_service.dart';
import 'services/local_push_service.dart';
import 'services/telemetry_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
  await LocaleService().init();
  await LocalPushService().init();

  // Check for active WebView session BEFORE runApp so OS background kills
  // (e.g. POCO/HyperOS SMS switch) resume straight into WebView with 0ms splash/home flash.
  String? resumeUrl;
  try {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('active_webview_url');
    final savedTs = prefs.getInt('active_webview_ts') ?? 0;
    final ageMs = DateTime.now().millisecondsSinceEpoch - savedTs;
    if (savedUrl != null && savedUrl.isNotEmpty && ageMs >= 0 && ageMs < 30 * 60 * 1000) {
      resumeUrl = savedUrl;
    } else if (savedUrl != null) {
      await prefs.remove('active_webview_url');
      await prefs.remove('active_webview_ts');
    }
  } catch (_) {}

  // Non-blocking telemetry init (never stalls cold start or prompts cold push popup)
  TelemetryService().init();
  runApp(MyApp(initialResumeUrl: resumeUrl));
}

class MyApp extends StatelessWidget {
  final String? initialResumeUrl;
  const MyApp({super.key, this.initialResumeUrl});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Курьер PRO Еда',
      restorationScopeId: 'fast_courier_root',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'GolosText',
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.brandPrimary),
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bgWarm,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.textDarkWarm,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontFamily: 'GolosText',
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: AppColors.textDarkWarm,
          ),
        ),
      ),
      builder: (context, child) {
        if (kIsWeb) {
          return Scaffold(
            backgroundColor: const Color(0xFF18181B),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    width: 390,
                    height: 844,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.bgWarm,
                      borderRadius: BorderRadius.circular(46),
                      border: Border.all(color: const Color(0xFF27272A), width: 10),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: child ?? const SizedBox(),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return child ?? const SizedBox();
      },
      onGenerateInitialRoutes: initialResumeUrl != null
          ? (_) => [
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/main'),
                  builder: (_) => const MainScreen(),
                ),
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/webview_resume'),
                  builder: (_) => StatWebViewScreen(url: initialResumeUrl!),
                ),
              ]
          : null,
      home: initialResumeUrl == null ? const SplashScreen() : null,
    );
  }
}
