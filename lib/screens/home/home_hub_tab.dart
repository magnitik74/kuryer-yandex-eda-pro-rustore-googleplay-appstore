import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/country_config_service.dart';
import '../../services/locale_service.dart';
import '../../services/registration_helper.dart';
import '../../services/telemetry_service.dart';
import '../../theme/app_theme.dart';

/// HomeHubTab v5.1 ("Чистый Нео-Финтех" per docs/DESIGN_SYSTEM.md):
/// - Pure white #FFFFFF canvas, flat tonal #F5F3EF Bento surfaces, zero emojis, zero clutter pills
/// - Top-down conversion flow fitting 1 screen:
///   1) Compact Live Income card + transparent 3D Eda box
///   2) Interactive 2x2 Transport Bento with transparent 3D renders
///   3) Primary #FFD600 CTA directly under the thumb
///   4) Calm FAQ accordion below the fold
class HomeHubTab extends StatefulWidget {
  final VoidCallback onOpenProfile;
  final void Function({String? stepContext, String? initialQuestion}) onOpenAssistant;
  final void Function({int? highlightStep}) onOpenConductor;

  const HomeHubTab({
    super.key,
    required this.onOpenProfile,
    required this.onOpenAssistant,
    required this.onOpenConductor,
  });

  @override
  State<HomeHubTab> createState() => _HomeHubTabState();
}

class _HomeHubTabState extends State<HomeHubTab> {
  final LocaleService _locale = LocaleService();
  final Set<int> _expandedFaq = <int>{};

  static const _countries = [
    {'code': 'ru', 'flag': 'RU', 'name': 'Россия', 'income': 'до\u00A0190\u00A0000\u00A0₽/мес'},
    {'code': 'kz', 'flag': 'KZ', 'name': 'Казахстан', 'income': 'до\u00A0650\u00A0000\u00A0₸/мес'},
    {'code': 'uz', 'flag': 'UZ', 'name': 'Узбекистан', 'income': 'до\u00A013.8\u00A0млн\u00A0сум/мес'},
    {'code': 'kg', 'flag': 'KG', 'name': 'Кыргызстан', 'income': 'до\u00A0120\u00A0000\u00A0сом/мес'},
    {'code': 'by', 'flag': 'BY', 'name': 'Беларусь', 'income': 'до\u00A04\u00A0500\u00A0BYN/мес'},
  ];

  static const _languages = [
    {'code': 'ru', 'label': 'Русский'},
    {'code': 'uz', 'label': 'Oʻzbekcha'},
    {'code': 'kg', 'label': 'Кыргызча'},
    {'code': 'kz', 'label': 'Қазақша'},
    {'code': 'tg', 'label': 'Тоҷикӣ'},
  ];

  static const _faqItems = [
    {
      'q': 'Какие документы нужны для старта?',
      'a': 'Для граждан РФ достаточно паспорта (18+) и статуса самозанятого в приложении «Мой налог». Для граждан ЕАЭС — паспорт, регистрация и миграционная карта.',
    },
    {
      'q': 'Можно ли совмещать с учёбой или работой?',
      'a': 'Да — вы сами выбираете свободные слоты от 2 часов в удобном районе и можете выходить только по вечерам или выходным.',
    },
    {
      'q': 'Как быстро приходят первые выплаты?',
      'a': 'При статусе самозанятого выплаты поступают ежедневно на вашу банковскую карту, а чаевые от клиентов зачисляются в полном объёме.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _locale.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    _locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  Map<String, String> get _activeCountry => _countries.firstWhere(
        (c) => c['code'] == _locale.workCountry,
        orElse: () => _countries.first,
      );

  String _formatSpaced(num value) {
    final s = value.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write('\u00A0');
      }
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _modeLabel(String type) {
    switch (type) {
      case 'auto':
        return 'на авто';
      case 'bike':
        return 'на велосипеде';
      case 'moto':
        return 'на электро';
      case 'walk':
      default:
        return 'пешком';
    }
  }

  String _modeCta(String type) {
    switch (type) {
      case 'auto':
        return 'Стать курьером на авто';
      case 'bike':
        return 'Стать велокурьером';
      case 'moto':
        return 'Стать курьером на электро';
      case 'walk':
      default:
        return 'Стать пешим курьером';
    }
  }

  int _conductorDoneCount() {
    int count = 0;
    for (int step = 1; step <= 5; step++) {
      if (_locale.isConductorStepDone(step)) count++;
    }
    return count;
  }

  Future<void> _launchForm({bool resumeCabinet = false}) async {
    HapticFeedback.mediumImpact();
    final goToConductor = await RegistrationHelper.startRegistration(
      context,
      targetCountry: _locale.workCountry,
      skipCountrySheet: true,
      resumeCabinet: resumeCabinet,
    );
    if (goToConductor == true && mounted) {
      widget.onOpenConductor(highlightStep: 1);
    }
  }

  void _selectFormat(String fmt) {
    HapticFeedback.selectionClick();
    _locale.setCourierType(fmt);
    TelemetryService().trackEvent('format_selected', {'format': fmt});
  }

  void _showCountryAndLangSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgPrimary,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Страна доставок',
                style: AppTypography.headingM.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ..._countries.map((c) {
                final selected = c['code'] == _locale.workCountry;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: CountryFlag.fromCountryCode(
                    c['flag']!,
                    height: 20,
                    width: 28,
                    shape: const RoundedRectangle(4),
                  ),
                  title: Text(
                    c['name']!,
                    style: AppTypography.bodyM.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    c['income']!,
                    style: AppTypography.bodyS.copyWith(color: AppColors.textSecondary),
                  ),
                  trailing: selected
                      ? const Icon(Icons.check_circle, color: AppColors.feedbackSuccess, size: 20)
                      : null,
                  onTap: () async {
                    await _locale.setWorkCountry(c['code']!);
                    TelemetryService().trackEvent('country_changed', {'country': c['code']!});
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }),
              const Divider(height: 22, color: AppColors.borderDefault),
              Text(
                'Язык интерфейса и анкеты',
                style: AppTypography.headingS.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _languages.map((l) {
                  final active = l['code'] == _locale.currentLang;
                  return ChoiceChip(
                    label: Text(l['label']!),
                    selected: active,
                    selectedColor: AppColors.brandPrimary,
                    backgroundColor: AppColors.surfaceCard,
                    side: BorderSide.none,
                    onSelected: (_) async {
                      await _locale.setLanguage(l['code']!);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final country = _activeCountry;
    final cfg = CountryConfigService();
    final currency = cfg.currency(_locale.workCountry);
    final rates = cfg.rates(_locale.workCountry);
    final isPostReg = _locale.isPostRegistration;
    final doneSteps = _conductorDoneCount();
    final currentStep = (doneSteps + 1).clamp(1, 5);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            // Top Bar: clean tonal region selector + subtle step indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  onTap: _showCountryAndLangSheet,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CountryFlag.fromCountryCode(
                          country['flag']!,
                          height: 14,
                          width: 20,
                          shape: const RoundedRectangle(3),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          country['name']!,
                          style: AppTypography.bodyS.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => widget.onOpenConductor(),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.feedbackSuccess,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Шаг $currentStep из 5',
                          style: AppTypography.bodyS.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (isPostReg) ...[
              _buildPostRegStatusCard(),
              const SizedBox(height: 16),
            ],

            // Main conversion & cabinet block is ALWAYS available on Home (never hidden)
            _buildPreRegConversionFlow(rates, currency),

            const SizedBox(height: 24),

            // Below the fold: calm FAQ accordion
            Text(
              'Отвечаем на вопросы',
              style: AppTypography.headingM.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(_faqItems.length, (i) {
              final item = _faqItems[i];
              final isOpen = _expandedFaq.contains(i);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (isOpen) {
                          _expandedFaq.remove(i);
                        } else {
                          _expandedFaq.add(i);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item['q']!,
                                  style: AppTypography.bodyM.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedRotation(
                                turns: isOpen ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 180),
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 20,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          if (isOpen) ...[
                            const SizedBox(height: 8),
                            Text(
                              item['a']!,
                              style: AppTypography.bodyS.copyWith(
                                height: 1.42,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  int _monthlyDisplay(String countryCode, String type, Map<String, int> rates) {
    if (countryCode == 'ru') {
      switch (type) {
        case 'auto':
          return 190000;
        case 'moto':
          return 165000;
        case 'bike':
          return 145000;
        case 'walk':
        default:
          return 110000;
      }
    }
    final hourly = rates[type] ?? rates['auto'] ?? 694;
    final raw = hourly * 10 * 26;
    if (raw >= 100000) return ((raw / 5000).round() * 5000);
    if (raw >= 10000) return ((raw / 1000).round() * 1000);
    return ((raw / 100).round() * 100);
  }

  int _dailyDisplay(String countryCode, String type, Map<String, int> rates) {
    if (countryCode == 'ru') {
      switch (type) {
        case 'auto':
          return 7500;
        case 'moto':
          return 6500;
        case 'bike':
          return 5500;
        case 'walk':
        default:
          return 4200;
      }
    }
    final hourly = rates[type] ?? rates['auto'] ?? 694;
    final raw = hourly * 10;
    if (raw >= 10000) return ((raw / 500).round() * 500);
    if (raw >= 1000) return ((raw / 100).round() * 100);
    return raw;
  }

  Widget _buildPreRegConversionFlow(Map<String, int> rates, String currency) {
    final countryCode = _locale.workCountry;
    final activeType = _locale.courierType.isNotEmpty ? _locale.courierType : 'auto';
    final monthlyEstimate = _monthlyDisplay(countryCode, activeType, rates);
    final formattedMonthly = _formatSpaced(monthlyEstimate);
    final inProgress = _locale.isRegistrationInProgress;
    final isPostReg = _locale.isPostRegistration;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Live Income Summary Bento (no button inside — gaze flows down to format -> CTA)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Доставка Еда · ${_modeLabel(activeType)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyS.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'до\u00A0$formattedMonthly\u00A0$currency',
                        maxLines: 1,
                        style: AppTypography.display.copyWith(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.9,
                          height: 1.05,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'в месяц и 100% чаевых',
                      maxLines: 1,
                      style: AppTypography.caption.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Image.asset(
                'assets/v51/hero_eda_box.webp',
                width: 88,
                height: 88,
                cacheWidth: 264,
                filterQuality: FilterQuality.medium,
                fit: BoxFit.contain,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. Interactive 2x2 Format Bento
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              'Как удобно доставлять?',
              style: AppTypography.headingM.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            GestureDetector(
              onTap: () => widget.onOpenAssistant(
                stepContext: 'choose_format',
                initialQuestion: 'Какой формат доставки выгоднее выбрать?',
              ),
              child: Text(
                'Совет наставника',
                style: AppTypography.bodyS.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.24,
          children: [
            _buildFormatCard(
              id: 'auto',
              title: 'На авто',
              rate: 'до\u00A0${_formatSpaced(_dailyDisplay(countryCode, 'auto', rates))}\u00A0$currency/день',
              asset: 'assets/v51/mode_auto.webp',
              selected: activeType == 'auto',
            ),
            _buildFormatCard(
              id: 'bike',
              title: 'На велосипеде',
              rate: 'до\u00A0${_formatSpaced(_dailyDisplay(countryCode, 'bike', rates))}\u00A0$currency/день',
              asset: 'assets/v51/mode_bike.webp',
              selected: activeType == 'bike',
            ),
            _buildFormatCard(
              id: 'walk',
              title: 'Пешком',
              rate: 'до\u00A0${_formatSpaced(_dailyDisplay(countryCode, 'walk', rates))}\u00A0$currency/день',
              asset: 'assets/v51/mode_walk.webp',
              selected: activeType == 'walk',
            ),
            _buildFormatCard(
              id: 'moto',
              title: 'Электро / Мото',
              rate: 'до\u00A0${_formatSpaced(_dailyDisplay(countryCode, 'moto', rates))}\u00A0$currency/день',
              asset: 'assets/v51/mode_scooter.webp',
              selected: activeType == 'moto',
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 3. Primary Conversion / Cabinet CTA right under the thumb
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: () => _launchForm(resumeCabinet: inProgress || isPostReg),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandPrimary,
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: Text(
              inProgress
                  ? 'Продолжить анкету в кабинете'
                  : (isPostReg ? 'Открыть кабинет анкеты' : _modeCta(activeType)),
              style: AppTypography.button.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            inProgress
                ? 'Телефон уже подтверждён · вернём на шаг анкеты'
                : (isPostReg
                    ? 'Сессия сохранена · можно вернуться в ЛК в любой момент'
                    : 'Анкета займёт 3 минуты · оформление без опыта'),
            style: AppTypography.caption.copyWith(
              fontSize: 12,
              color: inProgress ? AppColors.feedbackSuccess : AppColors.textSecondary,
              fontWeight: inProgress ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormatCard({
    required String id,
    required String title,
    required String rate,
    required String asset,
    required bool selected,
  }) {
    return InkWell(
      onTap: () => _selectFormat(id),
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceSelected : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.textPrimary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyM.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rate,
                    maxLines: 1,
                    style: AppTypography.caption.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: Image.asset(
                asset,
                width: 68,
                height: 58,
                cacheWidth: 204,
                filterQuality: FilterQuality.medium,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostRegStatusCard() {
    final daysLeft = _locale.daysRemainingInWindow;
    final orders = _locale.totalOrders;
    final remaining = (5 - orders).clamp(0, 5);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Анкета отправлена · Осталось $daysLeft дн.',
                      style: AppTypography.captionBold.copyWith(
                        color: AppColors.feedbackSuccess,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      remaining == 0
                          ? 'Цель 5/5 выполнена'
                          : 'До старта выплат: $remaining\u00A0заказов',
                      style: AppTypography.headingM.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  color: AppColors.bgPrimary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${orders.clamp(0, 5)}/5',
                  style: AppTypography.bodyS.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.feedbackSuccess,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => _launchForm(resumeCabinet: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandPrimary,
                      foregroundColor: AppColors.textPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      'Кабинет анкеты',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyS.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => widget.onOpenConductor(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.bgPrimary,
                      foregroundColor: AppColors.textPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      '5 шагов запуска',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyS.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
