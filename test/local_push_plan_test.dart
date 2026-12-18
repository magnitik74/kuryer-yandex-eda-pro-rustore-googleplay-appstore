import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fast_courier_app/services/local_push_plan.dart';

bool _isInDaytimeWindow(DateTime dt) {
  final mins = dt.hour * 60 + dt.minute;
  return mins >= LocalPushPlan.dayStartMinutes && mins <= LocalPushPlan.dayEndMinutes;
}

void main() {
  group('LocalPushPlan daytime clamping (09:30..20:30, zero night spam)', () {
    test('Clamps early morning and late night times strictly into 09:30..20:30', () {
      final early = LocalPushPlan.clampToDaytimeWindow(DateTime(2026, 12, 18, 3, 15), jitterSeed: 4);
      expect(_isInDaytimeWindow(early), true);
      expect(early.day, 18);
      expect(early.hour, 9);

      final lateNight = LocalPushPlan.clampToDaytimeWindow(DateTime(2026, 12, 18, 22, 45), jitterSeed: 7);
      expect(_isInDaytimeWindow(lateNight), true);
      expect(lateNight.day, 19);
      expect(lateNight.hour, 9);

      final daytime = LocalPushPlan.clampToDaytimeWindow(DateTime(2026, 12, 18, 14, 20));
      expect(daytime, DateTime(2026, 12, 18, 14, 20));
    });

    test('Sweep across all 24 start hours guarantees 0 night pushes for Track A and Track B', () {
      for (int startHour = 0; startHour < 24; startHour++) {
        final start = DateTime(2026, 12, 18, startHour, 10);

        final trackA = LocalPushPlan.buildPreRegistrationPlan(nowLocal: start);
        expect(trackA.length, 7, reason: 'Track A must schedule all 7 pushes at startHour=$startHour');
        for (final item in trackA) {
          expect(
            _isInDaytimeWindow(item.localFireTime),
            true,
            reason: 'Track A push #${item.id} fell outside daytime window at startHour=$startHour: ${item.localFireTime}',
          );
        }

        final trackB = LocalPushPlan.buildTwentyDayMarathonPlan(
          campaignStartLocal: start,
          nowLocal: start,
          country: 'ru',
        );
        expect(trackB.length, 38, reason: 'Track B must schedule all 38 pushes at startHour=$startHour');
        expect(trackB.length, lessThanOrEqualTo(64), reason: 'Must stay below iOS 64 local notification limit');

        for (int i = 0; i < trackB.length; i++) {
          final item = trackB[i];
          expect(
            _isInDaytimeWindow(item.localFireTime),
            true,
            reason: 'Track B push #${item.id} fell outside daytime window at startHour=$startHour: ${item.localFireTime}',
          );
          if (i > 0) {
            final gapMinutes = item.localFireTime.difference(trackB[i - 1].localFireTime).inMinutes;
            expect(
              gapMinutes,
              greaterThanOrEqualTo(90),
              reason: 'Pushes #${trackB[i - 1].id} and #${item.id} are too close ($gapMinutes min) at startHour=$startHour',
            );
          }
        }
      }
    });
  });

  group('Track A (7 pushes) & Track B (38 pushes / 20 days) content and resume integrity', () {
    test('All Track B bodies are unique, localized RF vs CIS, and free of banned words/emojis', () {
      final start = DateTime(2026, 12, 18, 12, 0);
      final ruPlan = LocalPushPlan.buildTwentyDayMarathonPlan(
        campaignStartLocal: start,
        nowLocal: start,
        country: 'ru',
      );
      final kzPlan = LocalPushPlan.buildTwentyDayMarathonPlan(
        campaignStartLocal: start,
        nowLocal: start,
        country: 'kz',
      );

      expect(ruPlan.length, 38);
      expect(kzPlan.length, 38);

      // Unique IDs and bodies
      expect(ruPlan.map((e) => e.id).toSet().length, 38);
      expect(ruPlan.map((e) => e.body).toSet().length, 38);

      // RF mentions "Мой налог", CIS mentions "оператор"
      expect(ruPlan.any((e) => e.title.contains('Мой налог')), true);
      expect(kzPlan.any((e) => e.title.contains('Звонок оператора')), true);

      // Covers full 20-day CD window
      final spanDays = ruPlan.last.localFireTime.difference(start).inDays;
      expect(spanDays, 20);

      // Zero banned phrases or emojis across both tracks
      final allItems = [
        ...LocalPushPlan.buildPreRegistrationPlan(nowLocal: start),
        ...ruPlan,
        ...kzPlan,
      ];
      final bannedPattern = RegExp(r'яндекс|кэфы горят|гарантированн|зафиксированн', caseSensitive: false);
      final emojiPattern = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true);

      for (final item in allItems) {
        final combined = '${item.title} ${item.body}';
        expect(bannedPattern.hasMatch(combined), false, reason: 'Banned phrase in: $combined');
        expect(emojiPattern.hasMatch(combined), false, reason: 'System emoji found in: $combined');
      }
    });

    test('Mid-campaign resume skips elapsed days without replaying Day 0', () {
      final start = DateTime(2026, 12, 1, 12, 0);
      final daySix = DateTime(2026, 12, 7, 15, 0);

      final remaining = LocalPushPlan.buildTwentyDayMarathonPlan(
        campaignStartLocal: start,
        nowLocal: daySix,
        country: 'ru',
      );

      expect(remaining.length, lessThan(38));
      expect(remaining.length, greaterThan(15));
      for (final item in remaining) {
        expect(item.localFireTime.isAfter(daySix), true);
      }
    });

    test('Manifest & LocalPushService compliance: BootReceiver present, no exact alarm, UTC epoch scheduling', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('RECEIVE_BOOT_COMPLETED'), true);
      expect(manifest.contains('ScheduledNotificationBootReceiver'), true);
      expect(manifest.contains('SCHEDULE_EXACT_ALARM'), false);

      final svcSrc = File('lib/services/local_push_service.dart').readAsStringSync();
      expect(svcSrc.contains('inexactAllowWhileIdle'), true);
      expect(svcSrc.contains('tz.local'), false, reason: 'Must convert true local DateTime to tz.UTC epoch ms');
      expect(svcSrc.contains('tz.UTC'), true);
    });
  });
}
