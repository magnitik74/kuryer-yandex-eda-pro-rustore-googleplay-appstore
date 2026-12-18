/// Pure, deterministic income estimation engine for all 5 supported CIS GEOs.
class IncomeCalculatorEngine {
  IncomeCalculatorEngine._();

  static const double ruAutoMonthlyCap = 250000.0;
  static const double fastBonusMultiplier = 1.10;
  static const double daysPerMonth = 30.0;
  static const double daysPerWeek = 7.0;

  static const Map<String, Map<String, Object>> rates = {
    'ru': {'auto': 694, 'bike': 420, 'walk': 330, 'curr': '₽'},
    'kz': {'auto': 4400, 'bike': 2800, 'walk': 2100, 'curr': '₸'},
    'uz': {'auto': 58000, 'bike': 37000, 'walk': 28000, 'curr': 'UZS'},
    'kg': {'auto': 580, 'bike': 370, 'walk': 280, 'curr': 'сом'},
    'by': {'auto': 17, 'bike': 11, 'walk': 8, 'curr': 'BYN'},
  };

  static String currencyFor(String country) {
    final data = rates[country.toLowerCase()] ?? rates['ru']!;
    return data['curr'] as String;
  }

  /// transportIndex: 0 = auto, 1 = bike/moto, 2 = walk.
  static int hourlyRate({
    required String country,
    required int transportIndex,
  }) {
    final data = rates[country.toLowerCase()] ?? rates['ru']!;
    switch (transportIndex) {
      case 0:
        return data['auto'] as int;
      case 1:
        return data['bike'] as int;
      default:
        return data['walk'] as int;
    }
  }

  static double calculateMonthlyIncome({
    required String country,
    required int transportIndex,
    required double hoursPerWeek,
    bool isFastBonus = false,
  }) {
    final normalizedCountry = country.toLowerCase();
    final safeHours = hoursPerWeek < 0 ? 0.0 : hoursPerWeek;
    final rate = hourlyRate(country: normalizedCountry, transportIndex: transportIndex);

    double monthly = rate * safeHours * (daysPerMonth / daysPerWeek);

    if (isFastBonus) {
      monthly *= fastBonusMultiplier;
    }

    // Strict cap 250 000 ₽ for Auto in RF (12h/day * 7d = 84h/week)
    if (transportIndex == 0 && normalizedCountry == 'ru' && monthly > ruAutoMonthlyCap) {
      monthly = ruAutoMonthlyCap;
    }

    return monthly;
  }

  static String formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]} ',
    );
  }
}
