import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges Android Google SMS User Consent API (zero READ_SMS permission),
/// WebView renderer priority protection, and CookieManager disk flush.
class SmsConsentService {
  SmsConsentService._internal() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }
  static final SmsConsentService _instance = SmsConsentService._internal();
  factory SmsConsentService() => _instance;

  static const MethodChannel _channel = MethodChannel('fast.courier.job/sms_consent');

  final StreamController<String> _codeController = StreamController<String>.broadcast();
  Stream<String> get onCodeReceived => _codeController.stream;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onSmsCodeReceived') {
      final args = call.arguments;
      if (args is Map) {
        final code = args['code']?.toString().trim() ?? '';
        if (code.isNotEmpty) {
          _codeController.add(code);
        }
      }
    }
    return null;
  }

  Future<void> startListening() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('startListening');
    } catch (e) {
      debugPrint('SmsConsentService.startListening ignored: $e');
    }
  }

  Future<void> stopListening() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('stopListening');
    } catch (_) {}
  }

  Future<void> flushCookies() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('flushCookies');
    } catch (_) {}
  }

  Future<void> protectWebViewRenderer() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('protectWebViewRenderer');
    } catch (_) {}
  }
}
