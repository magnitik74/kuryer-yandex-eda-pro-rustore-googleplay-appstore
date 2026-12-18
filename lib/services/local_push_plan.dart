/// Pure, deterministic planner for the 2-track aggressive local push strategy (v5.2):
/// - Track A (Pre-registration): 7 pushes over 5 days for users who haven't tapped CTA yet.
/// - Track B (20-day CD-20 marathon): 38 unique pushes across Days 0..20 after first CTA tap.
///
/// Guarantees:
/// - Strict daytime window 09:30..20:30 in true device local time (ZERO night pushes).
/// - Minimum 90-minute spacing if relative pushes clamp onto the next morning.
/// - Zero system emojis, zero banned words, RF vs CIS localized copy.
class ScheduledPushItem {
  final int id;
  final DateTime localFireTime;
  final String title;
  final String body;
  final String payload;

  const ScheduledPushItem({
    required this.id,
    required this.localFireTime,
    required this.title,
    required this.body,
    required this.payload,
  });
}

class LocalPushPlan {
  LocalPushPlan._();

  static const int dayStartMinutes = 9 * 60 + 30; // 09:30
  static const int dayEndMinutes = 20 * 60 + 30; // 20:30
  static const int preRegIdBase = 300;
  static const int marathonIdBase = 100;
  static const int cdTargetOrders = 20;

  /// Clamps any local [DateTime] strictly into 09:30..20:30 local device time.
  /// Deterministic minute jitter (0..18 min) avoids robotic exact-hour bursts.
  static DateTime clampToDaytimeWindow(DateTime localTime, {int jitterSeed = 0}) {
    final minutesOfDay = localTime.hour * 60 + localTime.minute;
    final jitter = jitterSeed.abs() % 19; // 09:30..09:48

    if (minutesOfDay < dayStartMinutes) {
      return DateTime(
        localTime.year,
        localTime.month,
        localTime.day,
        9,
        30 + jitter,
      );
    }
    if (minutesOfDay > dayEndMinutes) {
      final nextDay = DateTime(localTime.year, localTime.month, localTime.day + 1);
      return DateTime(
        nextDay.year,
        nextDay.month,
        nextDay.day,
        9,
        30 + jitter,
      );
    }
    return localTime;
  }

  /// Ensures sequential pushes never pile up at the exact same timestamp after clamping.
  static DateTime _ensureMinSpacing(DateTime candidate, DateTime? previous, {int seed = 0}) {
    var adjusted = clampToDaytimeWindow(candidate, jitterSeed: seed);
    if (previous != null) {
      final minAllowed = previous.add(const Duration(minutes: 90));
      if (adjusted.isBefore(minAllowed)) {
        adjusted = clampToDaytimeWindow(minAllowed, jitterSeed: seed + 5);
      }
    }
    return adjusted;
  }

  static DateTime _atDayOffset(DateTime baseLocal, int dayOffset, int hour, int minute) {
    return DateTime(
      baseLocal.year,
      baseLocal.month,
      baseLocal.day + dayOffset,
      hour,
      minute,
    );
  }

  /// Track A: 7 pushes over 5 days to convert installs into registration clicks.
  static List<ScheduledPushItem> buildPreRegistrationPlan({
    required DateTime nowLocal,
    bool testFastIntervals = false,
  }) {
    final specs = <({
      DateTime rawTime,
      String title,
      String body,
      String payload,
    })>[
      (
        rawTime: nowLocal.add(const Duration(minutes: 45)),
        title: 'Курьер PRO Еда',
        body: 'Прикинули доход в калькуляторе? Заявка занимает 3 минуты — слоты открыты уже сегодня.',
        payload: 'open_home',
      ),
      (
        rawTime: nowLocal.add(const Duration(hours: 4)),
        title: 'Свободный график',
        body: 'Выбирайте смены от 2 часов в день — успеете оформиться до вечернего пика.',
        payload: 'open_home',
      ),
      (
        rawTime: _atDayOffset(nowLocal, 1, 10, 30),
        title: 'Старт без вложений',
        body: 'Термокороб и экипировка выдаются бесплатно и без залога — проверьте условия в вашем городе.',
        payload: 'open_home',
      ),
      (
        rawTime: _atDayOffset(nowLocal, 1, 18, 0),
        title: 'Вечерние доставки',
        body: 'Самый плотный спрос вечером с 18:00 — начните оформление, чтобы не упускать заказы.',
        payload: 'open_home',
      ),
      (
        rawTime: _atDayOffset(nowLocal, 2, 12, 0),
        title: 'Есть вопросы по старту?',
        body: 'Не уверены по документам или графику — Помощник в приложении ответит за 10 секунд.',
        payload: 'open_curator',
      ),
      (
        rawTime: _atDayOffset(nowLocal, 3, 18, 0),
        title: 'Выбирайте свой формат',
        body: 'Пешком, на велосипеде или авто в любимом районе — заполните анкету за 3 минуты.',
        payload: 'open_home',
      ),
      (
        rawTime: _atDayOffset(nowLocal, 5, 11, 30),
        title: 'Слоты открыты сегодня',
        body: 'Проверьте расчёт дохода в своём городе и начните путь к первым выплатам.',
        payload: 'open_calculator',
      ),
    ];

    final items = <ScheduledPushItem>[];
    DateTime? prev;
    for (int i = 0; i < specs.length; i++) {
      final spec = specs[i];
      final fireAt = testFastIntervals
          ? nowLocal.add(Duration(minutes: i + 1))
          : _ensureMinSpacing(spec.rawTime, prev, seed: i * 3 + 1);
      prev = fireAt;
      if (fireAt.isAfter(nowLocal.add(const Duration(seconds: 20)))) {
        items.add(ScheduledPushItem(
          id: preRegIdBase + i,
          localFireTime: fireAt,
          title: spec.title,
          body: spec.body,
          payload: spec.payload,
        ));
      }
    }
    return items;
  }

  /// Track B: 38 unique pushes across the full 20-day CD-20 activation window.
  /// Filters out already-elapsed items when re-synced mid-campaign so Day 0 never replays.
  static List<ScheduledPushItem> buildTwentyDayMarathonPlan({
    required DateTime campaignStartLocal,
    required DateTime nowLocal,
    required String country,
    bool testFastIntervals = false,
  }) {
    final bool isCis = country.toLowerCase() != 'ru';

    final specs = <({
      DateTime rawTime,
      String title,
      String body,
      String payload,
    })>[
      // --- Days 0..3: Hot activation & drop-off recovery (10 pushes) ---
      (
        rawTime: campaignStartLocal.add(const Duration(minutes: 20)),
        title: 'Не пришла СМС?',
        body: 'Если код не пришёл или страница зависла — выключите VPN и вернитесь, шаг анкеты сохранён.',
        payload: 'resume_cabinet',
      ),
      (
        rawTime: campaignStartLocal.add(const Duration(hours: 2)),
        title: 'Анкета сохранена',
        body: 'Завершите регистрацию за 2 минуты с того же места — вводить данные заново не нужно.',
        payload: 'resume_cabinet',
      ),
      (
        rawTime: campaignStartLocal.add(const Duration(hours: 5)),
        title: 'Дожми заявку сегодня',
        body: 'Закончите оформление сейчас, чтобы уже завтра открыть доступ к свободным слотам.',
        payload: 'resume_cabinet',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 1, 10, 30),
        title: isCis ? 'Звонок оператора' : 'Связка с «Мой налог»',
        body: isCis
            ? 'Держите телефон под рукой: оператор позвонит для подтверждения анкеты и активации профиля.'
            : 'Установите рабочее приложение и привяжите статус самозанятого за 1 минуту для частых выплат.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 1, 14, 30),
        title: 'Помощь с фотоконтролем',
        body: 'Возник вопрос по проверке документов или входу? Откройте Помощника — решим за минуту.',
        payload: 'open_curator',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 1, 18, 15),
        title: 'Готовность к первому слоту',
        body: 'Закройте оставшиеся шаги сегодня вечером, чтобы завтра спокойно выйти на первую смену.',
        payload: 'resume_cabinet',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 2, 10, 30),
        title: 'Термокороб без залога',
        body: 'Экипировка и термокороб выдаются бесплатно — проверьте ближайший пункт выдачи.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 2, 18, 0),
        title: 'Чеклист перед визитом',
        body: 'Список документов и порядок получения сумки уже собраны во вкладке «Мой путь».',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 3, 11, 0),
        title: 'Заберите сумку сегодня',
        body: 'Как только экипировка на руках, можно сразу бронировать удобный слот в своём районе.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 3, 18, 15),
        title: 'Самый важный шаг — первый слот',
        body: 'Возьмите короткий слот на 2 часа рядом с домом — первые заказы даются легче всего.',
        payload: 'open_roadmap',
      ),

      // --- Days 4..15: Daily momentum & order ramp-up (18 pushes) ---
      (
        rawTime: _atDayOffset(campaignStartLocal, 4, 11, 30),
        title: 'Первые 5 доставок',
        body: 'Прошло 4 дня с заявки — закройте первые 5 заказов за один удобный вечерний слот.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 4, 18, 0),
        title: 'Вечерний пик 18:00–21:30',
        body: 'Лучшее время дня для быстрого старта: много заказов рядом и минимум простоев.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 5, 12, 0),
        title: 'Нужна подсказка по старту?',
        body: 'Если застряли на любом этапе оформления или слотов — напишите Помощнику, разберём по шагам.',
        payload: 'open_curator',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 6, 11, 0),
        title: 'Удобный слот на 2–3 часа',
        body: 'Не обязательно выходить на целый день — короткая смена днём уже двигает к цели.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 6, 17, 45),
        title: 'Плотный вечерний спрос',
        body: 'Вечером заказов больше всего — отличный момент набрать доставки в привычном районе.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 7, 12, 0),
        title: 'Неделя позади',
        body: 'Проверьте свой прогресс во вкладке «Мой путь» и отметьте пройденные шаги запуска.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 8, 11, 30),
        title: 'Осталось 12 дней старта',
        body: 'Пара коротких слотов на этой неделе заметно приблизит к закрытию стартовой цели.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 8, 18, 0),
        title: 'Доставляйте у дома',
        body: 'В знакомом районе маршруты короче, а количество доставок за час заметно выше.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 9, 12, 30),
        title: 'Обеденное окно 12:00–15:00',
        body: 'Днём в обед стабильный поток заказов и спокойнее на дорогах — проверьте доступные слоты.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 10, 11, 0),
        title: 'Экватор: 10 дней в запасе',
        body: 'Ровно половина стартового окна позади — самое время ускориться и взять пару смен.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 10, 18, 0),
        title: 'Вечерняя смена сегодня',
        body: 'Даже 2 часа вечером в пик дают хороший прирост по числу выполненных заказов.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 11, 12, 0),
        title: 'Отметьте прогресс в дневнике',
        body: 'Загляните в «Мой путь» и зафиксируйте выполненные доставки — так проще планировать финиш.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 12, 11, 30),
        title: 'Осталось 8 дней старта',
        body: 'Спланируйте 3 удобных слота на ближайшие дни, чтобы спокойно закрыть цель без спешки.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 12, 17, 45),
        title: 'Легко совмещать с делами',
        body: 'Вечерний слот после работы или учёбы — простой способ добрать нужные заказы сегодня.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 13, 12, 0),
        title: 'Ровно неделя до финиша',
        body: 'Осталось 7 дней стартового периода — проверьте расписание и заберите удобные слоты.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 14, 11, 0),
        title: 'До конца окна 6 дней',
        body: 'Держите ровный ритм: несколько коротких выходов подряд уверенно закроют план.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 14, 18, 0),
        title: 'Пик заказов начинается',
        body: 'Вечерний поток уже набирает обороты — отличный момент выйти в ближайший район.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 15, 11, 30),
        title: 'Осталось 5 дней старта',
        body: 'Финальная неделя стартового периода: успеете уверенно закрыть цель за пару смен.',
        payload: 'open_roadmap',
      ),

      // --- Days 16..20: Final CD-20 countdown (10 pushes, 2/day) ---
      (
        rawTime: _atDayOffset(campaignStartLocal, 16, 10, 30),
        title: 'Осталось 4 дня старта',
        body: 'До конца 20-дневного периода 4 дня — выберите удобный слот на сегодня заранее.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 16, 17, 45),
        title: '4 дня в запасе: вечерний пик',
        body: 'Вечерняя смена сегодня поможет заметно сократить дистанцию до полной цели.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 17, 10, 30),
        title: 'Осталось 3 дня',
        body: 'Распланируйте слоты на ближайшие 3 дня, чтобы закрыть все оставшиеся доставки.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 17, 17, 45),
        title: 'Вечернее окно открыто',
        body: 'До финиша 3 дня — закройте дополнительные заказы сегодня в удобном районе.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 18, 10, 30),
        title: 'Финишная прямая: 2 дня',
        body: 'До завершения 20-дневного окна осталось 2 дня — не сбавляйте темп сегодня.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 18, 17, 45),
        title: 'Два дня до завершения',
        body: 'Вечерний поток заказов уже идёт — выйдите на пару часов и приблизьте финиш.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 19, 10, 30),
        title: 'Завтра последний день',
        body: 'Остались сутки до закрытия 20-дневного периода — успейте взять слот сегодня.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 19, 17, 45),
        title: 'Последний вечер перед финалом',
        body: 'Доберите недостающие доставки в вечерний пик, чтобы завтра не торопиться.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 20, 10, 30),
        title: 'Последний день старта',
        body: 'Сегодня 20-й день стартового окна — выйдите на слот, чтобы закрыть все цели.',
        payload: 'open_roadmap',
      ),
      (
        rawTime: _atDayOffset(campaignStartLocal, 20, 17, 30),
        title: 'Финальный вечер старта',
        body: 'Успейте завершить оставшиеся доставки сегодня до конца дня.',
        payload: 'open_roadmap',
      ),
    ];

    final items = <ScheduledPushItem>[];
    DateTime? prev;
    for (int i = 0; i < specs.length; i++) {
      final spec = specs[i];
      final fireAt = testFastIntervals
          ? nowLocal.add(Duration(minutes: i + 1))
          : _ensureMinSpacing(spec.rawTime, prev, seed: i * 5 + 2);
      prev = fireAt;
      if (fireAt.isAfter(nowLocal.add(const Duration(seconds: 20)))) {
        items.add(ScheduledPushItem(
          id: marathonIdBase + i,
          localFireTime: fireAt,
          title: spec.title,
          body: spec.body,
          payload: spec.payload,
        ));
      }
    }
    return items;
  }
}
