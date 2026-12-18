import 'dart:async';
import 'dart:convert';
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

  @visibleForTesting
  bool? isAndroidOverride;

  bool get _isAndroid => isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  @visibleForTesting
  Future<dynamic> handleNativeCallForTest(MethodCall call) => _handleNativeCall(call);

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

  /// Builds safe JS payload to inject OTP digits into React/HTML single-input or multi-box fields.
  static String buildOtpInjectionJs(String code) {
    final safeCode = jsonEncode(code);
    return '''
      (function(code) {
        function setNativeValue(el, val) {
          var setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
          if (setter) setter.call(el, val);
          else el.value = val;
          el.dispatchEvent(new Event('input', { bubbles: true }));
          el.dispatchEvent(new Event('change', { bubbles: true }));
        }
        var inputs = Array.from(document.querySelectorAll('input')).filter(function(el) {
          var style = window.getComputedStyle(el);
          return el.offsetParent !== null && style.visibility !== 'hidden' && !el.disabled && !el.readOnly &&
            ['text', 'tel', 'number', 'password', ''].indexOf((el.type || '').toLowerCase()) !== -1;
        });
        var singleBoxes = inputs.filter(function(el) {
          return el.maxLength === 1 || el.getAttribute('autocomplete') === 'one-time-code';
        });
        if (singleBoxes.length >= code.length && singleBoxes.length <= 6 && singleBoxes[0].maxLength === 1) {
          for (var i = 0; i < code.length; i++) {
            singleBoxes[i].focus();
            setNativeValue(singleBoxes[i], code[i]);
          }
          return;
        }
        var target = inputs.find(function(el) {
          var ac = (el.getAttribute('autocomplete') || '').toLowerCase();
          var nm = ((el.name || '') + ' ' + (el.id || '') + ' ' + (el.placeholder || '')).toLowerCase();
          return ac === 'one-time-code' || /code|otp|sms|код|смс/.test(nm);
        }) || (document.activeElement && document.activeElement.tagName === 'INPUT' ? document.activeElement : null);
        if (!target && inputs.length === 1) target = inputs[0];
        if (target) {
          target.focus();
          setNativeValue(target, code);
        }
      })($safeCode);
    ''';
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
