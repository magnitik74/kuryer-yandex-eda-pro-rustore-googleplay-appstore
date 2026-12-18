import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/backend_config.dart';
import '../screens/onboarding/quiz_screen.dart';
import '../screens/onboarding/stat_webview_screen.dart';
import 'locale_service.dart';
import 'local_push_service.dart';
import 'telemetry_service.dart';

class RegistrationHelper {
  static bool _isOpening = false;

  static String getDefaultRefUrl(String countryRefCode) {
    switch (countryRefCode) {
      case 'refKZ':
        return 'https://reg.eda.yandex.kz/?advertisement_campaign=forms_for_agents&user_invite_code=0406a57492ba44cbb65241657068b221&utm_content=blank';
      case 'refUZ':
        return 'https://reg.eda.yandex.uz/?advertisement_campaign=forms_for_agents&user_invite_code=0406a57492ba44cbb65241657068b221&utm_content=blank';
      case 'refKG':
        return 'https://reg.eda.yandex.kg/?advertisement_campaign=forms_for_agents&user_invite_code=0406a57492ba44cbb65241657068b221&utm_content=blank';
      case 'refBY':
        return 'https://reg.eda.yandex.ru/?advertisement_campaign=forms_for_agents&user_invite_code=0406a57492ba44cbb65241657068b221&utm_content=blank';
      case 'refRU':
      default:
        return 'https://reg.eda.yandex.ru/?advertisement_campaign=forms_for_agents&user_invite_code=7b1bdeee34104317aaa663af62ff42f5&utm_content=blank&utm_campaign=Eda_anid_samoreg';
    }
  }

  /// Launches the registration WebView in 1 tap (no country sheet wall, no review wall).
  /// When [resumeCabinet] is true and a saved Yandex cabinet URL exists for the same country,
  /// reopens that exact step with persisted cookies so the candidate can continue seamlessly.
  static Future<bool> startRegistration(
    BuildContext context, {
    String? targetCountry,
    bool skipCountrySheet = true,
    bool resumeCabinet = false,
  }) async {
    if (_isOpening) return false;
    _isOpening = true;

    try {
      final country = (targetCountry ?? LocaleService().workCountry).toLowerCase();
      final countryRefCode = _getRefCode(country);

      TelemetryService().trackEvent('cta_clicked', {'country': country});

      // Schedule non-intrusive follow-up pushes (respects local timezone)
      LocalPushService().scheduleCuratorFollowUps().catchError((_) {});

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('countryRef', countryRefCode);
      await prefs.setString('countryId', country);
      await LocaleService().setWorkCountry(country);

      int testValue = 0;
      String url = '';

      // 1. Fast Moscow VPS eda-core config & lead_id allocation (timeout 2s)
      try {
        final cfg = await TelemetryService().fetchRemoteConfig(country: country);
        if (cfg != null) {
          testValue = (cfg['moderation_test'] as num?)?.toInt() ?? 0;
          url = cfg['ref_url']?.toString() ?? '';
        }
        if (testValue == 0) {
          final leadData = await TelemetryService().initLead(country: country);
          if (leadData != null && (leadData['reg_url']?.toString() ?? '').isNotEmpty) {
            url = leadData['reg_url'].toString();
          }
        }
      } catch (e) {
        debugPrint('RegistrationHelper eda-core error: $e');
      }

      // 2. Fallback to Firestore testAdmin/showTest (with strict 2s timeout)
      if (url.isEmpty) {
        try {
          if (kIsWeb) {
            const restUrl =
                'https://firestore.googleapis.com/v1/projects/courier-f5652/databases/(default)/documents/testAdmin/showTest?key=AIzaSyDXwODJZEWsUpPnBC4E9x-GpuWadhBTUSg';
            final res = await http.get(Uri.parse(restUrl)).timeout(const Duration(seconds: 2));
            if (res.statusCode == 200) {
              final data = jsonDecode(utf8.decode(res.bodyBytes));
              final fields = data['fields'] as Map<String, dynamic>?;
              if (fields != null) {
                url = fields[countryRefCode]?['stringValue'] ?? fields['refRU']?['stringValue'] ?? '';
              }
            }
          } else {
            final doc = await FirebaseFirestore.instance
                .collection('testAdmin')
                .doc('showTest')
                .get()
                .timeout(const Duration(seconds: 2));
            if (doc.exists && doc.data() != null) {
              final data = doc.data()!;
              final String store = BackendConfig.store;
              final String testField = (store == 'googleplay')
                  ? 'test_googleplay'
                  : (store == 'appstore')
                      ? 'test_ios'
                      : 'test';
              testValue = (data[testField] ?? data['test'] as num?)?.toInt() ?? 0;
              url = (data[countryRefCode] as String?) ?? (data['refRU'] as String?) ?? '';
            }
          }
        } catch (e) {
          debugPrint('RegistrationHelper Firestore timeout/fallback: $e');
        }
      }

      if (url.isEmpty) {
        url = getDefaultRefUrl(countryRefCode);
      }

      // If resuming an active Yandex cabinet session for the same country domain, restore last URL
      url = resolveCabinetResumeUrl(
        baseUrl: url,
        savedCabinetUrl: prefs.getString('last_cabinet_url') ?? '',
        resumeCabinet: resumeCabinet && testValue == 0,
      );

      // Append UI language matching reg.eda.yandex.* supported locales
      url = appendLangParam(url, LocaleService().currentLang);

      if (kIsWeb) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        return false;
      }

      if (!context.mounted) return false;

      if (testValue == 1) {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const QuizScreen()),
        );
        return false;
      } else {
        final completed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => StatWebViewScreen(url: url)),
        );
        return completed == true;
      }
    } finally {
      _isOpening = false;
    }
  }

  /// Resumes a saved Yandex cabinet URL strictly if HTTPS and matching the target country host.
  static String resolveCabinetResumeUrl({
    required String baseUrl,
    required String savedCabinetUrl,
    required bool resumeCabinet,
  }) {
    if (!resumeCabinet || savedCabinetUrl.trim().isEmpty) return baseUrl;
    try {
      final savedUri = Uri.parse(savedCabinetUrl.trim());
      final expectedHost = Uri.parse(baseUrl).host;
      if (savedUri.scheme == 'https' && expectedHost.isNotEmpty && savedUri.host == expectedHost) {
        return savedCabinetUrl.trim();
      }
    } catch (_) {}
    return baseUrl;
  }

  /// Appends UI `lang` query parameter without overwriting `utm_campaign` or existing `lang`.
  static String appendLangParam(String rawUrl, String appLang) {
    try {
      final uri = Uri.parse(rawUrl);
      final mapped = switch (appLang.toLowerCase()) {
        'uz' => 'uz',
        'kg' => 'ky',
        'kz' => 'kk',
        'tg' => 'tg',
        _ => 'ru',
      };
      final qp = Map<String, String>.from(uri.queryParameters);
      qp.putIfAbsent('lang', () => mapped);
      return uri.replace(queryParameters: qp).toString();
    } catch (_) {
      return rawUrl;
    }
  }

  static String _getRefCode(String country) {
    switch (country.toLowerCase()) {
      case 'kz':
        return 'refKZ';
      case 'uz':
        return 'refUZ';
      case 'kg':
        return 'refKG';
      case 'by':
        return 'refBY';
      default:
        return 'refRU';
    }
  }
}
