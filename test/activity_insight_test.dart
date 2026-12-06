import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:neuromove/app/app.dart';
import 'package:neuromove/app/router.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/profile/activity_insight_screen.dart';
import 'package:neuromove/features/home/home_screen.dart';
import 'package:neuromove/features/assessment/medical_referral_screen.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/services/activity_insight_service.dart';
import 'package:neuromove/shared/state/app_state.dart';
import 'package:neuromove/shared/state/cloud_account.dart';

final testMlEndpoint = Uri.parse('https://ml.example.test/predict');

Map<String, String> completeInputs() => {
  for (final key in activityInputLabels.keys)
    key: key == 'Walking_Speed_ms'
        ? '0,8'
        : key == 'Exercise_Frequency_Weekly'
        ? '3'
        : '0',
};

ElderlyProfile testProfile() => ElderlyProfile.empty.copyWith(
  name: 'Contoh uji',
  birthDate: DateTime(1960, 1, 1),
  gender: 'P',
  height: '160',
  weight: '60',
  systolic: '120',
  diastolic: '80',
  mmse: 29,
  gds: 1,
  activityInputs: completeInputs(),
);

void main() {
  setUpAll(() async {
    final font = FontLoader('Poppins');
    for (final face in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/Poppins-$face.ttf'));
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  test(
    'API sends exactly the 19 training features without identifying fields',
    () async {
      final client = MockClient((request) async {
        expect(request.url, testMlEndpoint);
        expect(request.headers.containsKey('authorization'), isFalse);
        final body = jsonDecode(request.body) as Map;
        expect(body.keys, ['features']);
        final features = body['features'] as Map;
        expect(features.length, 19);
        expect(
          features.keys,
          containsAll([
            'Age',
            'Sex',
            'Height',
            'Weight',
            'BMI',
            ...activityInputLabels.keys,
          ]),
        );
        expect(features['Sex'], 'Female');
        expect(features['Walking_Speed_ms'], .8);
        expect(features['BMI'], 23.44);
        expect(features['Fatigue'], 0);
        expect(features['Fatigue'], isA<int>());
        for (final private in [
          'name',
          'email',
          'MMSE_Score',
          'GDS',
          'Systolic_BP',
          'birthDate',
        ]) {
          expect(features.containsKey(private), isFalse);
        }
        return http.Response(
          '{"prediction":"High","target":"Physical_Activity_Level","probabilities":{"High":0.8}}',
          200,
        );
      });
      final result = await ActivityInsightService(
        client,
        endpoint: testMlEndpoint,
      ).predict(testProfile());
      expect(result.level, 'high');
      expect(result.label, 'Tinggi');
    },
  );

  test(
    'predict throws FormatException when ML_API_URL is not configured',
    () async {
      var requests = 0;
      final service = ActivityInsightService(
        MockClient((_) async {
          requests++;
          return http.Response('{}', 500);
        }),
      );
      await expectLater(service.predict(testProfile()), throwsFormatException);
      expect(requests, 0);
    },
  );

  test('invalid input and both referral paths never call the API', () async {
    var requests = 0;
    final service = ActivityInsightService(
      MockClient((_) async {
        requests++;
        return http.Response('{}', 500);
      }),
      endpoint: testMlEndpoint,
    );
    final profile = testProfile();
    for (final invalid in [
      profile.copyWith(gds: 11),
      profile.copyWith(
        mmse: 0,
        gds: 9,
        systolic: '160',
        diastolic: '100',
        birthDate: DateTime(1930),
        weight: '90',
      ),
      profile.copyWith(
        activityInputs: {...completeInputs(), 'Walking_Speed_ms': 'NaN'},
      ),
      profile.copyWith(
        activityInputs: {...completeInputs(), 'Muscle_Weakness': '2'},
      ),
      profile.copyWith(
        activityInputs: {...completeInputs(), 'ADL_Score': '1.5'},
      ),
      profile.copyWith(gender: ''),
      profile.copyWith(height: '0'),
    ]) {
      await expectLater(service.predict(invalid), throwsFormatException);
    }
    expect(requests, 0);
  });

  test(
    'bad API payloads, server errors and offline failures are recoverable',
    () async {
      for (final response in [
        http.Response(
          '{"prediction":"safe","target":"Physical_Activity_Level"}',
          200,
        ),
        http.Response(
          '{"prediction":12,"target":"Physical_Activity_Level"}',
          200,
        ),
        http.Response('{"prediction":"low"}', 200),
        http.Response('{"prediction":"low","target":"Diagnosis"}', 200),
        http.Response('not json', 200),
        http.Response('["low"]', 200),
        http.Response('private server diagnostic', 503),
      ]) {
        await expectLater(
          ActivityInsightService(
            MockClient((_) async => response),
            endpoint: testMlEndpoint,
          ).predict(testProfile()),
          throwsA(anything),
        );
      }
      await expectLater(
        ActivityInsightService(
          MockClient((_) async => throw TimeoutException('offline')),
          endpoint: testMlEndpoint,
        ).predict(testProfile()),
        throwsA(isA<TimeoutException>()),
      );
    },
  );

  test(
    'insight persists per account and never changes edited schedule, approval or progress',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ProviderContainer account(String id) => ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          accountIdProvider.overrideWithValue(id),
        ],
      );
      final alice = account('alice');
      addTearDown(alice.dispose);
      final controller = alice.read(appStateProvider.notifier);
      await controller.setProfile(testProfile());
      final activityId = alice
          .read(appStateProvider)
          .schedule
          .activities
          .first
          .id;
      await controller.replaceScheduleActivity(activityId, 'relaxation');
      await controller.approveSchedule();
      await controller.toggleExercise(
        alice.read(appStateProvider).schedule.activities.first.id,
      );
      final before = alice.read(appStateProvider);
      final profile = await controller.saveActivityInputs({
        ...completeInputs(),
        'Exercise_Frequency_Weekly': '2',
      });
      for (final level in ['low', 'moderate', 'high']) {
        expect(
          await controller.setActivityInsight(
            ActivityInsight(level: level, generatedAt: DateTime(2026, 10, 20)),
            profile,
          ),
          isTrue,
        );
        expect(
          alice.read(appStateProvider).schedule.toJson(),
          before.schedule.toJson(),
        );
        expect(
          alice.read(appStateProvider).scheduleApproved,
          before.scheduleApproved,
        );
        expect(
          alice.read(appStateProvider).progressHistory,
          before.progressHistory,
        );
        expect(alice.read(appStateProvider).assessment, before.assessment);
      }
      final bob = account('bob');
      addTearDown(bob.dispose);
      expect(bob.read(appStateProvider).activityInsight, isNull);
      expect(bob.read(appStateProvider).profile.activityInputs, isEmpty);
      final restored = account('alice');
      addTearDown(restored.dispose);
      expect(restored.read(appStateProvider).activityInsight?.level, 'high');
      expect(
        restored
            .read(appStateProvider)
            .profile
            .activityInputs['Exercise_Frequency_Weekly'],
        '2',
      );
      expect(
        restored.read(appStateProvider).schedule.toJson(),
        before.schedule.toJson(),
      );
      expect(prefs.getString('activity_insight_v1'), isNull);
      await controller.setProfile(profile.copyWith(gds: 11));
      expect(
        await controller.setActivityInsight(
          ActivityInsight(level: 'high', generatedAt: DateTime.now()),
          profile,
        ),
        isFalse,
      );
      expect(alice.read(appStateProvider).activityInsight, isNull);
      expect(alice.read(appStateProvider).schedule.activities, isEmpty);
    },
  );

  test(
    'corrupt and mismatched stored insights do not prevent startup or alter rules',
    () async {
      final profile = testProfile();
      for (final raw in [
        'broken json',
        jsonEncode({
          'profileFingerprint': jsonEncode(profile.toJson()),
          'level': 'unknown',
        }),
        jsonEncode({
          'profileFingerprint': jsonEncode(profile.toJson()),
          'level': 'high',
          'generatedAt': 12,
        }),
        jsonEncode({
          'profileFingerprint': 'old profile',
          'level': 'high',
          'generatedAt': '2026-10-20',
        }),
      ]) {
        SharedPreferences.setMockInitialValues({
          'profile_v1': jsonEncode(profile.toJson()),
          'activity_insight_v1': raw,
        });
        final container = ProviderContainer(
          overrides: [
            preferencesProvider.overrideWithValue(
              await SharedPreferences.getInstance(),
            ),
          ],
        );
        expect(container.read(appStateProvider).activityInsight, isNull);
        expect(
          container.read(appStateProvider).schedule.activities,
          isNotEmpty,
        );
        container.dispose();
      }
    },
  );

  Future<ProviderContainer> show(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) handler, {
    ElderlyProfile? profile,
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = MockClient(handler);
    addTearDown(client.close);
    final container = ProviderContainer(
      overrides: [
        activityInsightServiceProvider.overrideWithValue(
          ActivityInsightService(client, endpoint: testMlEndpoint),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(appStateProvider.notifier)
        .setProfile(profile ?? testProfile());
    await container.read(appStateProvider.notifier).approveSchedule();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const ActivityInsightScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'separate consent is required for every request and high output is an insight only',
    (tester) async {
      var requests = 0;
      final container = await show(tester, (_) async {
        requests++;
        return http.Response(
          '{"prediction":"High","target":"Physical_Activity_Level"}',
          200,
        );
      });
      final schedule = container.read(appStateProvider).schedule;
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/ml/form.png'),
      );
      await tap(tester, 'Simpan input ML tanpa mengirim');
      expect(requests, 0);
      await tap(tester, 'Analisis tingkat aktivitas');
      expect(
        find.textContaining('kebijakan retensinya belum diverifikasi'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/ml/consent.png'),
      );
      await tap(tester, 'Batal');
      expect(requests, 0);
      expect(container.read(appStateProvider).activityInsight, isNull);
      await tap(tester, 'Analisis tingkat aktivitas');
      await tap(tester, 'Setuju, kirim');
      expect(requests, 1);
      expect(find.text('Aktivitas Tinggi'), findsOneWidget);
      expect(container.read(appStateProvider).schedule, same(schedule));
      expect(container.read(appStateProvider).scheduleApproved, isTrue);
      await container
          .read(appStateProvider.notifier)
          .setActivityInsight(
            ActivityInsight(
              level: 'high',
              generatedAt: DateTime(2026, 10, 20, 10),
            ),
            container.read(appStateProvider).profile,
          );
      await tester.ensureVisible(
        find.text('Analisis tambahan, bukan penentu latihan'),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/ml/result.png'),
      );
      await tap(tester, 'Analisis tingkat aktivitas');
      expect(find.text('Kirim data untuk insight ML?'), findsOneWidget);
      await tap(tester, 'Batal');
      expect(requests, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'offline API does not lock the form or remove the rule-based schedule',
    (tester) async {
      final container = await show(
        tester,
        (_) async => throw http.ClientException('private network diagnostic'),
      );
      final schedule = container.read(appStateProvider).schedule;
      await tap(tester, 'Analisis tingkat aktivitas');
      await tap(tester, 'Setuju, kirim');
      expect(
        find.textContaining('Periksa koneksi dan coba lagi'),
        findsOneWidget,
      );
      expect(find.textContaining('private network diagnostic'), findsNothing);
      expect(container.read(appStateProvider).schedule, same(schedule));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Analisis tingkat aktivitas'),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.text('Lanjut tanpa analisis ML'), findsOneWidget);
    },
  );

  testWidgets(
    'a late API response cannot overwrite a changed profile or referral',
    (tester) async {
      final response = Completer<http.Response>();
      var requests = 0;
      final container = await show(tester, (_) {
        requests++;
        return response.future;
      });
      await tap(tester, 'Analisis tingkat aktivitas');
      await tester.ensureVisible(find.text('Setuju, kirim'));
      await tester.tap(find.text('Setuju, kirim'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, 1);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
        isNull,
      );
      await container
          .read(appStateProvider.notifier)
          .setProfile(testProfile().copyWith(gds: 11));
      response.complete(
        http.Response(
          '{"prediction":"high","target":"Physical_Activity_Level"}',
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(appStateProvider).activityInsight, isNull);
      expect(container.read(appStateProvider).schedule.activities, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('changing profile while consent is open prevents transmission', (
    tester,
  ) async {
    var requests = 0;
    final container = await show(tester, (_) async {
      requests++;
      return http.Response('{}', 500);
    });
    await tap(tester, 'Analisis tingkat aktivitas');
    await container
        .read(appStateProvider.notifier)
        .setProfile(testProfile().copyWith(gds: 11));
    await tap(tester, 'Setuju, kirim');
    expect(requests, 0);
    expect(container.read(appStateProvider).activityInsight, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'route blocks hard-gate referral before displaying ML inputs or issuing requests',
    (tester) async {
      var requests = 0;
      final container = ProviderContainer(
        overrides: [
          activityInsightServiceProvider.overrideWithValue(
            ActivityInsightService(
              MockClient((_) async {
                requests++;
                return http.Response('{}', 500);
              }),
              endpoint: testMlEndpoint,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(appStateProvider.notifier)
          .setProfile(testProfile().copyWith(gds: 11));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const NeuroMoveApp(),
        ),
      );
      appRouter.go('/activity-insight');
      await tester.pumpAndSettle();
      expect(find.byType(MedicalReferralScreen), findsOneWidget);
      expect(find.byType(ActivityInsightScreen), findsNothing);
      expect(requests, 0);
      await tester.pumpWidget(const SizedBox());
      appRouter.go('/');
    },
  );

  testWidgets(
    'opening ML from an unchanged profile preserves the approved custom schedule',
    (tester) async {
      var requests = 0;
      final container = ProviderContainer(
        overrides: [
          activityInsightServiceProvider.overrideWithValue(
            ActivityInsightService(
              MockClient((_) async {
                requests++;
                return http.Response('{}', 500);
              }),
              endpoint: testMlEndpoint,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(appStateProvider.notifier);
      await controller.setProfile(testProfile());
      await controller.replaceScheduleActivity(
        container.read(appStateProvider).schedule.activities.first.id,
        'relaxation',
      );
      await controller.approveSchedule();
      final schedule = container.read(appStateProvider).schedule;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const NeuroMoveApp(),
        ),
      );
      appRouter.go('/activity-insight');
      await tester.pumpAndSettle();
      expect(find.byType(ActivityInsightScreen), findsOneWidget);
      expect(container.read(appStateProvider).schedule, same(schedule));
      expect(container.read(appStateProvider).scheduleApproved, isTrue);
      expect(requests, 0);
      await tester.pumpWidget(const SizedBox());
      appRouter.go('/');
    },
  );

  testWidgets(
    'ML form and consent remain usable with large text on a narrow phone',
    (tester) async {
      var requests = 0;
      await show(
        tester,
        (_) async {
          requests++;
          return http.Response('{}', 500);
        },
        scale: 2,
        size: const Size(320, 650),
      );
      await tap(tester, 'Analisis tingkat aktivitas');
      await tap(tester, 'Batal');
      expect(requests, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'incomplete profiles can leave the ML screen without initializing a request',
    (tester) async {
      var requests = 0;
      await show(tester, (_) async {
        requests++;
        return http.Response('{}', 500);
      }, profile: ElderlyProfile.empty);
      expect(find.text('Lengkapi profil'), findsOneWidget);
      expect(find.text('Analisis tingkat aktivitas'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      expect(requests, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'home shows the ML label separately without replacing the actual schedule recommendation',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(appStateProvider.notifier);
      await controller.setProfile(testProfile());
      await controller.approveSchedule();
      await controller.setActivityInsight(
        ActivityInsight(level: 'low', generatedAt: DateTime.now()),
        container.read(appStateProvider).profile,
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: HomeScreen(referenceDate: DateTime(2026, 10, 19)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Rekomendasi AI'), 300);
      expect(find.text('Rekomendasi AI'), findsOneWidget);
      expect(find.textContaining('Target berikutnya:'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Aktivitas Rendah'), 300);
      expect(find.text('Aktivitas Rendah'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
