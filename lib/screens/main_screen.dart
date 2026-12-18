import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../services/fcm_service.dart';
import '../services/local_push_service.dart';
import '../services/locale_service.dart';
import '../services/registration_helper.dart';
import '../services/telemetry_service.dart';
import '../theme/app_theme.dart';
import 'calculator_tab.dart';
import 'curator/curator_tab.dart';
import 'home/home_hub_tab.dart';
import 'profile/profile_screen.dart';
import 'roadmap/roadmap_tab.dart';

class MainScreen extends StatefulWidget {
  final int initialTab;
  const MainScreen({super.key, this.initialTab = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final LocaleService _locale = LocaleService();
  late int _selectedTab;
  late final List<bool> _mountedTabs;
  String? _chatStepContext;
  String? _chatInitialQuestion;
  int? _conductorHighlightStep;
  StreamSubscription<String>? _pushTapSub;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
    _mountedTabs = List<bool>.generate(5, (i) => i == _selectedTab);
    _locale.addListener(_onLocaleChanged);
    _pushTapSub = LocalPushService().onNotificationTap.listen(_handlePushPayload);
    TelemetryService().trackEvent('app_main_opened');
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pendingPayload = LocalPushService().takePendingTapPayload();
      if (pendingPayload != null && mounted) {
        _handlePushPayload(pendingPayload);
      }
      await LocalPushService().requestPermissions();
      await LocalPushService().ensureActiveCampaignScheduled();
      await FcmService().init();
      LocaleService().syncLeadStatusFromServer();
    });
  }

  @override
  void dispose() {
    _pushTapSub?.cancel();
    _locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _handlePushPayload(String payload) {
    if (!mounted) return;
    switch (payload) {
      case 'resume_cabinet':
        RegistrationHelper.startRegistration(context, resumeCabinet: true);
        break;
      case 'open_roadmap':
        _openConductor();
        break;
      case 'open_curator':
        _openAssistant();
        break;
      case 'open_calculator':
        _selectTab(2);
        break;
      case 'open_home':
      default:
        _selectTab(0);
        break;
    }
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  void _selectTab(int idx) {
    setState(() {
      _mountedTabs[idx] = true;
      _selectedTab = idx;
    });
  }

  void _openProfile() {
    HapticFeedback.selectionClick();
    _selectTab(4);
  }

  void _openAssistant({String? stepContext, String? initialQuestion}) {
    setState(() {
      _chatStepContext = stepContext;
      _chatInitialQuestion = initialQuestion;
      _mountedTabs[1] = true;
      _selectedTab = 1;
    });
  }

  void _openConductor({int? highlightStep}) {
    setState(() {
      _conductorHighlightStep = highlightStep;
      _mountedTabs[3] = true;
      _selectedTab = 3;
    });
  }

  void _handleChatAction(String actionType) {
    switch (actionType) {
      case 'open_step_2':
        _openConductor(highlightStep: 2);
        break;
      case 'open_step_3':
        _openConductor(highlightStep: 3);
        break;
      case 'open_step_4':
        _openConductor(highlightStep: 4);
        break;
      case 'open_step_5':
      case 'open_diary':
        _openConductor(highlightStep: 5);
        break;
      case 'open_yandex_pro':
      case 'open_conductor':
        _openConductor(highlightStep: 1);
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: AppColors.bgSecondary,
      bottomNavigationBar: isKeyboardOpen ? null : RepaintBoundary(child: _buildBottomNavBar()),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedTab,
          children: [
            _mountedTabs[0]
                ? HomeHubTab(
                    onOpenProfile: _openProfile,
                    onOpenAssistant: _openAssistant,
                    onOpenConductor: _openConductor,
                  )
                : const SizedBox.shrink(),
            _mountedTabs[1]
                ? CuratorTab(
                    onOpenProfile: _openProfile,
                    stepContext: _chatStepContext,
                    initialQuestion: _chatInitialQuestion,
                    onActionRequested: _handleChatAction,
                  )
                : const SizedBox.shrink(),
            _mountedTabs[2]
                ? IncomeCalculatorTab(onOpenProfile: _openProfile)
                : const SizedBox.shrink(),
            _mountedTabs[3]
                ? RoadmapTab(
                    onOpenProfile: _openProfile,
                    highlightStep: _conductorHighlightStep,
                    onAskAssistant: (stepCtx, q) => _openAssistant(
                      stepContext: stepCtx,
                      initialQuestion: q,
                    ),
                  )
                : const SizedBox.shrink(),
            _mountedTabs[4]
                ? const ProfileScreen(isTab: true)
                : const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavBar() {
    final tabs = [
      {
        'label': _locale.tr('home'),
        'icon': PhosphorIconsRegular.house,
        'activeIcon': PhosphorIconsFill.house,
      },
      {
        'label': _locale.tr('assistant'),
        'icon': PhosphorIconsRegular.chatCircleDots,
        'activeIcon': PhosphorIconsFill.chatCircleDots,
      },
      {
        'label': _locale.tr('income'),
        'icon': PhosphorIconsRegular.calculator,
        'activeIcon': PhosphorIconsFill.calculator,
      },
      {
        'label': _locale.tr('myPath'),
        'icon': PhosphorIconsRegular.trendUp,
        'activeIcon': PhosphorIconsBold.trendUp,
      },
      {
        'label': _locale.tr('profile'),
        'icon': PhosphorIconsRegular.userCircle,
        'activeIcon': PhosphorIconsFill.userCircle,
      },
    ];

    return Container(
      padding: EdgeInsets.only(
        top: 8,
        bottom: 8 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          top: BorderSide(color: AppColors.borderDefault, width: 1),
        ),
      ),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final isSelected = _selectedTab == idx;
          final tab = tabs[idx];

          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                _selectTab(idx);
              },
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.brandPrimary : Colors.transparent,
                        borderRadius: AppRadius.rPill,
                      ),
                      child: Icon(
                        isSelected
                            ? (tab['activeIcon'] as IconData)
                            : (tab['icon'] as IconData),
                        size: 21,
                        color: isSelected ? AppColors.textPrimary : AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tab['label'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontSize: 10.5,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? AppColors.textPrimary : AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
