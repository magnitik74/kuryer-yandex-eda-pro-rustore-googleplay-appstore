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

  test('Compliance: no meme phone 8 800 555 35 35 or banned Yandex phrases in configs/UI', () {
    final ruJson = File('assets/country_config/ru.json').readAsStringSync();
    expect(ruJson.contains('555 35 35'), false);

    final calc = File('lib/screens/calculator_tab.dart').readAsStringSync();
    expect(calc.contains('зафиксированный доход'), false);

    final pushSvc = File('lib/services/local_push_service.dart').readAsStringSync();
    expect(pushSvc.contains('exactAllowWhileIdle'), false);
    expect(pushSvc.contains('Кэфы горят'), false);
  });
}
