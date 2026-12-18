import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../services/country_config_service.dart';
import '../../services/local_push_service.dart';
import '../../services/locale_service.dart';
import '../../services/rating_service.dart';
import '../../services/registration_helper.dart';
import '../../services/telemetry_service.dart';
import '../../store/store_bridge.dart';
import '../../theme/app_theme.dart';

/// 5-Step Post-Registration Conductor (built from the 7 Yandex Eda onboarding guides)
/// + 20-Day Window Diary (0 -> 5 -> 10 -> 25 -> 50 -> 100 orders).
class RoadmapTab extends StatefulWidget {
  final VoidCallback? onOpenProfile;
  final int? highlightStep;
  final void Function(String stepContext, String initialQuestion)? onAskAssistant;

  const RoadmapTab({
    super.key,
    this.onOpenProfile,
    this.highlightStep,
    this.onAskAssistant,
  });

  @override
  State<RoadmapTab> createState() => _RoadmapTabState();
}

class _RoadmapTabState extends State<RoadmapTab> {
  final LocaleService _locale = LocaleService();
  late int _expandedStep;

  static const _citiesQuick = [
    'Москва / МО (Курьерский центр)',
    'Санкт-Петербург (КЦ / ПВЗ)',
    'Екатеринбург (Курьерский центр)',
    'Новосибирск (Курьерский центр)',
    'Нижний Новгород (Курьерский центр)',
    'Краснодар (Курьерский центр)',
    'Другой город РФ (онлайн + ПВЗ)',
  ];

  static const _citizenshipLabels = {
    'rf': 'РФ (16+/18+)',
    'eaeu': 'ЕАЭС (КЗ/КГ/АМ/РБ)',
    'patent': 'Патент / РВП / ВНЖ',
    'student': 'Студент (только очно)',
  };

  @override
  void initState() {
    super.initState();
    _expandedStep = widget.highlightStep ?? 1;
    _locale.addListener(_onLocaleChanged);
  }

  @override
  void didUpdateWidget(covariant RoadmapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlightStep != null && widget.highlightStep != _expandedStep) {
      setState(() => _expandedStep = widget.highlightStep!);
    }
  }

  @override
  void dispose() {
    _locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  bool get _isOfflineHubCity {
    final city = _locale.selectedCity;
    if (city.isEmpty) return false;
    return city.contains('Курьерский центр') ||
        CountryConfigService().isOfflineCity(_locale.workCountry, city.split(' (').first);
  }

  String _docsChecklistForStatus(String group) {
    switch (group) {
      case 'eaeu':
        return '• Паспорт с регистрацией и ИНН\n'
            '• Миграционная карта (для граждан Беларуси не нужна)\n'
            '• СНИЛС и дактилоскопия (при наличии)';
      case 'patent':
        return '• Паспорт и регистрация в регионе доставок\n'
            '• Миграционная карта\n'
            '• Действующий патент с чеками оплаты (или РВП / ВНЖ)';
      case 'student':
        return '• Только ОЧНАЯ форма обучения (заочная не принимается без РВП/ВНЖ)\n'
            '• Паспорт (+ нотариальный перевод) и регистрация в регионе\n'
            '• Миграционная карта с целью «Учёба», справка из вуза с мокрой печатью, лицензия/аккредитация вуза, расписание';
      default:
        return '• Паспорт РФ с регистрацией (или с 16 лет — письменное согласие родителей в Москве/СПб/Казани)\n'
            '• ИНН (медкнижка при наличии, для старта не обязательна)';
    }
  }

  void _toggleStep(int step, bool value) {
    HapticFeedback.selectionClick();
    _locale.toggleConductorStep(step, value);
    TelemetryService().syncProgress(conductorStep: step);
    TelemetryService().trackEvent('conductor_step_toggled', {'step': step, 'done': value});
  }

  void _addOrders(int count) {
    HapticFeedback.mediumImpact();
    final before = _locale.totalOrders;
    _locale.addDiaryOrders(count);
    final after = before + count;
    LocalPushService().stopIfCdTargetReached(after);
    TelemetryService().trackEvent('diary_orders_added', {'delta': count, 'total': after});
    if ((before < 5 && after >= 5) || (before < 25 && after >= 25)) {
      RatingService().requestVictoryReview(
        context,
        triggerSource: 'diary_milestone_$after',
      );
    }
  }

  void _ask(String stepCtx, String q) {
    if (widget.onAskAssistant != null) {
      widget.onAskAssistant!(stepCtx, q);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _locale.totalOrders;
    final daysLeft = _locale.daysRemainingInWindow;
    final cityLabel = _locale.selectedCity.isEmpty ? 'Выбрать город (КЦ или ПВЗ)' : _locale.selectedCity;

    return Scaffold(
      backgroundColor: AppColors.bgWarm,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Мой путь · Проводник 0→100',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (widget.onOpenProfile != null)
            IconButton(
              icon: const Icon(PhosphorIconsRegular.user),
              onPressed: widget.onOpenProfile,
            ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // 1. 20-Day Window Milestone Card (0 -> 5 -> 10 -> 25 -> 50 -> 100)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.brandPrimary, width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Дневник 20-дневного окна',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Осталось $daysLeft дн.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.feedbackSuccess,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Выполнено доставок: $orders (вехи: 5 → 10 → 25 → 50 → 100)',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (orders / 100.0).clamp(0.03, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0xFFF2F1EB),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.brandPrimary),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _addOrders(1),
                        child: const Text('+1 заказ'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _addOrders(5),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandPrimary,
                          foregroundColor: Colors.black,
                          elevation: 0,
                        ),
                        child: const Text('+5 заказов'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. Two-tap Local Context Picker (No PII!) -> auto-branches KC vs PVZ
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEAE9E2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Настройка маршрута (без личных данных)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _citiesQuick.contains(_locale.selectedCity) ? _locale.selectedCity : null,
                  hint: Text(cityLabel, style: const TextStyle(fontSize: 13)),
                  isExpanded: true,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    filled: true,
                    fillColor: const Color(0xFFF7F6F1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: _citiesQuick
                      .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      _locale.setConductorContext(city: val);
                      TelemetryService().syncProgress(city: val);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _citizenshipLabels.entries.map((e) {
                    final selected = _locale.citizenshipGroup == e.key;
                    return ChoiceChip(
                      label: Text(e.value, style: const TextStyle(fontSize: 11)),
                      selected: selected,
                      selectedColor: AppColors.brandPrimary,
                      onSelected: (_) {
                        _locale.setConductorContext(citizenshipGroup: e.key);
                        TelemetryService().syncProgress(citizenshipGroup: e.key);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (!_locale.isPostRegistration)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ElevatedButton(
                onPressed: () => RegistrationHelper.startRegistration(
                  context,
                  targetCountry: _locale.workCountry,
                  skipCountrySheet: true,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPrimary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Сначала заполнить анкету (2 мин) →'),
              ),
            ),

          // 3. Five Interactive Steps (turning 7 KB articles into clear checkpoints)
          _buildStepCard(
            step: 1,
            title: '1. Установите рабочее приложение',
            subtitle: 'Входите строго по номеру из анкеты и выключите VPN',
            body: '• Откройте карточку приложения под ваш стор (кнопка ниже).\n'
                '• Авторизуйтесь тем же телефоном, который вводили в анкете — иначе профиль создастся заново без привязки.',
            primaryBtnLabel: 'Скачать / открыть рабочее приложение',
            onPrimaryTap: () => StoreBridge().openTargetDeliveryApp(),
            stepContext: 'step_1_install',
            askPrompt: 'Не могу скачать или войти в рабочее приложение',
          ),

          _buildStepCard(
            step: 2,
            title: '2. Обучение и «Мой налог» за 1 минуту',
            subtitle: 'Или подключение по ГПХ через курьерскую службу',
            body: '1. Пройдите короткое видеообучение внутри приложения (если не грузится — отключите VPN).\n'
                '2. Для РФ: откройте «Мой налог» → вкладка «Прочее» → «Партнёры» → разрешите сервис доставки.\n'
                '3. Если самозанятость не подходит — выберите оформление по ГПХ через партнёрскую курьерскую службу.',
            stepContext: 'step_2_nalog',
            askPrompt: 'Как привязать Мой налог или подключиться по ГПХ?',
          ),

          _buildStepCard(
            step: 3,
            title: _isOfflineHubCity
                ? '3. Документы и Курьерский центр (КЦ)'
                : '3. Фотоконтроль паспорта и ПВЗ Маркета',
            subtitle: _isOfflineHubCity
                ? 'В вашем городе выдача экипировки в Курьерском центре'
                : 'Онлайн-оформление + выдача термокороба без залога в ПВЗ',
            body: '${_docsChecklistForStatus(_locale.citizenshipGroup)}\n\n'
                '${_isOfflineHubCity ? "• Приходите с оригиналами документов в выбранный Курьерский центр — проверка и выдача термокороба без залога занимают ~15 минут." : "• В приложении: Профиль → Диагностика → Фотоконтроль паспорта (3 фото: основной разворот, регистрация, селфи с паспортом — без вспышки, очков и головного убора).\n• После одобрения заберите термокороб без залога в ближайшем ПВЗ Яндекс Маркета."}',
            stepContext: 'step_3_docs_photo',
            askPrompt: 'Помоги с документами или фотоконтролем паспорта',
          ),

          _buildStepCard(
            step: 4,
            title: '4. Первый плановый слот и пиковые часы',
            subtitle: 'Как спокойно закрыть первые 5 доставок в первый вечер',
            body: '• Выбирайте плановый слот (у него выше приоритет заказов, чем у свободного выхода).\n'
                '• Лучшее время с максимальным спросом: 11:30–14:30 и 18:00–21:30, особенно Пт–Вс.\n'
                '• За 2–3 часа вечером легко выполнить первые 5 доставок и двигаться дальше к 50–100 заказам.',
            stepContext: 'step_4_first_slot',
            askPrompt: 'Как выбрать первый слот и выйти на линию?',
          ),

          _buildStepCard(
            step: 5,
            title: '5. Разгон до 50–100 заказов за 20 дней',
            subtitle: 'Правило 60+7 дней, дневник и поддержка',
            body: '• Отмечайте каждую смену в Дневнике выше, чтобы контролировать темп в 20-дневном окне.\n'
                '• Ведите короткие вечерние слоты в пик для максимальной ставки за час.',
            stepContext: 'step_5_diary',
            askPrompt: 'Как спланировать 50–100 заказов за 20 дней?',
          ),
        ],
      ),
    );
  }

  Widget _buildStepCard({
    required int step,
    required String title,
    required String subtitle,
    required String body,
    required String stepContext,
    required String askPrompt,
    String? primaryBtnLabel,
    VoidCallback? onPrimaryTap,
  }) {
    final isDone = _locale.isConductorStepDone(step);
    final isExpanded = _expandedStep == step;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isExpanded ? AppColors.brandPrimary : const Color(0xFFEAE9E2),
          width: isExpanded ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        children: [
          ListTile(
            onTap: () => setState(() => _expandedStep = isExpanded ? 0 : step),
            leading: Checkbox(
              value: isDone,
              activeColor: AppColors.feedbackSuccess,
              onChanged: (v) => _toggleStep(step, v ?? false),
            ),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                decoration: isDone ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            trailing: Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 12),
                  Text(body, style: const TextStyle(fontSize: 13, height: 1.45, color: AppColors.textPrimary)),
                  if (primaryBtnLabel != null && onPrimaryTap != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: onPrimaryTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandPrimary,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(primaryBtnLabel),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _ask(stepContext, askPrompt),
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: const Text('Застрял на этом шаге? Спросить наставника →'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
