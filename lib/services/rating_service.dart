import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../store/store_bridge.dart';

/// Compliant store rating service (NO Review Gating).
/// Invokes the isolated native review API directly on victory moments with cooldown.
class RatingService {
  static final RatingService _instance = RatingService._internal();
  factory RatingService() => _instance;
  RatingService._internal();

  static const String _prefLastPromptTs = 'rating_last_prompt_ts';
  static const int _cooldownMs = 30 * 24 * 60 * 60 * 1000; // 30 days

  Future<void> checkAndPromptRating(BuildContext context, {required String triggerSource}) async {
    await requestVictoryReview();
  }

  Future<bool> showRating(BuildContext context) async {
    return requestVictoryReview(force: true);
  }

  /// Requests native store review directly (RuStore / Google Play / App Store) without gating.
  Future<bool> requestVictoryReview({bool force = false}) async {
    if (kIsWeb) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastTs = prefs.getInt(_prefLastPromptTs) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!force && (now - lastTs) < _cooldownMs) {
        return false;
      }
      final ok = await StoreBridge().requestInAppReview();
      if (ok) {
        await prefs.setInt(_prefLastPromptTs, now);
      }
      return ok;
    } catch (e) {
      debugPrint('RatingService.requestVictoryReview error: $e');
      return false;
    }
  }
}
