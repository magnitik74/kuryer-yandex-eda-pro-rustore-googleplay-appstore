import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../services/country_config_service.dart';
import '../../services/locale_service.dart';
import '../../services/registration_helper.dart';
import '../../services/telemetry_service.dart';
import '../../store/store_bridge.dart';
import '../../theme/app_theme.dart';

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

  static const _countries = [
    {'code': 'ru', 'flag': 'RU', 'name': 'Россия', 'income': 'до 190 000 ₽/мес'},
    {'code': 'kz', 'flag': 'KZ', 'name': 'Казахстан', 'income': 'до 650 000 ₸/мес'},
    {'code': 'uz', 'flag': 'UZ', 'name': 'Узбекистан', 'income': 'до 13.8 млн сум/мес'},
    {'code': 'kg', 'flag': 'KG', 'name': 'Кыргызстан', 'income': 'до 120 000 сом/мес'},
    {'code': 'by', 'flag': 'BY', 'name': 'Беларусь', 'income': 'до 4 500 BYN/мес'},
  ];

  static const _languages = [
    {'code': 'ru', 'label': 'Русский'},
    {'code': 'uz', 'label': 'Oʻzbekcha'},
    {'code': 'kg', 'label': 'Кыргызча'},
    {'code': 'kz', 'label': 'Қазақша'},
    {'code': 'tg', 'label': 'Тоҷикӣ'},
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

  Future<void> _launchForm() async {
    final completed = await RegistrationHelper.startRegistration(
      context,
      targetCountry: _locale.workCountry,
      skipCountrySheet: true,
    );
    if (completed == true && mounted) {
      widget.onOpenConductor(highlightStep: 1);
    }
  }

  void _showCountryAndLangSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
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
              const Text(
                'Страна доставок',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ..._countries.map((c) {
                final selected = c['code'] == _locale.workCountry;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: CountryFlag.fromCountryCode(
                    c['flag']!,
                    height: 22,
                    width: 30,
                    shape: const RoundedRectangle(4),
                  ),
                  title: Text(
                    c['name']!,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(c['income']!, style: const TextStyle(fontSize: 12)),
                  trailing: selected
                      ? const Icon(Icons.check_circle, color: AppColors.feedbackSuccess)
                      : null,
                  onTap: () async {
                    await _locale.setWorkCountry(c['code']!);
                    TelemetryService().trackEvent('country_changed', {'country': c['code']!});
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }),
              const Divider(height: 22),
              const Text(
                'Язык интерфейса и анкеты',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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

  void _openFormatSheet({
    required String key,
    required String title,
    required String dailyEstimate,
    required String hint,
  }) {
    HapticFeedback.lightImpact();
    _locale.setCourierType(key);
    TelemetryService().trackEvent('format_card_tapped', {'format': key});

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                dailyEstimate,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.feedbackSuccess,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                hint,
                style: const TextStyle(fontSize: 14, height: 1.4, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _launchForm();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPrimary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  child: Text('Оформиться — $title →'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onOpenAssistant(
                      stepContext: 'home_format_$key',
                      initialQuestion: 'Расскажи про условия для формата: $title',
                    );
                  },
                  child: const Text('Спросить наставника →'),
                ),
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

    return Scaffold(
      backgroundColor: AppColors.bgWarm,
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            // Top bar: Country/Language selector pill + Profile avatar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  onTap: _showCountryAndLangSheet,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE7E6DF)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CountryFlag.fromCountryCode(
                          country['flag']!,
                          height: 16,
                          width: 22,
                          shape: const RoundedRectangle(3),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          country['name']!,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: widget.onOpenProfile,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimarySurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.brandPrimary, width: 1.8),
                    ),
                    child: const Icon(PhosphorIconsRegular.user, size: 20, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Dual-mode Hero Card
            if (!isPostReg) _buildPreRegHero(country) else _buildPostRegHero(),

            const SizedBox(height: 18),
            Text(
              _locale.tr('chooseFormatHeading'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _locale.tr('chooseFormatSubClean'),
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),

            // 2x2 Grid of 4 distinct courier formats (Walk fixed from 'bike' -> 'walk'!)
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.18,
              children: [
                _buildFormatTile(
                  icon: PhosphorIconsRegular.car,
                  title: 'На авто',
                  rate: 'до ${(rates['auto'] ?? 694) * 8} $currency/день',
                  badge: 'Макс. доход',
                  onTap: () => _openFormatSheet(
                    key: 'auto',
                    title: 'На автомобиле',
                    dailyEstimate: 'до ${(rates['auto'] ?? 694) * 8} $currency за 8 часов',
                    hint: 'Быстрые крупные заказы, компенсация дальних поездок и комфортный старт в любую погоду.',
                  ),
                ),
                _buildFormatTile(
                  icon: PhosphorIconsRegular.bicycle,
                  title: 'На велосипеде',
                  rate: 'до ${(rates['bike'] ?? 420) * 8} $currency/день',
                  badge: 'Больше заказов',
                  onTap: () => _openFormatSheet(
                    key: 'bike',
                    title: 'На велосипеде',
                    dailyEstimate: 'до ${(rates['bike'] ?? 420) * 8} $currency за 8 часов',
                    hint: 'Выше скорость на коротких дистанциях без пробок. В анкете выберите «На велосипеде».',
                  ),
                ),
                _buildFormatTile(
                  icon: PhosphorIconsRegular.sneakerMove,
                  title: 'Пешком',
                  rate: 'до ${(rates['walk'] ?? 330) * 8} $currency/день',
                  badge: 'Лёгкий старт',
                  onTap: () => _openFormatSheet(
                    key: 'walk',
                    title: 'Пешком',
                    dailyEstimate: 'до ${(rates['walk'] ?? 330) * 8} $currency за 8 часов',
                    hint: 'Не нужен транспорт: доставляйте заказы рядом с домом или в центре города.',
                  ),
                ),
                _buildFormatTile(
                  icon: PhosphorIconsRegular.moped,
                  title: 'Мото / Электро',
                  rate: 'до ${(rates['moto'] ?? 520) * 8} $currency/день',
                  badge: 'Без пробок',
                  onTap: () => _openFormatSheet(
                    key: 'moto',
                    title: 'Мото / Электровело',
                    dailyEstimate: 'до ${(rates['moto'] ?? 520) * 8} $currency за 8 часов',
                    hint: 'В официальной анкете на шаге типа доставки выберите «На велосипеде» (для электровело) или «На автомобиле» (для мото).',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreRegHero(Map<String, String> country) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEAE9E2)),
        boxShadow: AppShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8D6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Доход: ${country['income']}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _locale.tr('heroTitlePre'),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.2),
          ),
          const SizedBox(height: 8),
          const Text(
            '• Выбирайте удобные слоты и район\n'
            '• Выплаты на карту и чаевые от клиентов\n'
            '• Проводник поможет выйти на первые 5–100 заказов',
            style: TextStyle(fontSize: 13, height: 1.45, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _launchForm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPrimary,
                foregroundColor: Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              child: Text(_locale.tr('heroCtaPre')),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              _locale.tr('heroSmsNote'),
              style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostRegHero() {
    final daysLeft = _locale.daysRemainingInWindow;
    final orders = _locale.totalOrders;
    final progress = (orders / 50.0).clamp(0.05, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.brandPrimary, width: 1.6),
        boxShadow: AppShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Ваш запуск (окно 20 дней)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Осталось $daysLeft дн.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.feedbackSuccess,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            orders == 0 ? 'Анкета отправлена! Следующий шаг — установка приложения' : 'Выполнено доставок: $orders / 100',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.25),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFF1F0EA),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.brandPrimary),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => widget.onOpenConductor(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPrimary,
                foregroundColor: Colors.black,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              child: const Text('Открыть 5 шагов до первых заказов →'),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => StoreBridge().openTargetDeliveryApp(),
                child: const Text('Скачать рабочее приложение', style: TextStyle(fontSize: 12)),
              ),
              TextButton(
                onPressed: _launchForm,
                child: const Text('Открыть анкету снова', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormatTile({
    required IconData icon,
    required String title,
    required String rate,
    required String badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEAE9E2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 24, color: AppColors.textPrimary),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F5EF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(badge, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  rate,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.feedbackSuccess),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
