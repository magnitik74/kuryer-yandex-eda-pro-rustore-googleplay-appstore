import 'dart:convert';
import 'dart:math';
import 'package:appmetrica_plugin/appmetrica_plugin.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/backend_config.dart';
import '../store/store_bridge.dart';

/// Unified telemetry, lead attribution, and funnel event dispatcher
/// routing to eda-core VPS, AppMetrica, and Firebase Analytics.
class TelemetryService {
  TelemetryService._internal();
  static final TelemetryService _instance = TelemetryService._internal();
  factory TelemetryService() => _instance;

  static const String _prefDeviceId = 'eda_device_id';
  static const String _prefLeadId = 'eda_lead_id';
  static const String _prefInstallReferrer = 'eda_install_referrer';

  String _deviceId = '';
  String _leadId = '';
  bool _appMetricaReady = false;
  bool _initialized = false;

  @visibleForTesting
  http.Client? httpClientOverride;

  @visibleForTesting
  bool disableThirdPartySdkInTests = false;

  @visibleForTesting
  void resetForTesting() {
    _deviceId = '';
    _leadId = '';
    _appMetricaReady = false;
    _initialized = false;
    httpClientOverride = null;
    disableThirdPartySdkInTests = false;
  }

  Future<http.Response> _post(Uri uri, {Map<String, String>? headers, Object? body}) {
    final client = httpClientOverride;
    if (client != null) return client.post(uri, headers: headers, body: body);
    return http.post(uri, headers: headers, body: body);
  }

  Future<http.Response> _get(Uri uri, {Map<String, String>? headers}) {
    final client = httpClientOverride;
    if (client != null) return client.get(uri, headers: headers);
    return http.get(uri, headers: headers);
  }

  Future<http.Response> _delete(Uri uri, {Map<String, String>? headers, Object? body}) {
    final client = httpClientOverride;
    if (client != null) return client.delete(uri, headers: headers, body: body);
    return http.delete(uri, headers: headers, body: body);
  }

  String get deviceId => _deviceId;
  String get leadId => _leadId;

  Map<String, String> get _authHeaders => {
        'Content-Type': 'application/json',
        if (BackendConfig.edaApiToken.isNotEmpty) 'X-App-Token': BackendConfig.edaApiToken,
      };

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _deviceId = prefs.getString(_prefDeviceId) ?? '';
      if (_deviceId.isEmpty) {
        _deviceId = _generateRandomHex(16);
        await prefs.setString(_prefDeviceId, _deviceId);
      }
      _leadId = prefs.getString(_prefLeadId) ?? '';

      if (!kIsWeb && !disableThirdPartySdkInTests && BackendConfig.appMetricaApiKey.isNotEmpty) {
        try {
          await AppMetrica.activate(
            AppMetricaConfig(
              BackendConfig.appMetricaApiKey,
              logs: kDebugMode,
            ),
          );
          _appMetricaReady = true;
        } catch (e) {
          debugPrint('AppMetrica init error: $e');
        }
      }

      if (!kIsWeb && !disableThirdPartySdkInTests && (prefs.getString(_prefInstallReferrer) ?? '').isEmpty) {
        final referrer = await StoreBridge().getInstallReferrer();
        if (referrer != null && referrer.isNotEmpty) {
          await prefs.setString(_prefInstallReferrer, referrer);
          await trackEvent('install_referrer_captured', {'referrer': referrer});
        }
      }
    } catch (e) {
      debugPrint('TelemetryService.init error: $e');
    }
  }

  Future<void> setLeadId(String id) async {
    if (id.isEmpty) return;
    _leadId = id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLeadId, id);
    } catch (_) {}
  }

  /// Tracks a funnel event across Firebase Analytics, AppMetrica, and eda-core VPS.
  Future<void> trackEvent(String eventName, [Map<String, Object?> params = const {}]) async {
    final safeParams = <String, Object>{
      'store': BackendConfig.store,
      for (final entry in params.entries)
        if (entry.value != null) entry.key: entry.value!,
    };

    if (!kIsWeb && !disableThirdPartySdkInTests) {
      try {
        await FirebaseAnalytics.instance.logEvent(
          name: eventName,
          parameters: safeParams,
        );
      } catch (_) {}

      if (_appMetricaReady) {
        try {
          await AppMetrica.reportEventWithMap(eventName, safeParams);
        } catch (_) {}
      }
    }

    // Fire-and-forget to eda-core collector
    try {
      final uri = Uri.parse('${BackendConfig.edaCoreBaseUrl}/v1/events');
      await _post(
            uri,
            headers: _authHeaders,
            body: jsonEncode({
              'lead_id': _leadId.isNotEmpty ? _leadId : null,
              'device_id': _deviceId.isNotEmpty ? _deviceId : null,
              'store': BackendConfig.store,
              'event_name': eventName,
              'payload': safeParams,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// Requests or restores a short lead_id and attributed registration URL from eda-core.
  Future<Map<String, dynamic>?> initLead({required String country}) async {
    await init();
    try {
      final uri = Uri.parse('${BackendConfig.edaCoreBaseUrl}/v1/lead/init');
      final res = await _post(
            uri,
            headers: _authHeaders,
            body: jsonEncode({
              'device_id': _deviceId,
              'store': BackendConfig.store,
              'country': country,
            }),
          )
          .timeout(const Duration(seconds: 3));

      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final id = data['lead_id']?.toString() ?? '';
        if (id.isNotEmpty) {
          await setLeadId(id);
        }
        return data;
      }
    } catch (e) {
      debugPrint('TelemetryService.initLead fallback: $e');
    }
    return null;
  }

  /// Syncs non-PII progress (WebView stage, conductor step, city, push tokens) to eda-core.
  Future<void> syncProgress({
    String? webviewStage,
    int? conductorStep,
    String? city,
    String? citizenshipGroup,
    String? transportType,
    String? fcmToken,
    String? ruStorePushToken,
  }) async {
    if (_leadId.isEmpty) return;
    try {
      final uri = Uri.parse('${BackendConfig.edaCoreBaseUrl}/v1/lead/progress');
      await _post(
            uri,
            headers: _authHeaders,
            body: jsonEncode({
              'lead_id': _leadId,
              if (webviewStage != null) 'webview_stage': webviewStage,
              if (conductorStep != null) 'conductor_step': conductorStep,
              if (city != null) 'city': city,
              if (citizenshipGroup != null) 'citizenship_group': citizenshipGroup,
              if (transportType != null) 'transport_type': transportType,
              if (fcmToken != null) 'fcm_token': fcmToken,
              if (ruStorePushToken != null) 'rustore_push_token': ruStorePushToken,
            }),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// Deletes all server-side data associated with this device/lead (FZ-152 / Store Compliance).
  Future<bool> deleteServerData() async {
    bool serverDeleted = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final devId = _deviceId.isNotEmpty ? _deviceId : (prefs.getString(_prefDeviceId) ?? '');
      final lId = _leadId.isNotEmpty ? _leadId : (prefs.getString(_prefLeadId) ?? '');

      if (devId.isNotEmpty || lId.isNotEmpty) {
        final uri = Uri.parse('${BackendConfig.edaCoreBaseUrl}/v1/lead').replace(
          queryParameters: {
            if (devId.isNotEmpty) 'device_id': devId,
            if (lId.isNotEmpty) 'lead_id': lId,
          },
        );
        final res = await _delete(
              uri,
              headers: _authHeaders,
              body: jsonEncode({
                if (devId.isNotEmpty) 'device_id': devId,
                if (lId.isNotEmpty) 'lead_id': lId,
              }),
            )
            .timeout(const Duration(seconds: 5));
        serverDeleted = res.statusCode == 200;
      }

      await prefs.remove(_prefDeviceId);
      await prefs.remove(_prefLeadId);
      await prefs.remove(_prefInstallReferrer);
      _deviceId = '';
      _leadId = '';
      _initialized = false;
    } catch (e) {
      debugPrint('TelemetryService.deleteServerData error: $e');
    }
    return serverDeleted;
  }

  /// Fetches live lead status (orders, days_left, lk_status) from eda-core VPS.
  Future<Map<String, dynamic>?> fetchLeadStatus() async {
    await init();
    if (_leadId.isEmpty && _deviceId.isEmpty) return null;
    try {
      final uri = Uri.parse('${BackendConfig.edaCoreBaseUrl}/v1/lead/status').replace(
        queryParameters: {
          if (_leadId.isNotEmpty) 'lead_id': _leadId,
          if (_deviceId.isNotEmpty) 'device_id': _deviceId,
        },
      );
      final res = await _get(uri, headers: _authHeaders).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('TelemetryService.fetchLeadStatus fallback: $e');
    }
    return null;
  }

  /// Fetches remote store config from eda-core (30ms Moscow VPS vs slow Firestore fallback).
  Future<Map<String, dynamic>?> fetchRemoteConfig({required String country}) async {
    try {
      final uri = Uri.parse(
        '${BackendConfig.edaCoreBaseUrl}/v1/config?store=${BackendConfig.store}&country=$country',
      );
      final res = await _get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  String _generateRandomHex(int len) {
    final rng = Random.secure();
    const chars = '0123456789abcdef';
    return List.generate(len, (_) => chars[rng.nextInt(chars.length)]).join();
  }
}
