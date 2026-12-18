import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'local_push_plan.dart';
import 'locale_service.dart';

class LocalPushService {
  static final LocalPushService _instance = LocalPushService._internal();
  factory LocalPushService() => _instance;
  LocalPushService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const String prefPushesEnabled = 'local_pushes_enabled';
  static const String prefMarathonStartedAtMs = 'reg_push_campaign_started_at';
  static const String prefPreRegScheduled = 'pre_reg_push_scheduled_v52';

  // Флаг для тестирования: если true, интервал будет 1 минута, иначе реальное 20-дневное расписание.
  static const bool kTestPushIntervals = false;

  bool _isInitialized = false;
  final StreamController<String> _tapPayloadController = StreamController<String>.broadcast();
  String? _pendingTapPayload;

  Stream<String> get onNotificationTap => _tapPayloadController.stream;

  /// Consumes an initial notification tap payload if the app was launched from a push.
  String? takePendingTapPayload() {
    final p = _pendingTapPayload;
    _pendingTapPayload = null;
    return p;
  }

  Future<void> init() async {
    if (kIsWeb || _isInitialized) return;

    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload?.trim();
        if (payload != null && payload.isNotEmpty) {
          _pendingTapPayload = payload;
          _tapPayloadController.add(payload);
        }
      },
    );

    try {
      final launchDetails = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload?.trim();
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _pendingTapPayload = launchPayload;
      }
    } catch (_) {}

    // Создание системного канала уведомлений высокой важности на Android 8+
    try {
      final androidImplementation = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        const AndroidNotificationChannel channel = AndroidNotificationChannel(
          'funnel_channel_id',
          'Напоминания о слотах',
          description: 'Напоминания куратора о регистрации, экипировке и стартовых целях',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );
        await androidImplementation.createNotificationChannel(channel);
      }
    } catch (e) {
      debugPrint('LocalPushService: channel creation error: $e');
    }

    _isInitialized = true;
  }

  /// Явный запрос разрешений на уведомления для Android 13+ и iOS
  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;

    bool granted = false;
    try {
      final androidImplementation = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        final androidGranted = await androidImplementation.requestNotificationsPermission();
        granted = androidGranted ?? false;
      }

      final iosImplementation = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosImplementation != null) {
        final iosGranted = await iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        granted = iosGranted ?? false;
      }
    } catch (e) {
      debugPrint('LocalPushService: permission request error: $e');
    }
    return granted;
  }

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefPushesEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Enables or disables local reminders (from Profile screen toggle).
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefPushesEnabled, enabled);
    if (!enabled) {
      await cancelAllNotifications();
      return;
    }
    await ensureActiveCampaignScheduled();
  }

  /// Auto-stops remaining marathon pushes once candidate reaches 20+ orders.
  Future<void> stopIfCdTargetReached(int totalOrders) async {
    if (totalOrders >= LocalPushPlan.cdTargetOrders) {
      await cancelAllNotifications();
    }
  }

  /// Мгновенная отправка пуша на экран без задержек (Heads-up banner)
  Future<void> showInstantPush({
    int id = 0,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    try {
      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          'funnel_channel_id',
          'Напоминания о слотах',
          channelDescription: 'Напоминания куратора о регистрации, экипировке и стартовых целях',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );
      await flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        details,
        payload: payload,
      );
      debugPrint('LocalPushService: instant push sent successfully (id: $id)');
    } catch (e) {
      debugPrint('LocalPushService: failed to send instant push: $e');
    }
  }

  /// Тестовый мгновенный пуш (из debug-меню Профиля)
  Future<void> sendWelcomeNotification() async {
    if (kIsWeb) return;
    try {
      Future.delayed(const Duration(seconds: 2), () async {
        await showInstantPush(
          id: 999,
          title: 'Курьер PRO Еда',
          body: 'Загляните в калькулятор, чтобы рассчитать доход в своём городе и выбрать удобные слоты.',
          payload: 'open_calculator',
        );
      });
      debugPrint('LocalPushService: welcome instant push queued (+2s)');
    } catch (e) {
      debugPrint('LocalPushService: failed to queue welcome push: $e');
    }
  }

  Future<void> cancelAllNotifications() async {
    if (kIsWeb) return;
    try {
      await flutterLocalNotificationsPlugin.cancelAll();
    } catch (e) {
      debugPrint('LocalPushService: cancelAll error: $e');
    }
  }

  /// Called on MainScreen startup after push permissions:
  /// - If CD-20 already achieved -> does nothing.
  /// - If 20-day marathon already started -> refreshes remaining days without resetting Day 0.
  /// - Otherwise schedules Track A (7 pre-registration pushes over 5 days).
  Future<void> ensureActiveCampaignScheduled() async {
    if (kIsWeb) return;
    if (!await isEnabled()) return;
    if (LocaleService().totalOrders >= LocalPushPlan.cdTargetOrders) return;

    final prefs = await SharedPreferences.getInstance();
    final startedMs = prefs.getInt(prefMarathonStartedAtMs) ?? 0;
    if (startedMs > 0) {
      await scheduleCuratorFollowUps();
      return;
    }

    final alreadyScheduled = prefs.getBool(prefPreRegScheduled) ?? false;
    if (alreadyScheduled) return;

    await cancelAllNotifications();
    final items = LocalPushPlan.buildPreRegistrationPlan(
      nowLocal: DateTime.now(),
      testFastIntervals: kTestPushIntervals,
    );
    await _scheduleBatch(items);
    await prefs.setBool(prefPreRegScheduled, true);
  }

  /// Starts (or continues without resetting Day 0!) the 38-push 20-day CD-20 marathon
  /// when the candidate taps "Оформиться".
  Future<void> scheduleCuratorFollowUps({bool forceResetStart = false}) async {
    if (kIsWeb) return;
    if (!await isEnabled()) return;
    if (LocaleService().totalOrders >= LocalPushPlan.cdTargetOrders) {
      await cancelAllNotifications();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    int startedMs = prefs.getInt(prefMarathonStartedAtMs) ?? 0;
    if (forceResetStart || startedMs <= 0) {
      startedMs = now.millisecondsSinceEpoch;
      await prefs.setInt(prefMarathonStartedAtMs, startedMs);
    }

    await cancelAllNotifications();

    final campaignStartLocal = DateTime.fromMillisecondsSinceEpoch(startedMs);
    final items = LocalPushPlan.buildTwentyDayMarathonPlan(
      campaignStartLocal: campaignStartLocal,
      nowLocal: now,
      country: LocaleService().workCountry,
      testFastIntervals: kTestPushIntervals,
    );
    await _scheduleBatch(items);
  }

  /// Backwards-compatible wrapper that keeps the active 20-day marathon intact.
  Future<void> scheduleStagePushes(int stage) async {
    await scheduleCuratorFollowUps();
  }

  Future<void> _scheduleBatch(List<ScheduledPushItem> items) async {
    for (final item in items) {
      // Convert true local DateTime -> exact UTC epoch instant so device timezone offset is always exact.
      final tzFireTime = tz.TZDateTime.fromMillisecondsSinceEpoch(
        tz.UTC,
        item.localFireTime.toUtc().millisecondsSinceEpoch,
      );
      await _scheduleNotification(
        id: item.id,
        title: item.title,
        body: item.body,
        payload: item.payload,
        scheduledDate: tzFireTime,
      );
    }
  }

  Future<void> _scheduleNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    String? payload,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'funnel_channel_id',
        'Напоминания о слотах',
        channelDescription: 'Напоминания куратора о регистрации, экипировке и стартовых целях',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        enableVibration: true,
        playSound: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    try {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      debugPrint('LocalPushService: error scheduling notification #$id: $e');
    }
  }
}
