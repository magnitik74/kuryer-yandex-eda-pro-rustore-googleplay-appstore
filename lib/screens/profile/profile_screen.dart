import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:country_flags/country_flags.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/locale_service.dart';
import '../../services/rating_service.dart';
import '../../services/local_push_service.dart';
import '../../theme/app_theme.dart';
import '../main_screen.dart';

class ProfileScreen extends StatefulWidget {
  final bool isTab;
  const ProfileScreen({super.key, this.isTab = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final LocaleService _locale = LocaleService();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late String _selectedCountry;
  late String _selectedDialCode;
  late String _selectedFormat;

  final List<Map<String, String>> _countries = [
    {'id': 'ru', 'name': 'Россия', 'flag': 'RU', 'code': '+7'},
    {'id': 'kz', 'name': 'Казахстан', 'flag': 'KZ', 'code': '+7'},
    {'id': 'uz', 'name': 'Узбекистан', 'flag': 'UZ', 'code': '+998'},
    {'id': 'kg', 'name': 'Кыргызстан', 'flag': 'KG', 'code': '+996'},
    {'id': 'by', 'name': 'Беларусь', 'flag': 'BY', 'code': '+375'},
  ];

  final List<Map<String, dynamic>> _formats = [
    {'id': 'auto', 'name': 'Автокурьер', 'icon': PhosphorIcons.car},
    {'id': 'walk', 'name': 'Пеший курьер', 'icon': PhosphorIcons.person},
    {'id': 'moto', 'name': 'Мотокурьер', 'icon': PhosphorIcons.moped},
    {'id': 'bike', 'name': 'Велокурьер', 'icon': PhosphorIcons.bicycle},
  ];

  @override
  void initState() {
    super.initState();
    _locale.addListener(_onLocaleChanged);
    _nameController = TextEditingController(text: _locale.userName);
    _phoneController = TextEditingController(text: _locale.userPhone);
    _selectedCountry = _locale.workCountry;
    _selectedDialCode = _locale.phoneDialCode;
    _selectedFormat = _locale.courierType;
  }

  void _onLocaleChanged() {
    if (mounted) {
      setState(() {
        _selectedCountry = _locale.workCountry;
        _selectedDialCode = _locale.phoneDialCode;
      });
    }
  }

  @override
  void dispose() {
    _locale.removeListener(_onLocaleChanged);
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    HapticFeedback.lightImpact();
    await _locale.updateProfile(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      dialCode: _selectedDialCode,
      country: _selectedCountry,
      courierType: _selectedFormat,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_locale.tr('savedSuccessfully')),
        backgroundColor: AppColors.textPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.r20),
        title: Text(
          _locale.tr('logoutTitle'),
          style: AppTypography.headingM.copyWith(color: AppColors.textPrimary),
        ),
        content: Text(
          _locale.tr('logoutDesc'),
          style: AppTypography.bodyM,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              _locale.tr('cancel'),
              style: AppTypography.bodyM.copyWith(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandPrimary,
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
            ),
            child: Text(
              _locale.tr('logoutBtn'),
              style: AppTypography.button.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _locale.logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _confirmDeleteAccount() async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.r20),
        title: Text(
          _locale.tr('deleteAccount'),
          style: AppTypography.headingM.copyWith(color: AppColors.feedbackError),
        ),
        content: Text(
          _locale.tr('deleteConfirm'),
          style: AppTypography.bodyM,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              _locale.tr('cancel'),
              style: AppTypography.bodyM.copyWith(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.feedbackError,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
            ),
            child: Text(
              _locale.tr('delete'),
              style: AppTypography.button.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _locale.deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (route) => false,
      );
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgSecondary,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        title: Text(
          _locale.tr('profile'),
          style: AppTypography.headingM,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandPrimary,
                foregroundColor: AppColors.textPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: AppRadius.rPill),
              ),
              child: Text(
                _locale.tr('save'),
                style: AppTypography.bodyM.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Status Header Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppColors.brandPrimarySurface,
                        shape: BoxShape.circle,
                        border: Border.fromBorderSide(
                          BorderSide(color: AppColors.brandPrimary, width: 2),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _nameController.text.isNotEmpty
                              ? _nameController.text[0].toUpperCase()
                              : 'К',
                          style: AppTypography.headingL.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _locale.userName.isNotEmpty ? _locale.userName : 'Курьер PRO',
                            style: AppTypography.headingS,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$_selectedDialCode ${_locale.userPhone}',
                            style: AppTypography.bodyM.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.brandPrimarySurface,
                              borderRadius: AppRadius.rPill,
                              border: Border.all(color: AppColors.brandPrimary),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  PhosphorIcons.checkCircle,
                                  size: 14,
                                  color: AppColors.textPrimary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _locale.tr('candidateBadge'),
                                  style: AppTypography.captionBold.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Edit Info Section
              Text(_locale.tr('profileData'), style: AppTypography.headingS),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: _locale.tr('name'),
                        labelStyle: const TextStyle(color: AppColors.textSecondary),
                        filled: true,
                        fillColor: AppColors.surfaceInput,
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.r12,
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: _locale.tr('phone'),
                        labelStyle: const TextStyle(color: AppColors.textSecondary),
                        prefixText: '$_selectedDialCode ',
                        prefixStyle: AppTypography.bodyL.copyWith(fontWeight: FontWeight.w600),
                        filled: true,
                        fillColor: AppColors.surfaceInput,
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.r12,
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Format Selection
              Text(_locale.tr('format'), style: AppTypography.headingS),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: List.generate(_formats.length, (idx) {
                    final item = _formats[idx];
                    final isSelected = _selectedFormat == item['id'];
                    return ListTile(
                      leading: Icon(
                        item['icon'] as IconData,
                        color: isSelected ? AppColors.brandPrimary : AppColors.textSecondary,
                      ),
                      title: Text(item['name'] as String, style: AppTypography.bodyM),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: AppColors.brandPrimary)
                          : null,
                      onTap: () {
                        setState(() => _selectedFormat = item['id'] as String);
                      },
                    );
                  }),
                ),
              ),

              const SizedBox(height: 20),

              // Country Selection
              Text(_locale.tr('workCountry'), style: AppTypography.headingS),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: List.generate(_countries.length, (idx) {
                    final item = _countries[idx];
                    final isSelected = _selectedCountry == item['id'];
                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: CountryFlag.fromCountryCode(
                          item['flag']!,
                          height: 18,
                          width: 26,
                        ),
                      ),
                      title: Text(item['name']!, style: AppTypography.bodyM),
                      subtitle: Text(item['code']!, style: AppTypography.caption),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: AppColors.brandPrimary)
                          : null,
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedCountry = item['id']!;
                          _selectedDialCode = item['code']!;
                        });
                        await _locale.setWorkCountry(item['id']!);
                      },
                    );
                  }),
                ),
              ),

              const SizedBox(height: 20),

              // Language Selection
              Text(_locale.tr('language'), style: AppTypography.headingS),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: [
                    {'code': 'ru', 'name': 'Русский', 'flag': 'RU'},
                    {'code': 'uz', 'name': "O'zbekcha", 'flag': 'UZ'},
                    {'code': 'kg', 'name': 'Кыргызча', 'flag': 'KG'},
                    {'code': 'kz', 'name': 'Қазақша', 'flag': 'KZ'},
                    {'code': 'tg', 'name': 'Тоҷикӣ', 'flag': 'TJ'},
                  ].map((item) {
                    final isSelected = _locale.currentLang == item['code'];
                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: CountryFlag.fromCountryCode(
                          item['flag']!,
                          height: 18,
                          width: 26,
                        ),
                      ),
                      title: Text(item['name']!, style: AppTypography.bodyM),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: AppColors.brandPrimary)
                          : null,
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        await _locale.setLanguage(item['code']!);
                        setState(() {});
                      },
                    );
                  }).toList(),
                ),
              ),

              // Review App & Test Funnel Reset
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(PhosphorIcons.star, color: AppColors.brandPrimary, size: 22),
                      title: Text(
                        _locale.tr('rateApp'),
                        style: AppTypography.bodyM.copyWith(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _locale.tr('rateAppDesc'),
                        style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                      ),
                      trailing: const Icon(PhosphorIcons.caretRight, size: 16, color: AppColors.textTertiary),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        RatingService().showRating(context);
                      },
                    ),
                    const Divider(height: 1, indent: 56, color: AppColors.bgSecondary),
                    ListTile(
                      leading: const Icon(PhosphorIcons.shieldCheck, color: AppColors.textSecondary, size: 22),
                      title: Text(
                        _locale.tr('privacyPolicyLink'),
                        style: AppTypography.bodyM.copyWith(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(PhosphorIcons.arrowSquareOut, size: 16, color: AppColors.textTertiary),
                      onTap: () async {
                        await launchUrl(
                          Uri.parse('https://magnitik74.github.io/privacy-policy/'),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                    ),
                    if (kDebugMode) ...[
                      const Divider(height: 1, indent: 56, color: AppColors.bgSecondary),
                      ListTile(
                        leading: const Icon(PhosphorIcons.arrowCounterClockwise, color: AppColors.textSecondary, size: 20),
                        title: Text(
                          _locale.tr('resetStage'),
                          style: AppTypography.bodyM,
                        ),
                        subtitle: Text(
                          '${_locale.tr('currentStage')}: ${_locale.curatorStage}',
                          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                        ),
                        trailing: const Icon(PhosphorIcons.caretRight, size: 16, color: AppColors.textTertiary),
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          await _locale.setCuratorStage(1);
                          await LocalPushService().scheduleStagePushes(1);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(_locale.tr('funnelResetSuccess')),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
                              ),
                            );
                            setState(() {});
                          }
                        },
                      ),
                      const Divider(height: 1, indent: 56, color: AppColors.bgSecondary),
                      ListTile(
                        leading: const Icon(PhosphorIcons.bell, color: AppColors.brandPrimary, size: 22),
                        title: const Text(
                          'Проверить уведомления',
                          style: AppTypography.bodyM,
                        ),
                        subtitle: const Text(
                          'Отправить мгновенный тестовый пуш на экран',
                          style: AppTypography.caption,
                        ),
                        trailing: const Icon(PhosphorIcons.caretRight, size: 16, color: AppColors.textTertiary),
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          final granted = await LocalPushService().requestPermissions();
                          await LocalPushService().showInstantPush(
                            id: 777,
                            title: 'Курьер PRO Еда • Проверка',
                            body: '🔔 Отлично! Уведомления успешно доставлены на ваше устройство!',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(granted
                                    ? 'Тестовый пуш отправлен!'
                                    : 'Пуш отправлен (проверьте системные разрешения)'),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Account Actions: Logout & Delete
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: AppRadius.r16,
                  boxShadow: AppShadows.xs,
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        PhosphorIcons.signOut,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                      title: Text(
                        _locale.tr('logoutTitle'),
                        style: AppTypography.bodyM.copyWith(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(PhosphorIcons.caretRight, size: 16, color: AppColors.textTertiary),
                      onTap: _confirmLogout,
                    ),
                    const Divider(height: 1, indent: 56, color: AppColors.bgSecondary),
                    ListTile(
                      leading: const Icon(
                        PhosphorIcons.trash,
                        color: AppColors.feedbackError,
                        size: 20,
                      ),
                      title: Text(
                        _locale.tr('deleteAccount'),
                        style: AppTypography.bodyM.copyWith(
                          color: AppColors.feedbackError,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(PhosphorIcons.caretRight, size: 16, color: AppColors.feedbackError),
                      onTap: _confirmDeleteAccount,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
