import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../../services/locale_service.dart';
import '../../services/rating_service.dart';
import '../../services/sms_consent_service.dart';
import '../../services/telemetry_service.dart';
import '../../store/store_bridge.dart';
import '../../theme/app_theme.dart';
import '../curator/curator_tab.dart';

/// Bulletproof strict WebView for reg.eda.yandex.* with:
/// - POCO/HyperOS SMS session persistence (active_webview_url + notification-shade hint + Custom Tabs escape)
/// - target="_blank" & store/adjust interception (fixes broken Google Play / App Store buttons on /download-application-qr)
/// - onUrlChange stage detection (no PII read!) -> native delivery app CTA + 5-step Conductor handoff
/// - Non-blocking "Помощь ?" Chat v2 sheet & VPN watchdog
class StatWebViewScreen extends StatefulWidget {
  final String url;

  const StatWebViewScreen({super.key, required this.url});

  @override
  State<StatWebViewScreen> createState() => _StatWebViewScreenState();
}

class _StatWebViewScreenState extends State<StatWebViewScreen>
    with WidgetsBindingObserver {
  WebViewController? _controller;
  double _progress = 0.08;
  bool _isLoading = true;
  bool _hasError = false;
  bool _showSmsBanner = true;
  bool _isOnDownloadQrStep = false;
  bool _rendererProtected = false;
  String _currentUrl = '';
  String? _receivedSmsCode;
  late final DateTime _openedAt;
  Timer? _watchdogTimer;
  StreamSubscription<String>? _smsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openedAt = DateTime.now();
    _currentUrl = widget.url;
    _persistActiveUrl(widget.url);

    if (!kIsWeb) {
      _initController(widget.url);
      _smsSub = SmsConsentService().onCodeReceived.listen(_onSmsCodeReceived);
      SmsConsentService().startListening();
      // Protect Android WebView renderer priority as soon as PlatformView attaches
      Future.delayed(const Duration(milliseconds: 650), _ensureRendererProtected);
    } else {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication);
      });
    }
  }

  @override
  void dispose() {
    _watchdogTimer?.cancel();
    _smsSub?.cancel();
    SmsConsentService().stopListening();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _persistActiveUrl(_currentUrl);
      SmsConsentService().flushCookies();
    } else if (state == AppLifecycleState.resumed) {
      _ensureRendererProtected();
      if (!_isOnDownloadQrStep) {
        SmsConsentService().startListening();
      }
    }
  }

  Future<void> _ensureRendererProtected() async {
    if (_rendererProtected || kIsWeb) return;
    await SmsConsentService().protectWebViewRenderer();
    _rendererProtected = true;
  }

  Future<void> _onSmsCodeReceived(String code) async {
    final clean = code.trim();
    if (clean.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: clean));
    if (mounted) {
      setState(() {
        _receivedSmsCode = clean;
        _showSmsBanner = false;
      });
    }
    TelemetryService().trackEvent('webview_sms_consent_filled');
    await _injectSmsCodeIntoPage(clean);
  }

  /// Tries to inject OTP digits into React/HTML SMS inputs (single-field or multi-box).
  /// Always paired with clipboard copy + visible banner fallback if page markup changes.
  Future<void> _injectSmsCodeIntoPage(String code) async {
    try {
      final safeCode = jsonEncode(code);
      await _controller?.runJavaScript('''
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
          // Case 1: OTP multi-box inputs (e.g. 4 or 6 single-char inputs)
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
          // Case 2: Explicit OTP / code input or focused input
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
      ''');
    } catch (_) {}
  }

  Future<void> _persistActiveUrl(String url) async {
    if (url.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_webview_url', url);
      await prefs.setInt('active_webview_ts', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _clearActiveUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('active_webview_url');
      await prefs.remove('active_webview_ts');
    } catch (_) {}
  }

  void _startWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer(const Duration(seconds: 14), () {
      if (mounted && _isLoading && _progress < 0.35) {
        setState(() {
          _hasError = true;
          _isLoading = false;
        });
      }
    });
  }

  void _initController(String initialUrl) {
    _startWatchdog();
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int p) {
            if (!mounted) return;
            setState(() {
              _progress = (p / 100.0).clamp(0.05, 1.0);
              if (p >= 85) {
                _isLoading = false;
                _watchdogTimer?.cancel();
              }
            });
          },
          onPageStarted: (String url) {
            _handleUrlTransition(url);
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _hasError = false;
            });
            _startWatchdog();
          },
          onPageFinished: (String url) {
            _watchdogTimer?.cancel();
            _handleUrlTransition(url);
            _injectTargetBlankBridge();
            _ensureRendererProtected();
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _progress = 1.0;
            });
          },
          onUrlChange: (UrlChange change) {
            final url = change.url;
            if (url != null) {
              _handleUrlTransition(url);
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame == true) {
              _watchdogTimer?.cancel();
              if (!mounted) return;
              setState(() {
                _hasError = true;
                _isLoading = false;
              });
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            final url = request.url;
            if (_shouldOpenExternally(url)) {
              _launchExternalUrl(url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );

    // Enable third-party cookies & crash recovery on Android WebView
    if (ctrl.platform is AndroidWebViewController) {
      final androidCtrl = ctrl.platform as AndroidWebViewController;
      AndroidWebViewController.enableDebugging(kDebugMode);
      androidCtrl.setMediaPlaybackRequiresUserGesture(false);
      AndroidWebViewCookieManager(
        const PlatformWebViewCookieManagerCreationParams(),
      ).setAcceptThirdPartyCookies(androidCtrl, true);
    }

    ctrl.loadRequest(Uri.parse(initialUrl));
    _controller = ctrl;
  }

  /// Injects a lightweight hook so `<a target="_blank">` links (Support / Google Play / App Store)
  /// navigate through `onNavigationRequest` instead of being silently dropped by WebView.
  Future<void> _injectTargetBlankBridge() async {
    try {
      await _controller?.runJavaScript('''
        (function() {
          if (window.__edaTargetHooked) return;
          window.__edaTargetHooked = true;
          document.addEventListener('click', function(e) {
            var a = e.target && e.target.closest ? e.target.closest('a[target="_blank"]') : null;
            if (a && a.href) {
              e.preventDefault();
              window.location.href = a.href;
            }
          }, true);
        })();
      ''');
    } catch (_) {}
  }

  bool _shouldOpenExternally(String url) {
    final lower = url.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      return true; // intent://, market://, rustore://, yandexpro://, tel:, mailto:
    }
    const externalHosts = [
      'pro.go.link',
      'play.google.com',
      'apps.apple.com',
      'rustore.ru',
      'www.rustore.ru',
      't.me',
      'telegram.me',
    ];
    try {
      final host = Uri.parse(lower).host;
      if (externalHosts.any((h) => host == h || host.endsWith('.$h'))) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _launchExternalUrl(String url) async {
    try {
      final lower = url.toLowerCase();
      if (lower.contains('pro.go.link') ||
          lower.contains('play.google.com') ||
          lower.contains('apps.apple.com') ||
          lower.contains('rustore.ru')) {
        await StoreBridge().openTargetDeliveryApp(overrideUrl: url);
        return;
      }
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('StatWebView external launch error: $e');
    }
  }

  void _handleUrlTransition(String url) {
    _currentUrl = url;
    _persistActiveUrl(url);

    final lower = url.toLowerCase();
    String detectedStage = 'phone_started';
    if (lower.contains('/download-application-qr')) {
      detectedStage = 'download_qr';
    } else if (lower.contains('/courier-type')) {
      detectedStage = 'courier_type';
    } else if (lower.contains('/personal-data')) {
      detectedStage = 'personal_data';
    }

    if (LocaleService().leadWebViewStage != detectedStage) {
      LocaleService().setLeadWebViewStage(detectedStage);
      TelemetryService().trackEvent('webview_stage', {'stage': detectedStage});
      TelemetryService().syncProgress(webviewStage: detectedStage);
    }

    if (mounted) {
      final isQr = detectedStage == 'download_qr';
      final isStep1 = detectedStage == 'phone_started';
      if (isQr != _isOnDownloadQrStep || (!isStep1 && (_showSmsBanner || _receivedSmsCode != null))) {
        setState(() {
          _isOnDownloadQrStep = isQr;
          if (!isStep1) {
            _showSmsBanner = false;
            _receivedSmsCode = null;
          }
        });
      }
    }
  }

  String _currentStepContext() {
    final lower = _currentUrl.toLowerCase();
    if (lower.contains('/download-application-qr')) return 'step_1_install';
    if (lower.contains('/courier-type')) return 'webview_courier_type';
    if (lower.contains('/personal-data')) return 'webview_personal_data';
    return 'webview_sms';
  }

  Future<void> _confirmAndClose({bool goToConductor = false}) async {
    final elapsed = DateTime.now().difference(_openedAt).inSeconds;
    if (elapsed > 15 && !_isOnDownloadQrStep && !goToConductor && mounted) {
      final shouldExit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Свернуть анкету?'),
          content: const Text(
            'Сессия и введённые данные сохранятся — вы сможете вернуться в кабинет анкеты с главного экрана в любой момент.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Остаться'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPrimary,
                foregroundColor: Colors.black,
              ),
              child: const Text('На главную'),
            ),
          ],
        ),
      );
      if (shouldExit != true) return;
    }

    // Flush cookies & remember cabinet URL so user can re-enter their Yandex cabinet anytime
    await SmsConsentService().flushCookies();
    if (_currentUrl.isNotEmpty) {
      try {
        final uri = Uri.parse(_currentUrl);
        if (uri.scheme == 'https' && uri.host.contains('eda.yandex')) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('last_cabinet_url', _currentUrl);
        }
      } catch (_) {}
    }

    await _clearActiveUrl();
    if (_isOnDownloadQrStep && mounted) {
      // Prompt native review only on genuine completion win
      RatingService().requestVictoryReview();
    }
    if (mounted) {
      Navigator.of(context).pop(goToConductor);
    }
  }

  void _openHelpSheet() {
    TelemetryService().trackEvent('webview_help_opened', {'step': _currentStepContext()});
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Помощь с анкетой (форма не закроется)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              const Text(
                '• Не приходит СМС или зависла страница: выключите VPN и нажмите Повторить.\n'
                '• Чтобы не сбросилась анкета при уходе за СМС (актуально для POCO/Xiaomi): смотрите код в шторке уведомлений сверху.',
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CuratorTab(
                          stepContext: _currentStepContext(),
                          initialQuestion: 'У меня вопрос по текущему шагу анкеты',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Спросить наставника (Чат)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPrimary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await launchUrl(
                      Uri.parse(_currentUrl.isNotEmpty ? _currentUrl : widget.url),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  icon: const Icon(Icons.open_in_browser),
                  label: const Text('Сворачивает при СМС? Открыть в браузере'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_controller != null && await _controller!.canGoBack()) {
          await _controller!.goBack();
        } else {
          await _confirmAndClose();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Назад',
            onPressed: () async {
              if (_controller != null && await _controller!.canGoBack()) {
                await _controller!.goBack();
              } else {
                await _confirmAndClose();
              }
            },
          ),
          title: Text(
            LocaleService().tr('webviewTitle'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          actions: [
            TextButton.icon(
              onPressed: _openHelpSheet,
              icon: const Icon(Icons.help_outline_rounded, size: 18, color: Colors.black87),
              label: Text(
                LocaleService().tr('helpBtn'),
                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Закрыть',
              onPressed: _confirmAndClose,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: _progress < 1.0
                ? LinearProgressIndicator(
                    value: _progress,
                    minHeight: 3,
                    backgroundColor: const Color(0xFFF3F3F0),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.brandPrimary),
                  )
                : const SizedBox(height: 3),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_receivedSmsCode != null)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFE9F8EE),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_rounded, size: 18, color: Color(0xFF15803D)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Код из СМС: $_receivedSmsCode (скопирован)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF14532D),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final code = _receivedSmsCode;
                          if (code != null) {
                            Clipboard.setData(ClipboardData(text: code));
                            _injectSmsCodeIntoPage(code);
                          }
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.brandPrimary,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text(
                          'Вставить',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _receivedSmsCode = null),
                        child: const Icon(Icons.close, size: 16, color: Color(0xFF14532D)),
                      ),
                    ],
                  ),
                )
              else if (_showSmsBanner)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFFFF8D6),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.sms_outlined, size: 18, color: Colors.black87),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Когда придёт СМС, нажмите «Разрешить» во всплывающем окне — код подставится сам, не выходя из экрана.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _showSmsBanner = false),
                        child: const Icon(Icons.close, size: 16, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _hasError
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off_rounded, size: 52, color: Colors.orange),
                              const SizedBox(height: 14),
                              const Text(
                                'Страница не загрузилась',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '90% ошибок происходят из-за включённого VPN. Отключите VPN и нажмите «Повторить».',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton(
                                onPressed: () {
                                  setState(() {
                                    _hasError = false;
                                    _isLoading = true;
                                  });
                                  _startWatchdog();
                                  _controller?.loadRequest(Uri.parse(_currentUrl));
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandPrimary,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: const Text('Повторить'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : (_controller != null
                        ? WebViewWidget(controller: _controller!)
                        : const SizedBox()),
              ),
              if (_isOnDownloadQrStep)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFEAE9E2))),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            TelemetryService().trackEvent('yandex_pro_download_clicked');
                            StoreBridge().openTargetDeliveryApp();
                          },
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Скачать рабочее приложение'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brandPrimary,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => _confirmAndClose(goToConductor: true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Перейти к 5 шагам запуска →'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
