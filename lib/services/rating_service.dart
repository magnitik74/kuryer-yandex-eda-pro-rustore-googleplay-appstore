import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/backend_config.dart';
import '../theme/app_theme.dart';
import 'review_appstore.dart';
import 'review_googleplay.dart';
import 'review_rustore.dart';
import 'telemetry_service.dart';

typedef StoreReviewCallback = Future<bool> Function();
typedef FeedbackSaverCallback = Future<void> Function({
  required int stars,
  required String store,
  required String triggerSource,
  String? comment,
});

enum RatingOutcome {
  skippedCooldown,
  dismissed,
  feedbackSaved,
  storePrompted,
  storeUnavailable,
}

/// Mandatory Review Gate + store-isolated native rating service (.agents/AGENTS.md):
/// 1. Always shows our custom star dialog first (never invokes native review directly).
/// 2. 1-3 stars -> silently saved to internal feedback (Firestore `ratings` + eda-core event), store NOT opened.
/// 3. 4-5 stars -> invokes strictly the active store's native SDK:
///    - rustore    -> review_rustore.dart (RuStore Review SDK via StoreBridge)
///    - googleplay -> review_googleplay.dart (Google Play In-App Review)
///    - appstore   -> review_appstore.dart (StoreKit In-App Review)
class RatingService {
  static final RatingService _instance = RatingService._internal();
  factory RatingService() => _instance;
  RatingService._internal();

  static const String prefLastPromptTs = 'rating_last_prompt_ts';
  static const int cooldownMs = 30 * 24 * 60 * 60 * 1000; // 30 days

  @visibleForTesting
  StoreReviewCallback ruStoreReviewer = requestRuStoreReview;

  @visibleForTesting
  StoreReviewCallback googlePlayReviewer = requestGooglePlayReview;

  @visibleForTesting
  StoreReviewCallback appStoreReviewer = requestAppStoreReview;

  @visibleForTesting
  FeedbackSaverCallback? feedbackSaverOverride;

  @visibleForTesting
  void resetForTesting() {
    ruStoreReviewer = requestRuStoreReview;
    googlePlayReviewer = requestGooglePlayReview;
    appStoreReviewer = requestAppStoreReview;
    feedbackSaverOverride = null;
  }

  /// Checks cooldown and opens our custom Review Gate dialog.
  Future<RatingOutcome> checkAndPromptRating(
    BuildContext context, {
    required String triggerSource,
    bool force = false,
  }) async {
    if (kIsWeb) return RatingOutcome.dismissed;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastTs = prefs.getInt(prefLastPromptTs) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!force && (now - lastTs) < cooldownMs) {
        return RatingOutcome.skippedCooldown;
      }

      if (!context.mounted) return RatingOutcome.dismissed;

      final result = await showDialog<_StarDialogResult>(
        context: context,
        barrierDismissible: true,
        builder: (_) => const _ReviewGateDialog(),
      );

      if (result == null || result.stars < 1 || result.stars > 5) {
        return RatingOutcome.dismissed;
      }

      final outcome = await submitStarRating(
        stars: result.stars,
        triggerSource: triggerSource,
        comment: result.comment,
      );

      if (outcome == RatingOutcome.feedbackSaved && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Спасибо за отзыв! Мы учтём его в следующем обновлении.'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
      }

      return outcome;
    } catch (e) {
      debugPrint('RatingService.checkAndPromptRating error: $e');
      return RatingOutcome.dismissed;
    }
  }

  /// Manual rating entry point (ignores cooldown, still passes through custom Review Gate).
  Future<bool> showRating(BuildContext context, {String triggerSource = 'manual'}) async {
    final outcome = await checkAndPromptRating(
      context,
      triggerSource: triggerSource,
      force: true,
    );
    return outcome == RatingOutcome.storePrompted || outcome == RatingOutcome.feedbackSaved;
  }

  /// Victory-moment entry point (respects 30-day cooldown, always passes through custom Review Gate).
  Future<bool> requestVictoryReview(
    BuildContext context, {
    bool force = false,
    String triggerSource = 'victory',
  }) async {
    final outcome = await checkAndPromptRating(
      context,
      triggerSource: triggerSource,
      force: force,
    );
    return outcome == RatingOutcome.storePrompted || outcome == RatingOutcome.feedbackSaved;
  }

  /// Core Review Gate routing logic:
  /// - 1..3 stars -> internal feedback only (store review API is NEVER invoked)
  /// - 4..5 stars -> strictly active store's native review SDK
  Future<RatingOutcome> submitStarRating({
    required int stars,
    required String triggerSource,
    String? comment,
  }) async {
    final store = BackendConfig.store;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(prefLastPromptTs, DateTime.now().millisecondsSinceEpoch);

    if (stars <= 3) {
      await _saveInternalFeedback(
        stars: stars,
        store: store,
        triggerSource: triggerSource,
        comment: comment,
      );
      return RatingOutcome.feedbackSaved;
    }

    final ok = await _invokeIsolatedStoreReview(store);
    TelemetryService().trackEvent('rating_store_prompted', {
      'stars': stars,
      'store': store,
      'trigger': triggerSource,
      'opened': ok,
    });
    return ok ? RatingOutcome.storePrompted : RatingOutcome.storeUnavailable;
  }

  Future<bool> _invokeIsolatedStoreReview(String store) async {
    switch (store) {
      case 'rustore':
        return ruStoreReviewer();
      case 'googleplay':
        return googlePlayReviewer();
      case 'appstore':
        return appStoreReviewer();
      default:
        return false;
    }
  }

  Future<void> _saveInternalFeedback({
    required int stars,
    required String store,
    required String triggerSource,
    String? comment,
  }) async {
    final customSaver = feedbackSaverOverride;
    if (customSaver != null) {
      await customSaver(
        stars: stars,
        store: store,
        triggerSource: triggerSource,
        comment: comment,
      );
      return;
    }

    final cleanComment = (comment ?? '').trim();
    TelemetryService().trackEvent('rating_feedback_submitted', {
      'stars': stars,
      'store': store,
      'trigger': triggerSource,
      if (cleanComment.isNotEmpty) 'has_comment': true,
    });

    try {
      await FirebaseFirestore.instance.collection('ratings').add({
        'stars': stars,
        'store': store,
        'trigger': triggerSource,
        'comment': cleanComment,
        'created_at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('RatingService._saveInternalFeedback firestore ignored: $e');
    }
  }
}

class _StarDialogResult {
  final int stars;
  final String? comment;
  const _StarDialogResult(this.stars, [this.comment]);
}

class _ReviewGateDialog extends StatefulWidget {
  const _ReviewGateDialog();

  @override
  State<_ReviewGateDialog> createState() => _ReviewGateDialogState();
}

class _ReviewGateDialogState extends State<_ReviewGateDialog> {
  int _selectedStars = 0;
  final TextEditingController _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  bool get _isLowRating => _selectedStars >= 1 && _selectedStars <= 3;

  void _onStarTap(int star) {
    setState(() => _selectedStars = star);
  }

  void _submit() {
    if (_selectedStars < 1) return;
    Navigator.of(context).pop(
      _StarDialogResult(
        _selectedStars,
        _isLowRating ? _commentController.text.trim() : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.bgPrimary,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.r24),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Как вам приложение?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'GolosText',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ваша оценка помогает делать «Курьер PRO Еда» удобнее каждый день',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'GolosText',
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final star = index + 1;
                final filled = star <= _selectedStars;
                return IconButton(
                  key: Key('rating_star_$star'),
                  onPressed: () => _onStarTap(star),
                  iconSize: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  icon: Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: filled ? AppColors.brandPrimary : AppColors.borderStrong,
                  ),
                );
              }),
            ),
            if (_isLowRating) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('rating_feedback_input'),
                controller: _commentController,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  hintText: 'Подскажите, что улучшить (необязательно)',
                  filled: true,
                  fillColor: AppColors.surfaceCard,
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.r12,
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                key: const Key('rating_submit_button'),
                onPressed: _selectedStars > 0 ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandPrimary,
                  foregroundColor: AppColors.textOnPrimary,
                  disabledBackgroundColor: AppColors.surfaceCard,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.r16),
                ),
                child: Text(
                  _isLowRating ? 'Отправить отзыв' : 'Оценить',
                  style: const TextStyle(
                    fontFamily: 'GolosText',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const Key('rating_later_button'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Позже',
                style: TextStyle(
                  fontFamily: 'GolosText',
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
