import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/backend_config.dart';

/// Unified store-isolated bridge for native review, app update, install referrer, and push tokens.
/// RuStore native dependencies exist ONLY in the `rustore` Android Gradle flavor.
class StoreBridge {
  StoreBridge._internal();
  static final StoreBridge _instance = StoreBridge._internal();
  factory StoreBridge() => _instance;

  static const MethodChannel _channel = MethodChannel('fast.courier.job/store_bridge');

  String get storeId => BackendConfig.store;

  /// Requests native in-app review strictly for the current store flavor.
  Future<bool> requestInAppReview() async {
    if (kIsWeb) return false;
    try {
      if (BackendConfig.isRuStore) {
        final ok = await _channel.invokeMethod<bool>('requestReview');
        return ok ?? false;
      }
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        await review.requestReview();
        return true;
      }
    } catch (e) {
      debugPrint('StoreBridge.requestInAppReview error ($storeId): $e');
    }
    return false;
  }

  /// Checks and triggers non-blocking store update if available.
  Future<bool> checkForUpdate() async {
    if (kIsWeb || BackendConfig.isAppStore) return false;
    try {
      final triggered = await _channel.invokeMethod<bool>('checkForUpdate');
      return triggered ?? false;
    } catch (e) {
      debugPrint('StoreBridge.checkForUpdate error ($storeId): $e');
      return false;
    }
  }

  /// Retrieves store install referrer string (RuStore 10.6.1 or Google Play Install Referrer).
  Future<String?> getInstallReferrer() async {
    if (kIsWeb || BackendConfig.isAppStore) return null;
    try {
      final ref = await _channel.invokeMethod<String>('getInstallReferrer');
      return (ref != null && ref.trim().isNotEmpty) ? ref.trim() : null;
    } catch (e) {
      debugPrint('StoreBridge.getInstallReferrer error ($storeId): $e');
      return null;
    }
  }

  /// Returns RuStore Push token if available in the `rustore` flavor.
  Future<String?> getRuStorePushToken() async {
    if (kIsWeb || !BackendConfig.isRuStore) return null;
    try {
      final token = await _channel.invokeMethod<String>('getPushToken');
      return (token != null && token.trim().isNotEmpty) ? token.trim() : null;
    } catch (e) {
      debugPrint('StoreBridge.getRuStorePushToken error: $e');
      return null;
    }
  }

  /// Opens the target delivery app store listing with a safe web fallback.
  Future<void> openTargetDeliveryApp({String? overrideUrl}) async {
    final String primaryUrl;
    final String fallbackUrl;

    if (BackendConfig.isAppStore) {
      primaryUrl = overrideUrl ?? 'https://apps.apple.com/ru/app/id1496904594';
      fallbackUrl = primaryUrl;
    } else if (BackendConfig.isGooglePlay) {
      primaryUrl = 'market://details?id=ru.yandex.taximeter';
      fallbackUrl = overrideUrl ?? 'https://play.google.com/store/apps/details?id=ru.yandex.taximeter';
    } else {
      primaryUrl = 'rustore://apps.rustore.ru/app/ru.yandex.taximeter';
      fallbackUrl = overrideUrl ?? 'https://www.rustore.ru/catalog/app/ru.yandex.taximeter';
    }

    try {
      final primaryUri = Uri.parse(primaryUrl);
      if (await canLaunchUrl(primaryUri)) {
        final launched = await launchUrl(primaryUri, mode: LaunchMode.externalApplication);
        if (launched) return;
      }
    } catch (_) {}

    try {
      await launchUrl(Uri.parse(fallbackUrl), mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('StoreBridge.openTargetDeliveryApp failed: $e');
    }
  }
}
