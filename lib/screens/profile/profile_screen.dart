import 'package:country_flags/country_flags.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/locale_service.dart';
import '../../services/local_push_service.dart';
import '../../services/rating_service.dart';
import '../../theme/app_theme.dart';
import '../main_screen.dart';
import '../onboarding/onboarding_v51_screen.dart';

/// 5th Tab ProfileScreen with full 2-state lifecycle:
/// - State 1 (Guest / First visit): Clean "Создать профиль" form (Name + Phone + Dial Code)
/// - State 2 (Active profile): Editable profile + Language/Country/Format + Save +
///   "Удалить профиль и все данные" (wipes local prefs + sends DELETE /v1/lead to VPS, returning to State 1)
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
  String? _createError;
  bool _pushesEnabled = true;

  final List<Map<String, String>> _countries = const [
    {'id': 'ru', 'name': 'Россия', 'flag': 'RU', 'code': '+7'},
    {'id': 'kz', 'name': 'Казахстан', 'flag': 'KZ', 'code': '+7'},
    {'id': 'uz', 'name': 'Узбекистан', 'flag': 'UZ', 'code': '+998'},
    {'id': 'kg', 'name': 'Кыргызстан', 'flag': 'KG', 'code': '+996'},
    {'id': 'by', 'name': 'Беларусь', 'flag': 'BY', 'code': '+375'},
  ];

  final List<Map<String, dynamic>> _formats = const [
    {'id': 'auto', 'name': 'Автокурьер', 'icon': PhosphorIconsRegular.car},
    {'id': 'bike', 'name': 'Велокурьер', 'icon': PhosphorIconsRegular.bicycle},
    {'id': 'walk', 'name': 'Пеший курьер', 'icon': PhosphorIconsRegular.personSimpleWalk},
    {'id': 'moto', 'name': 'Электро / Мото', 'icon': PhosphorIconsRegular.moped},
  ];

  final List<Map<String, String>> _languages = const [
    {'id': 'ru', 'name': 'Русский'},
    {'id': 'uz', 'name': 'Oʻzbekcha'},
    {'id': 'kz', 'name': 'Қазақша'},
    {'id': 'kg', 'name': 'Кыргызча'},
    {'id': 'tg', 'name': 'Тоҷикӣ'},
  ];

  @override
  void initState() {
    super.initState();
    _locale.addListener(_onLocaleChanged);
    _syncControllersFromLocale();
    _loadPushPreference();
  }

  Future<void> _loadPushPreference() async {
    final enabled = await LocalPushService().isEnabled();
    if (mounted) {
      setState(() => _pushesEnabled = enabled);
    }
  }

  Future<void> _togglePushes(bool value) async {
    HapticFeedback.selectionClick();
    setState(() => _pushesEnabled = value);
    await LocalPushService().setEnabled(value);
  }

  void _syncControllersFromLocale() {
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
        _selectedFormat = _locale.courierType;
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

  Future<void> _createProfile() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (name.isEmpty || digits.length < 7) {
      setState(() {
        _createError = 'Введите имя и корректный номер (минимум 7 цифр)';
      });
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _createError = null);
    await _locale.updateProfile(
      name: name,
      phone: phone,
      dialCode: _selectedDialCode,
      country: _selectedCountry,
      courierType: _selectedFormat,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Профиль создан и сохранён'),
        backgroundColor: AppColors.textPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
      ),
    );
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

  Future<void> _confirmDeleteAccount() async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Удалить профиль и данные?',
          style: AppTypography.headingM.copyWith(fontWeight: FontWeight.w800),
        ),
        content: Text(
          _locale.tr('deleteConfirm'),
          style: AppTypography.bodyM.copyWith(color: AppColors.textSecondary),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              _locale.tr('delete'),
              style: AppTypography.button.copyWith(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _locale.deleteAccount();
      _nameController.clear();
      _phoneController.clear();
      if (!mounted) return;
      if (widget.isTab) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Профиль и все данные удалены'),
            backgroundColor: AppColors.textPrimary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.r12),
          ),
        );
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _openPrivacy() async {
    final uri = Uri.parse('https://magnitik74.github.io/privacy-policy/');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final bool isCreated = _locale.isProfileCreated;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        backgroundColor: AppColors.bgPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text(
          isCreated ? _locale.tr('profile') : 'Профиль курьера',
          style: AppTypography.headingL.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        actions: isCreated
            ? [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandPrimary,
                      foregroundColor: AppColors.textPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      _locale.tr('save'),
                      style: AppTypography.bodyS.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: isCreated ? _buildActiveState() : _buildCreateState(),
        ),
      ),
    );
  }

  Widget _buildCreateState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Создайте профиль, чтобы сохранить настройки страны, дневник заказов и прогресс шагов',
          style: AppTypography.bodyS.copyWith(
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ваше имя',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Например, Александр',
                  hintStyle: const TextStyle(color: AppColors.textTertiary),
                  filled: true,
                  fillColor: AppColors.bgPrimary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Номер телефона',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.bgPrimary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedDialCode,
                        items: const ['+7', '+998', '+996', '+375']
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedDialCode = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: '999 123-45-67',
                        hintStyle: const TextStyle(color: AppColors.textTertiary),
                        filled: true,
                        fillColor: AppColors.bgPrimary,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              if (_createError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _createError!,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.feedbackError,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _createProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandPrimary,
                    foregroundColor: AppColors.textPrimary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  child: Text(
                    'Создать профиль',
                    style: AppTypography.button.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildPushToggleCard(),
        const SizedBox(height: 16),
        _buildPrivacyCard(),
        const SizedBox(height: 16),
        _buildOnboardingReplayRow(),
      ],
    );
  }

  Widget _buildActiveState() {
    final initial = _locale.userName.isNotEmpty ? _locale.userName[0].toUpperCase() : 'К';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.bgPrimary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: AppTypography.headingM.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _locale.userName.isNotEmpty ? _locale.userName : 'Курьер',
                      style: AppTypography.bodyM.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.feedbackSuccess,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Профиль активен',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.feedbackSuccess,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Имя',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.bgPrimary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Телефон',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  prefixText: '$_selectedDialCode ',
                  filled: true,
                  fillColor: AppColors.bgPrimary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Страна доставок',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _countries.map((c) {
                  final active = _selectedCountry == c['id'];
                  return ChoiceChip(
                    avatar: CountryFlag.fromCountryCode(
                      c['flag']!,
                      height: 14,
                      width: 20,
                      shape: const RoundedRectangle(3),
                    ),
                    label: Text(c['name']!),
                    selected: active,
                    selectedColor: AppColors.textPrimary,
                    backgroundColor: AppColors.bgPrimary,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                    side: BorderSide.none,
                    onSelected: (_) {
                      setState(() {
                        _selectedCountry = c['id']!;
                        _selectedDialCode = c['code']!;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Формат доставок',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _formats.map((f) {
                  final active = _selectedFormat == f['id'];
                  return ChoiceChip(
                    label: Text(f['name'] as String),
                    selected: active,
                    selectedColor: AppColors.brandPrimary,
                    backgroundColor: AppColors.bgPrimary,
                    labelStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    side: BorderSide.none,
                    onSelected: (_) => setState(() => _selectedFormat = f['id'] as String),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Язык интерфейса',
                style: AppTypography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _languages.map((l) {
                  final active = _locale.currentLang == l['id'];
                  return ChoiceChip(
                    label: Text(l['name']!),
                    selected: active,
                    selectedColor: AppColors.textPrimary,
                    backgroundColor: AppColors.bgPrimary,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                    side: BorderSide.none,
                    onSelected: (_) => _locale.setLanguage(l['id']!),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildPushToggleCard(),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              ListTile(
                title: Text(
                  'Политика конфиденциальности',
                  style: AppTypography.bodyM.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: const Icon(PhosphorIconsRegular.caretRight, size: 16, color: AppColors.textTertiary),
                onTap: _openPrivacy,
              ),
              const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.borderDefault),
              ListTile(
                title: Text(
                  'Удалить профиль и все данные',
                  style: AppTypography.bodyM.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.feedbackError,
                  ),
                ),
                trailing: const Icon(PhosphorIconsRegular.caretRight, size: 16, color: AppColors.feedbackError),
                onTap: _confirmDeleteAccount,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildOnboardingReplayRow(),
        if (kDebugMode) ...[
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Debug: Тестовый пуш'),
                  onTap: () => LocalPushService().sendWelcomeNotification(),
                ),
                ListTile(
                  title: const Text('Debug: Тест оценки'),
                  onTap: () => RatingService().showRating(context, triggerSource: 'profile_debug'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPushToggleCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: SwitchListTile.adaptive(
        key: const Key('profile_push_toggle'),
        value: _pushesEnabled,
        activeTrackColor: AppColors.toggleTrackOn,
        inactiveTrackColor: AppColors.toggleTrackOff,
        title: Text(
          'Напоминания о слотах',
          style: AppTypography.bodyM.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(
          'Подсказки по старту днём с 09:30 до 20:30',
          style: AppTypography.caption.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        onChanged: _togglePushes,
      ),
    );
  }

  Widget _buildPrivacyCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        title: Text(
          'Политика конфиденциальности',
          style: AppTypography.bodyM.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        trailing: const Icon(PhosphorIconsRegular.caretRight, size: 16, color: AppColors.textTertiary),
        onTap: _openPrivacy,
      ),
    );
  }

  Widget _buildOnboardingReplayRow() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        title: Text(
          'Посмотреть вводный экран заново',
          style: AppTypography.bodyM.copyWith(
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        trailing: const Icon(PhosphorIconsRegular.caretRight, size: 16, color: AppColors.textTertiary),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const OnboardingV51Screen()),
          );
        },
      ),
    );
  }
}
