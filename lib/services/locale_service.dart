import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../localization/app_strings.dart';
import 'country_config_service.dart';
import 'telemetry_service.dart';

class LocaleService extends ChangeNotifier {
  static final LocaleService _instance = LocaleService._internal();
  factory LocaleService() => _instance;
  LocaleService._internal();

  String _currentLang = 'ru';
  String _workCountry = 'ru'; // ru, kz, uz, kg, by
  String _userName = '';
  String _userPhone = '';
  String _phoneDialCode = '+7';
  String _courierType = 'walk'; // auto, walk, moto, bike
  bool _hasCompletedOnboarding = false;
  bool _hasRegisteredCabinet = false;
  bool _isInitialized = false;
  int _curatorStage = 1; // 1: Анкета, 2: Мой налог, 3: ЦД, 4: Слот, 5: Бонус
  String _leadWebViewStage = 'not_started'; // not_started, phone_started, personal_data, courier_type, download_qr
  int _regCompletedAtMs = 0;
  String _selectedCity = '';
  String _citizenshipGroup = 'rf'; // rf, eaeu, patent, student
  int _conductorDoneMask = 0; // bitmask of steps 1..5
  int _totalOrders = 0;

  String get currentLang => _currentLang;
  String get workCountry => _workCountry;
  String get userName => _userName;
  String get userPhone => _userPhone;
  String get phoneDialCode => _phoneDialCode;
  String get courierType => _courierType;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get hasRegisteredCabinet => _hasRegisteredCabinet;
  bool get isInitialized => _isInitialized;
  int get curatorStage => _curatorStage;
  String get leadWebViewStage => _leadWebViewStage;
  int get regCompletedAtMs => _regCompletedAtMs;
  String get selectedCity => _selectedCity;
  String get citizenshipGroup => _citizenshipGroup;
  int get conductorDoneMask => _conductorDoneMask;
  int get totalOrders => _totalOrders;

  bool get isPostRegistration =>
      _leadWebViewStage == 'personal_data' ||
      _leadWebViewStage == 'courier_type' ||
      _leadWebViewStage == 'download_qr' ||
      _regCompletedAtMs > 0;

  bool get isProfileCreated => _hasRegisteredCabinet || (_userName.isNotEmpty && _userPhone.isNotEmpty);

  int get daysRemainingInWindow {
    if (_regCompletedAtMs <= 0) return 20;
    final elapsedDays =
        ((DateTime.now().millisecondsSinceEpoch - _regCompletedAtMs) / (1000 * 60 * 60 * 24)).floor();
    final left = 20 - elapsedDays;
    return left < 0 ? 0 : (left > 20 ? 20 : left);
  }

  bool isConductorStepDone(int step) => (_conductorDoneMask & (1 << step)) != 0;

  String tr(String key) => AppStrings.get(key, _currentLang);

  Future<void> init() async {
    if (_isInitialized) return;
    await CountryConfigService().loadAll();
    final prefs = await SharedPreferences.getInstance();

    // 1. Language detection
    final savedLang = prefs.getString('app_lang');
    if (savedLang != null) {
      _currentLang = savedLang;
    } else {
      // Auto-detect from system locale
      final systemLocale = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
      if (['ru', 'uz', 'kg', 'kz', 'tg'].contains(systemLocale)) {
        _currentLang = systemLocale;
      } else {
        _currentLang = 'ru';
      }
    }

    // 2. Profile & work country
    _workCountry = prefs.getString('work_country') ?? prefs.getString('countryId') ?? 'ru';
    _userName = prefs.getString('user_name') ?? '';
    _userPhone = prefs.getString('user_phone') ?? '';
    _phoneDialCode = prefs.getString('phone_dial_code') ?? '+7';
    _courierType = prefs.getString('courier_type') ?? 'walk';
    _hasCompletedOnboarding = prefs.getBool('onboarding_completed') ?? false;
    _hasRegisteredCabinet = prefs.getBool('cabinet_registered') ?? false;

    _curatorStage = prefs.getInt('curator_stage') ?? prefs.getInt('roadmap_step') ?? 1;
    _leadWebViewStage = prefs.getString('lead_webview_stage') ?? 'not_started';
    _regCompletedAtMs = prefs.getInt('reg_completed_at_ms') ?? 0;
    _selectedCity = prefs.getString('selected_city') ?? '';
    _citizenshipGroup = prefs.getString('citizenship_group') ?? 'rf';
    _conductorDoneMask = prefs.getInt('conductor_done_mask') ?? 0;
    _totalOrders = prefs.getInt('diary_total_orders') ?? 0;

    // If username and phone exist, cabinet is considered registered
    if (_userName.isNotEmpty && _userPhone.isNotEmpty) {
      _hasRegisteredCabinet = true;
    }

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setCuratorStage(int stage) async {
    _curatorStage = stage;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('curator_stage', stage);
    await prefs.setInt('roadmap_step', stage);
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    _currentLang = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_lang', lang);
    if (['ru', 'uz', 'kg', 'kz'].contains(lang)) {
      _workCountry = lang;
      await prefs.setString('work_country', lang);
      await prefs.setString('countryId', lang);
      switch (lang) {
        case 'uz':
          _phoneDialCode = '+998';
          break;
        case 'kg':
          _phoneDialCode = '+996';
          break;
        case 'kz':
          _phoneDialCode = '+7';
          break;
        case 'ru':
        default:
          _phoneDialCode = '+7';
          break;
      }
      await prefs.setString('phone_dial_code', _phoneDialCode);
    }
    notifyListeners();
  }

  Future<void> setWorkCountry(String country) async {
    _workCountry = country;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('work_country', country);
    await prefs.setString('countryId', country);
    if (['ru', 'uz', 'kg', 'kz'].contains(country)) {
      _currentLang = country;
      await prefs.setString('app_lang', country);
    }
    switch (country) {
      case 'uz':
        _phoneDialCode = '+998';
        break;
      case 'kg':
        _phoneDialCode = '+996';
        break;
      case 'kz':
        _phoneDialCode = '+7';
        break;
      case 'by':
        _phoneDialCode = '+375';
        break;
      case 'ru':
      default:
        _phoneDialCode = '+7';
        break;
    }
    await prefs.setString('phone_dial_code', _phoneDialCode);
    notifyListeners();
  }

  Future<void> setCourierType(String type) async {
    _courierType = type;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('courier_type', type);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _hasCompletedOnboarding = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    notifyListeners();
  }

  Future<void> registerCabinet({
    required String name,
    required String phone,
    required String dialCode,
  }) async {
    _userName = name;
    _userPhone = phone;
    _phoneDialCode = dialCode;
    _hasRegisteredCabinet = true;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('user_phone', phone);
    await prefs.setString('phone_dial_code', dialCode);
    await prefs.setBool('cabinet_registered', true);
    notifyListeners();
  }

  Future<void> setCourierType(String type) async {
    _courierType = type;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('courier_type', type);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _hasCompletedOnboarding = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    notifyListeners();
  }

  Future<void> syncLeadStatusFromServer() async {
    final data = await TelemetryService().fetchLeadStatus();
    if (data == null) return;
    bool changed = false;
    final prefs = await SharedPreferences.getInstance();

    final serverOrders = (data['orders_count'] as num?)?.toInt();
    if (serverOrders != null && serverOrders > _totalOrders) {
      _totalOrders = serverOrders;
      await prefs.setInt('diary_total_orders', _totalOrders);
      changed = true;
    }

    final stage = data['webview_stage']?.toString();
    if (stage != null && stage.isNotEmpty && stage != 'not_started' && _leadWebViewStage == 'not_started') {
      _leadWebViewStage = stage;
      await prefs.setString('lead_webview_stage', stage);
      if (_regCompletedAtMs == 0) {
        _regCompletedAtMs = DateTime.now().millisecondsSinceEpoch;
        await prefs.setInt('reg_completed_at_ms', _regCompletedAtMs);
      }
      changed = true;
    }

    if (changed) notifyListeners();
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
    required String dialCode,
    required String country,
    String? courierType,
  }) async {
    _userName = name;
    _userPhone = phone;
    _phoneDialCode = dialCode;
    _workCountry = country;
    _hasRegisteredCabinet = name.isNotEmpty && phone.isNotEmpty;
    if (courierType != null) {
      _courierType = courierType;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('user_phone', phone);
    await prefs.setString('phone_dial_code', dialCode);
    await prefs.setString('work_country', country);
    await prefs.setString('countryId', country);
    await prefs.setBool('cabinet_registered', _hasRegisteredCabinet);
    if (courierType != null) {
      await prefs.setString('courier_type', courierType);
    }

    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_name');
    await prefs.remove('user_phone');
    await prefs.remove('phone_dial_code');
    await prefs.remove('cabinet_registered');

    _userName = '';
    _userPhone = '';
    _phoneDialCode = '+7';
    _hasRegisteredCabinet = false;

    notifyListeners();
  }

  Future<void> setLeadWebViewStage(String stage) async {
    _leadWebViewStage = stage;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lead_webview_stage', stage);
    if ((stage == 'personal_data' || stage == 'courier_type' || stage == 'download_qr') &&
        _regCompletedAtMs == 0) {
      _regCompletedAtMs = DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt('reg_completed_at_ms', _regCompletedAtMs);
    }
    notifyListeners();
  }

  Future<void> setConductorContext({String? city, String? citizenshipGroup}) async {
    final prefs = await SharedPreferences.getInstance();
    if (city != null) {
      _selectedCity = city;
      await prefs.setString('selected_city', city);
    }
    if (citizenshipGroup != null) {
      _citizenshipGroup = citizenshipGroup;
      await prefs.setString('citizenship_group', citizenshipGroup);
    }
    notifyListeners();
  }

  Future<void> toggleConductorStep(int step, bool done) async {
    if (done) {
      _conductorDoneMask |= (1 << step);
    } else {
      _conductorDoneMask &= ~(1 << step);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('conductor_done_mask', _conductorDoneMask);
    notifyListeners();
  }

  Future<void> addDiaryOrders(int delta) async {
    _totalOrders = (_totalOrders + delta).clamp(0, 5000);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('diary_total_orders', _totalOrders);
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    // 1. Delete server-side lead, events, and chat logs on eda-core VPS
    await TelemetryService().deleteServerData();

    // 2. Wipe all local v5.0.0 preferences, chat history, diary, and WebView resume keys
    final prefs = await SharedPreferences.getInstance();
    const keysToRemove = <String>[
      'user_name',
      'user_phone',
      'phone_dial_code',
      'work_country',
      'countryId',
      'onboarding_completed',
      'cabinet_registered',
      'courier_type',
      'roadmap_step',
      'curator_stage',
      'lead_webview_stage',
      'reg_completed_at_ms',
      'selected_city',
      'citizenship_group',
      'conductor_done_mask',
      'diary_total_orders',
      'curator_chat_history_v2',
      'active_webview_url',
      'active_webview_ts',
      'rating_prompt_shown_v5',
    ];
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }

    _userName = '';
    _userPhone = '';
    _phoneDialCode = '+7';
    _workCountry = 'ru';
    _courierType = 'walk';
    _hasCompletedOnboarding = false;
    _hasRegisteredCabinet = false;
    _curatorStage = 1;
    _leadWebViewStage = 'not_started';
    _regCompletedAtMs = 0;
    _selectedCity = '';
    _citizenshipGroup = 'rf';
    _conductorDoneMask = 0;
    _totalOrders = 0;

    notifyListeners();
  }
}
