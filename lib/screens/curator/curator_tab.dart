import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/curator_ai_service.dart';
import '../../services/locale_service.dart';
import '../../services/registration_helper.dart';
import '../../services/telemetry_service.dart';
import '../../store/store_bridge.dart';
import '../../theme/app_theme.dart';

class CuratorTab extends StatefulWidget {
  final VoidCallback? onOpenProfile;
  final String? stepContext;
  final String? initialQuestion;
  final String? initialCourierFormat;
  final void Function(String actionType)? onActionRequested;

  const CuratorTab({
    super.key,
    this.onOpenProfile,
    this.stepContext,
    this.initialQuestion,
    this.initialCourierFormat,
    this.onActionRequested,
  });

  @override
  State<CuratorTab> createState() => _CuratorTabState();
}

class _CuratorTabState extends State<CuratorTab> {
  static const String _historyPrefKey = 'curator_chat_history_v2';

  final LocaleService _locale = LocaleService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<CuratorMessage> _messages = [];
  bool _isTyping = false;
  String? _lastAutoSentKey;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(covariant CuratorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final key = '${widget.stepContext ?? ''}|${widget.initialQuestion ?? ''}';
    if (widget.initialQuestion != null &&
        widget.initialQuestion!.isNotEmpty &&
        key != _lastAutoSentKey) {
      _lastAutoSentKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sendMessage(widget.initialQuestion!, stepContextOverride: widget.stepContext);
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyPrefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _messages.addAll(
          decoded.map((e) => CuratorMessage.fromJson(Map<String, dynamic>.from(e as Map))),
        );
      }
    } catch (_) {}

    if (_messages.isEmpty) {
      final isPostReg = _locale.isPostRegistration;
      _messages.add(
        CuratorMessage(
          text: isPostReg
              ? 'Привет! Вижу, ты уже на этапе запуска. Подскажу по установке приложения, «Моему налогу», фотоконтролю паспорта, КЦ/ПВЗ и выходу на первые 5–100 доставок!'
              : 'Привет! Я онлайн-наставник. Подскажу, как быстро пройти анкету за 2 минуты, какие нужны документы и сколько можно зарабатывать в твоём городе.',
          isUser: false,
          isActionCard: true,
          actionType: isPostReg ? 'open_conductor' : 'register',
          actionLabel: isPostReg ? 'Открыть 5 шагов запуска →' : 'Открыть анкету (2 мин) →',
        ),
      );
    }

    if (mounted) setState(() {});

    if (widget.initialQuestion != null && widget.initialQuestion!.isNotEmpty) {
      _lastAutoSentKey = '${widget.stepContext ?? ''}|${widget.initialQuestion ?? ''}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sendMessage(widget.initialQuestion!, stepContextOverride: widget.stepContext);
      });
    } else {
      _scrollToBottom();
    }
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tail = _messages.length > 30 ? _messages.sublist(_messages.length - 30) : _messages;
      await prefs.setString(_historyPrefKey, jsonEncode(tail.map((m) => m.toJson()).toList()));
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text, {String? stepContextOverride}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isTyping) return;

    _inputController.clear();
    HapticFeedback.lightImpact();

    final historyPayload = _messages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(8)
        .toList()
        .reversed
        .map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text})
        .toList();

    setState(() {
      _messages.add(CuratorMessage(text: trimmed, isUser: true));
      _isTyping = true;
    });
    _scrollToBottom();
    await _saveHistory();

    TelemetryService().trackEvent('chat_message_sent', {
      'step_context': stepContextOverride ?? widget.stepContext ?? 'none',
    });

    final reply = await CuratorAiService().ask(
      trimmed,
      history: historyPayload,
      stepContext: stepContextOverride ?? widget.stepContext,
      lang: _locale.currentLang,
      country: _locale.workCountry,
    );

    if (!mounted) return;
    setState(() {
      _isTyping = false;
      _messages.add(
        CuratorMessage(
          text: reply.text,
          isUser: false,
          isActionCard: reply.showActionCard,
          actionType: reply.actionType,
          actionLabel: reply.actionLabel,
        ),
      );
    });
    _scrollToBottom();
    await _saveHistory();
  }

  void _handleActionTap(String? actionType) {
    HapticFeedback.mediumImpact();
    TelemetryService().trackEvent('chat_action_clicked', {'action': actionType ?? 'register'});
    if (actionType == null || actionType == 'register') {
      RegistrationHelper.startRegistration(
        context,
        targetCountry: _locale.workCountry,
        skipCountrySheet: true,
      );
      return;
    }
    if (actionType == 'open_yandex_pro') {
      StoreBridge().openTargetDeliveryApp();
      return;
    }
    if (widget.onActionRequested != null) {
      widget.onActionRequested!(actionType);
    }
  }

  List<String> get _quickChips {
    if (_locale.isPostRegistration) {
      return [
        if (_locale.workCountry == 'ru') 'Как привязать Мой налог?',
        'Как пройти фотоконтроль паспорта?',
        'Где получить термокороб (КЦ или ПВЗ)?',
        'Как сделать первые 5 заказов?',
      ];
    }
    return [
      'Какие документы нужны?',
      'Не приходит СМС или ошибка VPN',
      'Сколько можно зарабатывать?',
      'Можно с 16 лет или на велике?',
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgWarm,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Column(
          children: [
            Text(
              'Наставник PRO',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              'Помощь по всем шагам запуска',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          if (widget.onOpenProfile != null)
            IconButton(
              icon: const Icon(PhosphorIconsRegular.user),
              onPressed: widget.onOpenProfile,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, idx) {
                if (_isTyping && idx == _messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Наставник печатает...',
                        style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
                      ),
                    ),
                  );
                }
                final msg = _messages[idx];
                return _buildBubble(msg);
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _quickChips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final chip = _quickChips[i];
                return ActionChip(
                  label: Text(chip, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE7E6DF)),
                  onPressed: () => _sendMessage(chip),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFEAE9E2))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _sendMessage,
                    decoration: InputDecoration(
                      hintText: 'Задайте любой вопрос...',
                      filled: true,
                      fillColor: const Color(0xFFF6F5EF),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => _sendMessage(_inputController.text),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.brandPrimary,
                    foregroundColor: Colors.black,
                  ),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(CuratorMessage msg) {
    final isUser = msg.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
        decoration: BoxDecoration(
          color: isUser ? AppColors.brandPrimary : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: isUser ? null : Border.all(color: const Color(0xFFEAE9E2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              msg.text,
              style: const TextStyle(fontSize: 14, height: 1.42, color: AppColors.textPrimary),
            ),
            if (!isUser && msg.isActionCard) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _handleActionTap(msg.actionType),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPrimary,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  child: Text(msg.actionLabel ?? 'Продолжить →'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
