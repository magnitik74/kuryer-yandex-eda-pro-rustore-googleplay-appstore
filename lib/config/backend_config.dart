import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

/// Centralized runtime configuration for eda-core VPS, store isolation, and telemetry SDKs.
class BackendConfig {
  BackendConfig._();

  static const String _envStore = String.fromEnvironment('STORE', defaultValue: '');

  /// Test-only override to verify all store flavors (rustore / googleplay / appstore) in unit tests.
  @visibleForTesting
  static String? debugStoreOverride;

  /// Active distribution store: 'rustore', 'googleplay', or 'appstore'.
  static String get store {
    final override = debugStoreOverride;
    if (override == 'rustore' || override == 'googleplay' || override == 'appstore') {
      return override!;
    }
    if (_envStore == 'rustore' || _envStore == 'googleplay' || _envStore == 'appstore') {
      return _envStore;
    }
    if (!kIsWeb && Platform.isIOS) {
      return 'appstore';
    }
    return 'rustore';
  }

  static bool get isRuStore => store == 'rustore';
  static bool get isGooglePlay => store == 'googleplay';
  static bool get isAppStore => store == 'appstore';

  static const String edaCoreBaseUrl = String.fromEnvironment(
    'EDA_CORE_URL',
    defaultValue: 'https://eda.191.217.231.15.sslip.io',
  );

  static const String edaApiToken = String.fromEnvironment(
    'EDA_API_TOKEN',
    defaultValue: '0b80153b5445a44da224e59619d259fee161c107dbcb72ec',
  );

  /// AppMetrica SDK API key (provided by user).
  static const String appMetricaApiKey = String.fromEnvironment(
    'APPMETRICA_API_KEY',
    defaultValue: '4ff9cec0-7d1c-4824-a335-c44f16c0ec47',
  );

  /// Optional MyTracker SDK key (set via --dart-define=MYTRACKER_SDK_KEY=... when created in RuStore).
  static const String myTrackerSdkKey = String.fromEnvironment(
    'MYTRACKER_SDK_KEY',
    defaultValue: '',
  );

  /// Optional RuStore Push Project ID (set via --dart-define=RUSTORE_PUSH_PROJECT_ID=...).
  static const String ruStorePushProjectId = String.fromEnvironment(
    'RUSTORE_PUSH_PROJECT_ID',
    defaultValue: '',
  );
}
