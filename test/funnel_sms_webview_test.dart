import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fast_courier_app/config/backend_config.dart';
import 'package:fast_courier_app/services/registration_helper.dart';
import 'package:fast_courier_app/services/sms_consent_service.dart';
import 'package:fast_courier_app/services/telemetry_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const smsChannel = MethodChannel('fast.courier.job/sms_consent');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BackendConfig.debugStoreOverride = 'rustore';
    TelemetryService().resetForTesting();
    TelemetryService().disableThirdPartySdkInTests = true;
    SmsConsentService().isAndroidOverride = true;
  });

  tearDown(() {
    BackendConfig.debugStoreOverride = null;
    TelemetryService().resetForTesting();
    SmsConsentService().isAndroidOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(smsChannel, null);
  });

  group('RegistrationHelper URL attribution & cabinet resume safety', () {
    test('appendLangParam preserves utm_campaign per-lead tag and maps CIS locales', () {
      const base =
          'https://reg.eda.yandex.ru/?advertisement_campaign=forms_for_agents&user_invite_code=abc&utm_campaign=Eda_rs_4848b6';

      final uzUrl = RegistrationHelper.appendLangParam(base, 'uz');
      final kzUrl = RegistrationHelper.appendLangParam(base, 'kz');
      final kgUrl = RegistrationHelper.appendLangParam(base, 'kg');
      final ruUrl = RegistrationHelper.appendLangParam(base, 'ru');

      expect(Uri.parse(uzUrl).queryParameters['lang'], 'uz');
      expect(Uri.parse(uzUrl).queryParameters['utm_campaign'], 'Eda_rs_4848b6');
      expect(Uri.parse(kzUrl).queryParameters['lang'], 'kk');
      expect(Uri.parse(kgUrl).queryParameters['lang'], 'ky');
      expect(Uri.parse(ruUrl).queryParameters['lang'], 'ru');

      // Does not overwrite already present lang param
      final alreadyHasLang = RegistrationHelper.appendLangParam('$base&lang=kk', 'ru');
      expect(Uri.parse(alreadyHasLang).queryParameters['lang'], 'kk');
    });

    test('resolveCabinetResumeUrl restores same-host HTTPS session and blocks cross-country host', () {
      const ruBase = 'https://reg.eda.yandex.ru/?utm_campaign=Eda_rs_123456';
      const kzBase = 'https://reg.eda.yandex.kz/?utm_campaign=Eda_rs_123456';
      const savedRuStep = 'https://reg.eda.yandex.ru/registration/step-3?resume=1';

      expect(
        RegistrationHelper.resolveCabinetResumeUrl(
          baseUrl: ruBase,
          savedCabinetUrl: savedRuStep,
          resumeCabinet: true,
        ),
        savedRuStep,
      );

      // Switched country to KZ -> must NOT open old RU cabinet URL
      expect(
        RegistrationHelper.resolveCabinetResumeUrl(
          baseUrl: kzBase,
          savedCabinetUrl: savedRuStep,
          resumeCabinet: true,
        ),
        kzBase,
      );

      // Rejects non-HTTPS saved URL
      expect(
        RegistrationHelper.resolveCabinetResumeUrl(
          baseUrl: ruBase,
          savedCabinetUrl: 'http://reg.eda.yandex.ru/insecure',
          resumeCabinet: true,
        ),
        ruBase,
      );

      // Disabled resume returns baseUrl
      expect(
        RegistrationHelper.resolveCabinetResumeUrl(
          baseUrl: ruBase,
          savedCabinetUrl: savedRuStep,
          resumeCabinet: false,
        ),
        ruBase,
      );
    });
  });

  group('TelemetryService HTTP contract with eda-core VPS', () {
    test('initLead persists lead_id, syncProgress sends tokens, fetchLeadStatus parses CD-20, delete wipes local data', () async {
      final requests = <String>[];
      Map<String, dynamic>? lastProgressBody;

      TelemetryService().httpClientOverride = MockClient((req) async {
        requests.add('${req.method} ${req.url.path}');
        if (req.url.path == '/v1/config') {
          return http.Response(
            jsonEncode({'ok': true, 'moderation_test': 0, 'utm_mode': 'per_lead'}),
            200,
          );
        }
        if (req.url.path == '/v1/lead/init') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'lead_id': '4848b6',
              'utm_campaign': 'Eda_rs_4848b6',
              'reg_url': 'https://reg.eda.yandex.ru/?utm_campaign=Eda_rs_4848b6',
            }),
            200,
          );
        }
        if (req.url.path == '/v1/lead/progress') {
          lastProgressBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        if (req.url.path == '/v1/lead/status') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({'ok': true, 'lk_status': 'Создан', 'orders_count': 4, 'days_left': 16}),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'DELETE' && req.url.path == '/v1/lead') {
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        return http.Response('Not found', 404);
      });

      final cfg = await TelemetryService().fetchRemoteConfig(country: 'ru');
      expect(cfg?['utm_mode'], 'per_lead');
      expect(cfg?['moderation_test'], 0);

      final lead = await TelemetryService().initLead(country: 'ru');
      expect(lead?['lead_id'], '4848b6');
      expect(TelemetryService().leadId, '4848b6');

      await TelemetryService().syncProgress(
        webviewStage: 'download_qr',
        fcmToken: 'fcm_tok_abc',
        ruStorePushToken: 'rs_tok_xyz',
      );
      expect(lastProgressBody?['lead_id'], '4848b6');
      expect(lastProgressBody?['fcm_token'], 'fcm_tok_abc');
      expect(lastProgressBody?['rustore_push_token'], 'rs_tok_xyz');

      final status = await TelemetryService().fetchLeadStatus();
      expect(status?['lk_status'], 'Создан');
      expect(status?['orders_count'], 4);
      expect(status?['days_left'], 16);

      final deleted = await TelemetryService().deleteServerData();
      expect(deleted, true);
      expect(TelemetryService().leadId, isEmpty);
      expect(TelemetryService().deviceId, isEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('eda_lead_id'), isNull);
      expect(prefs.getString('eda_device_id'), isNull);
      expect(requests, contains('DELETE /v1/lead'));
    });

    test('Graceful fallback on server 500 error without throwing', () async {
      TelemetryService().httpClientOverride = MockClient((_) async => http.Response('err', 500));

      expect(await TelemetryService().fetchRemoteConfig(country: 'ru'), isNull);
      expect(await TelemetryService().initLead(country: 'ru'), isNull);
    });
  });

  group('SmsConsentService MethodChannel & OTP JS injection', () {
    test('Invokes native Android methods and emits received SMS OTP codes', () async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(smsChannel, (call) async {
        calls.add(call.method);
        return null;
      });

      final svc = SmsConsentService();
      await svc.startListening();
      await svc.protectWebViewRenderer();
      await svc.flushCookies();
      await svc.stopListening();

      expect(calls, [
        'startListening',
        'protectWebViewRenderer',
        'flushCookies',
        'stopListening',
      ]);

      final codeFuture = svc.onCodeReceived.first;
      await svc.handleNativeCallForTest(
        const MethodCall('onSmsCodeReceived', {'code': ' 482915 '}),
      );
      expect(await codeFuture, '482915');
    });

    test('buildOtpInjectionJs safely encodes OTP and handles single + multi-box inputs', () {
      final js = SmsConsentService.buildOtpInjectionJs('482915');
      expect(js, contains('"482915"'));
      expect(js, contains('one-time-code'));
      expect(js, contains('singleBoxes'));
      expect(js, contains('HTMLInputElement.prototype'));
    });
  });
}
