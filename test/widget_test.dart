import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fast_courier_app/config/backend_config.dart';
import 'package:fast_courier_app/services/registration_helper.dart';

void main() {
  test('BackendConfig points to Moscow eda-core VPS with AppMetrica key', () {
    expect(BackendConfig.edaCoreBaseUrl, 'https://eda.191.217.231.15.sslip.io');
    expect(BackendConfig.appMetricaApiKey.isNotEmpty, true);
  });

  test('RegistrationHelper provides valid default referral URLs for all 5 GEOs', () {
    expect(RegistrationHelper.getDefaultRefUrl('refRU'), contains('reg.eda.yandex.ru'));
    expect(RegistrationHelper.getDefaultRefUrl('refRU'), contains('Eda_anid_samoreg'));
    expect(RegistrationHelper.getDefaultRefUrl('refKZ'), contains('reg.eda.yandex.kz'));
    expect(RegistrationHelper.getDefaultRefUrl('refUZ'), contains('reg.eda.yandex.uz'));
    expect(RegistrationHelper.getDefaultRefUrl('refKG'), contains('reg.eda.yandex.kg'));
    expect(RegistrationHelper.getDefaultRefUrl('refBY'), contains('reg.eda.yandex.ru'));
  });

  test('Compliance: no meme phone, banned Yandex phrases, or exact alarm usage', () {
    final ruJson = File('assets/country_config/ru.json').readAsStringSync();
    expect(ruJson.contains('555 35 35'), false);

    final calc = File('lib/screens/calculator_tab.dart').readAsStringSync();
    expect(calc.contains('зафиксированный доход'), false);

    final pushSvc = File('lib/services/local_push_service.dart').readAsStringSync();
    expect(RegExp(r'\.exactAllowWhileIdle\b').hasMatch(pushSvc), false);
    expect(pushSvc.contains('inexactAllowWhileIdle'), true);
    expect(pushSvc.contains('Кэфы горят'), false);

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest.contains('SCHEDULE_EXACT_ALARM'), false);
    expect(manifest.contains('READ_SMS'), false);
    expect(manifest.contains('android:taskAffinity=""'), false);
    expect(manifest.contains('android:launchMode="singleTask"'), true);
    expect(manifest.contains('android:alwaysRetainTaskState="true"'), true);

    final mainDart = File('lib/main.dart').readAsStringSync();
    expect(mainDart.contains('onGenerateInitialRoutes'), true);

    final mainScreen = File('lib/screens/main_screen.dart').readAsStringSync();
    expect(mainScreen.contains('ProfileScreen(isTab: true)'), true);

    final localeSvc = File('lib/services/locale_service.dart').readAsStringSync();
    expect(localeSvc.contains('deleteServerData'), true);
    expect(localeSvc.contains('curator_chat_history_v2'), true);
    expect(localeSvc.contains('syncLeadStatusFromServer'), true);

    const v51Assets = [
      'assets/v51/onb_1_courier.webp',
      'assets/v51/onb_2_fleet.webp',
      'assets/v51/hero_eda_box.webp',
      'assets/v51/icon_start.webp',
      'assets/v51/icon_calendar.webp',
      'assets/v51/icon_wallet.webp',
      'assets/v51/mode_auto.webp',
      'assets/v51/mode_bike.webp',
      'assets/v51/mode_walk.webp',
      'assets/v51/mode_scooter.webp',
    ];
    for (final a in v51Assets) {
      expect(File(a).existsSync(), true, reason: 'Missing v5.1 asset: $a');
    }
  });
}
