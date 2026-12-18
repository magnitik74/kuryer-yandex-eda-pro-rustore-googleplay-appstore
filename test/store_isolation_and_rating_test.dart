import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fast_courier_app/config/backend_config.dart';
import 'package:fast_courier_app/services/rating_service.dart';
import 'package:fast_courier_app/services/telemetry_service.dart';
import 'package:fast_courier_app/store/store_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storeChannel = MethodChannel('fast.courier.job/store_bridge');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BackendConfig.debugStoreOverride = null;
    RatingService().resetForTesting();
    TelemetryService().resetForTesting();
    TelemetryService().disableThirdPartySdkInTests = true;
    TelemetryService().httpClientOverride = MockClient((_) async => http.Response('{"ok":true}', 200));
  });

  tearDown(() {
    BackendConfig.debugStoreOverride = null;
    RatingService().resetForTesting();
    TelemetryService().resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storeChannel, null);
  });

  group('Review Gate logic (1-3 stars feedback only, 4-5 stars native store)', () {
    for (final lowStar in [1, 2, 3]) {
      test('Rating $lowStar star(s) saves internal feedback and NEVER opens any store', () async {
        BackendConfig.debugStoreOverride = 'rustore';

        int ruStoreCalls = 0;
        int googlePlayCalls = 0;
        int appStoreCalls = 0;
        Map<String, Object?>? savedFeedback;

        final svc = RatingService()
          ..ruStoreReviewer = () async {
            ruStoreCalls++;
            return true;
          }
          ..googlePlayReviewer = () async {
            googlePlayCalls++;
            return true;
          }
          ..appStoreReviewer = () async {
            appStoreCalls++;
            return true;
          }
          ..feedbackSaverOverride = ({
            required int stars,
            required String store,
            required String triggerSource,
            String? comment,
          }) async {
            savedFeedback = {
              'stars': stars,
              'store': store,
              'trigger': triggerSource,
              'comment': comment,
            };
          };

        final outcome = await svc.submitStarRating(
          stars: lowStar,
          triggerSource: 'unit_test',
          comment: 'Улучшить скорость',
        );

        expect(outcome, RatingOutcome.feedbackSaved);
        expect(savedFeedback, isNotNull);
        expect(savedFeedback!['stars'], lowStar);
        expect(savedFeedback!['store'], 'rustore');
        expect(savedFeedback!['comment'], 'Улучшить скорость');
        expect(ruStoreCalls, 0);
        expect(googlePlayCalls, 0);
        expect(appStoreCalls, 0);
      });
    }

    test('4-5 stars in RuStore invokes ONLY RuStore reviewer', () async {
      BackendConfig.debugStoreOverride = 'rustore';
      int ruStoreCalls = 0;
      int googlePlayCalls = 0;
      int appStoreCalls = 0;

      final svc = RatingService()
        ..ruStoreReviewer = () async {
          ruStoreCalls++;
          return true;
        }
        ..googlePlayReviewer = () async {
          googlePlayCalls++;
          return true;
        }
        ..appStoreReviewer = () async {
          appStoreCalls++;
          return true;
        };

      final outcome = await svc.submitStarRating(stars: 5, triggerSource: 'victory');

      expect(outcome, RatingOutcome.storePrompted);
      expect(ruStoreCalls, 1);
      expect(googlePlayCalls, 0);
      expect(appStoreCalls, 0);
    });

    test('4-5 stars in Google Play invokes ONLY Google Play reviewer', () async {
      BackendConfig.debugStoreOverride = 'googleplay';
      int ruStoreCalls = 0;
      int googlePlayCalls = 0;
      int appStoreCalls = 0;

      final svc = RatingService()
        ..ruStoreReviewer = () async {
          ruStoreCalls++;
          return true;
        }
        ..googlePlayReviewer = () async {
          googlePlayCalls++;
          return true;
        }
        ..appStoreReviewer = () async {
          appStoreCalls++;
          return true;
        };

      final outcome = await svc.submitStarRating(stars: 4, triggerSource: 'victory');

      expect(outcome, RatingOutcome.storePrompted);
      expect(ruStoreCalls, 0);
      expect(googlePlayCalls, 1);
      expect(appStoreCalls, 0);
    });

    test('4-5 stars in App Store invokes ONLY App Store reviewer', () async {
      BackendConfig.debugStoreOverride = 'appstore';
      int ruStoreCalls = 0;
      int googlePlayCalls = 0;
      int appStoreCalls = 0;

      final svc = RatingService()
        ..ruStoreReviewer = () async {
          ruStoreCalls++;
          return true;
        }
        ..googlePlayReviewer = () async {
          googlePlayCalls++;
          return true;
        }
        ..appStoreReviewer = () async {
          appStoreCalls++;
          return true;
        };

      final outcome = await svc.submitStarRating(stars: 5, triggerSource: 'victory');

      expect(outcome, RatingOutcome.storePrompted);
      expect(ruStoreCalls, 0);
      expect(googlePlayCalls, 0);
      expect(appStoreCalls, 1);
    });
  });

  group('Review Gate UI dialog & 30-day cooldown', () {
    testWidgets('Custom star dialog opens first: 2 stars -> feedback input, no store call', (tester) async {
      BackendConfig.debugStoreOverride = 'googleplay';
      int googlePlayCalls = 0;
      int? savedStars;
      String? savedComment;

      RatingService()
        ..googlePlayReviewer = () async {
          googlePlayCalls++;
          return true;
        }
        ..feedbackSaverOverride = ({
          required int stars,
          required String store,
          required String triggerSource,
          String? comment,
        }) async {
          savedStars = stars;
          savedComment = comment;
        };

      late Future<RatingOutcome> dialogFuture;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  dialogFuture = RatingService().checkAndPromptRating(
                    context,
                    triggerSource: 'widget_test',
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Tap 2 stars -> comment input appears
      await tester.tap(find.byKey(const Key('rating_star_2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rating_feedback_input')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('rating_feedback_input')), 'Нужна подсказка по СМС');
      await tester.tap(find.byKey(const Key('rating_submit_button')));
      await tester.pumpAndSettle();

      final outcome = await dialogFuture;
      expect(outcome, RatingOutcome.feedbackSaved);
      expect(savedStars, 2);
      expect(savedComment, 'Нужна подсказка по СМС');
      expect(googlePlayCalls, 0);
    });

    testWidgets('Custom star dialog: 5 stars -> invokes active store & enforces 30-day cooldown', (tester) async {
      BackendConfig.debugStoreOverride = 'rustore';
      int ruStoreCalls = 0;
      int googlePlayCalls = 0;

      RatingService()
        ..ruStoreReviewer = () async {
          ruStoreCalls++;
          return true;
        }
        ..googlePlayReviewer = () async {
          googlePlayCalls++;
          return true;
        };

      late BuildContext savedCtx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                savedCtx = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final firstFuture = RatingService().checkAndPromptRating(savedCtx, triggerSource: 'victory');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rating_star_5')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rating_feedback_input')), findsNothing);

      await tester.tap(find.byKey(const Key('rating_submit_button')));
      await tester.pumpAndSettle();

      expect(await firstFuture, RatingOutcome.storePrompted);
      expect(ruStoreCalls, 1);
      expect(googlePlayCalls, 0);

      // Immediate second call without force must respect 30-day cooldown
      final secondOutcome = await RatingService().checkAndPromptRating(savedCtx, triggerSource: 'victory');
      expect(secondOutcome, RatingOutcome.skippedCooldown);
      expect(ruStoreCalls, 1);
    });
  });

  group('StoreBridge MethodChannel & Gradle flavor isolation', () {
    test('RuStore flavor invokes store_bridge methods; Google Play never requests RuStore push token', () async {
      final calledMethods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(storeChannel, (call) async {
        calledMethods.add(call.method);
        switch (call.method) {
          case 'requestReview':
            return true;
          case 'getInstallReferrer':
            return 'utm_source=rustore_test';
          case 'getPushToken':
            return 'rs_tok_123';
          default:
            return false;
        }
      });

      BackendConfig.debugStoreOverride = 'rustore';
      expect(await StoreBridge().requestInAppReview(), true);
      expect(await StoreBridge().getInstallReferrer(), 'utm_source=rustore_test');
      expect(await StoreBridge().getRuStorePushToken(), 'rs_tok_123');
      expect(calledMethods, ['requestReview', 'getInstallReferrer', 'getPushToken']);

      calledMethods.clear();
      BackendConfig.debugStoreOverride = 'googleplay';
      expect(await StoreBridge().getRuStorePushToken(), isNull);
      expect(calledMethods, isEmpty);

      BackendConfig.debugStoreOverride = 'appstore';
      expect(await StoreBridge().checkForUpdate(), false);
      expect(await StoreBridge().getInstallReferrer(), isNull);
      expect(calledMethods, isEmpty);
    });

    test('Static Gradle & source-set audit: 0 RuStore SDK references outside rustore flavor', () {
      final buildGradle = File('android/app/build.gradle').readAsStringSync();
      for (final line in buildGradle.split('\n')) {
        if (line.contains('ru.rustore.sdk')) {
          expect(
            line.trim().startsWith('rustoreImplementation'),
            true,
            reason: 'RuStore SDK dependency must ONLY use rustoreImplementation: $line',
          );
        }
      }

      final gpHandler = File('android/app/src/googleplay/kotlin/fast/courier/job/StoreBridgeHandler.kt')
          .readAsStringSync();
      expect(gpHandler.contains('ru.rustore'), false);

      final mainKotlinFiles = Directory('android/app/src/main/kotlin')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.kt'));
      for (final file in mainKotlinFiles) {
        expect(
          file.readAsStringSync().contains('ru.rustore'),
          false,
          reason: 'Shared main Kotlin file must not import ru.rustore: ${file.path}',
        );
      }
    });
  });
}
