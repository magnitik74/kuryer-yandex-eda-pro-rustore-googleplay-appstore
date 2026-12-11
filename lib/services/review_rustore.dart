import '../store/store_bridge.dart';

/// Сервис вызова нативного диалога оценки RuStore.
/// Используется исключительно в сборке для RuStore (STORE=rustore) через flavor-изолированный StoreBridge.
Future<bool> requestRuStoreReview() async {
  return StoreBridge().requestInAppReview();
}
