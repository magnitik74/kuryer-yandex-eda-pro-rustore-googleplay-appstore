import 'package:flutter_test/flutter_test.dart';
import 'package:fast_courier_app/services/income_calculator_engine.dart';

void main() {
  group('IncomeCalculatorEngine across all 5 CIS GEOs', () {
    test('Returns valid hourly rates and currencies for RU, KZ, UZ, KG, BY', () {
      expect(IncomeCalculatorEngine.currencyFor('ru'), '₽');
      expect(IncomeCalculatorEngine.currencyFor('kz'), '₸');
      expect(IncomeCalculatorEngine.currencyFor('uz'), 'UZS');
      expect(IncomeCalculatorEngine.currencyFor('kg'), 'сом');
      expect(IncomeCalculatorEngine.currencyFor('by'), 'BYN');

      for (final country in ['ru', 'kz', 'uz', 'kg', 'by']) {
        final auto = IncomeCalculatorEngine.hourlyRate(country: country, transportIndex: 0);
        final bike = IncomeCalculatorEngine.hourlyRate(country: country, transportIndex: 1);
        final walk = IncomeCalculatorEngine.hourlyRate(country: country, transportIndex: 2);
        expect(auto, greaterThan(bike), reason: '$country auto rate must exceed bike');
        expect(bike, greaterThan(walk), reason: '$country bike rate must exceed walk');
        expect(walk, greaterThan(0));
      }
    });

    test('Applies 30/7 monthly formula and +10% fast bonus accurately', () {
      final baseBikeRu = IncomeCalculatorEngine.calculateMonthlyIncome(
        country: 'ru',
        transportIndex: 1,
        hoursPerWeek: 40,
        isFastBonus: false,
      );
      expect(baseBikeRu, closeTo(420 * 40 * (30.0 / 7.0), 0.01));

      final bonusBikeRu = IncomeCalculatorEngine.calculateMonthlyIncome(
        country: 'ru',
        transportIndex: 1,
        hoursPerWeek: 40,
        isFastBonus: true,
      );
      expect(bonusBikeRu, closeTo(baseBikeRu * 1.10, 0.01));
    });

    test('Enforces strict 250 000 ₽ cap for Auto in Russia', () {
      final cappedAtMaxHours = IncomeCalculatorEngine.calculateMonthlyIncome(
        country: 'ru',
        transportIndex: 0,
        hoursPerWeek: 84,
        isFastBonus: true,
      );
      expect(cappedAtMaxHours, IncomeCalculatorEngine.ruAutoMonthlyCap);

      final cappedWithBonusAt60h = IncomeCalculatorEngine.calculateMonthlyIncome(
        country: 'ru',
        transportIndex: 0,
        hoursPerWeek: 80,
        isFastBonus: false,
      );
      expect(cappedWithBonusAt60h, lessThanOrEqualTo(250000.0));
    });

    test('Handles negative/zero hours and unknown country safely', () {
      expect(
        IncomeCalculatorEngine.calculateMonthlyIncome(
          country: 'ru',
          transportIndex: 2,
          hoursPerWeek: -10,
        ),
        0.0,
      );
      expect(
        IncomeCalculatorEngine.hourlyRate(country: 'unknown_geo', transportIndex: 0),
        IncomeCalculatorEngine.hourlyRate(country: 'ru', transportIndex: 0),
      );
    });

    test('Formats integer amounts with Russian thousands separator', () {
      expect(IncomeCalculatorEngine.formatNumber(950), '950');
      expect(IncomeCalculatorEngine.formatNumber(125000), '125 000');
      expect(IncomeCalculatorEngine.formatNumber(1250000), '1 250 000');
    });
  });
}
