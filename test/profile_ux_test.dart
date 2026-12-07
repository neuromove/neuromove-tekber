import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:neuromove/app/app.dart';
import 'package:neuromove/app/router.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/profile/activity_insight_card.dart';
import 'package:neuromove/features/home/home_screen.dart';
import 'package:neuromove/features/profile/elderly_health_profile_screen.dart';
import 'package:neuromove/features/profile/patient_profile_screen.dart';
import 'package:neuromove/features/profile/draft_saved_screen.dart';
import 'package:neuromove/features/assessment/risk_assessment_screen.dart';
import 'package:neuromove/features/assessment/medical_referral_screen.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/services/activity_insight_service.dart';
import 'package:neuromove/shared/state/app_state.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    ProviderContainer container,
    Widget screen, {
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'invalid form reveals inline errors and scrolls to the first field',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await show(tester, container, const ElderlyHealthProfileScreen());
      await tester.ensureVisible(find.text('Lanjut Klasifikasi Risiko'));
      await tester.tap(find.text('Lanjut Klasifikasi Risiko'));
      await tester.pumpAndSettle();
      expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);
      expect(find.text('Isi usia lebih dari 0'), findsOneWidget);
      expect(find.text('Pilih jenis kelamin'), findsOneWidget);
      expect(find.text('Isi tinggi badan positif (cm)'), findsOneWidget);
      expect(find.text('Isi berat badan positif (kg)'), findsOneWidget);
      expect(find.text('Pilih Ya atau Tidak'), findsNWidgets(8));
      expect(
        tester.getRect(find.byKey(const ValueKey('profile-name'))).top,
        lessThan(300),
      );
      expect(container.read(appStateProvider).hasSavedProfile, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'profile form includes optional clinical fields, keeps radio exclusive, and computes BMI automatically',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await show(tester, container, const ElderlyHealthProfileScreen());

      expect(find.textContaining('MMSE'), findsOneWidget);
      expect(find.textContaining('GDS'), findsOneWidget);
      expect(find.textContaining('Sistolik'), findsOneWidget);
      expect(find.textContaining('Diastolik'), findsOneWidget);
      expect(find.textContaining('Tempat Lahir'), findsNothing);
      expect(find.textContaining('Tanggal Lahir'), findsNothing);

      Future<void> choose(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await choose('Laki-laki');
      await choose('Perempuan');
      final groups = tester
          .widgetList<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .toList();
      expect(groups.length, 1);
      expect(groups.first.groupValue, 'P');

      await tester.enterText(
        find.byKey(const ValueKey('profile-height')),
        '160',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-weight')),
        '64',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('profile-bmi'))).data,
        '25.00',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cancelled consent never saves data and releases the save button',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [preferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      await show(tester, container, const ElderlyHealthProfileScreen());
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Sari',
      );
      await tester.ensureVisible(find.text('Simpan Sebagai Draf'));
      await tester.tap(find.text('Simpan Sebagai Draf'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Persetujuan penggunaan data'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Setuju dan lanjut'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(container.read(appStateProvider).hasSavedProfile, isFalse);
      expect(prefs.getString('profile_v1'), isNull);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Simpan Sebagai Draf'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'referral displays every actual rule and never invents fallback conditions',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await show(tester, container, const MedicalReferralScreen());
      expect(find.text('GDS-15 > 10'), findsNothing);
      expect(
        find.text('Belum ada hasil asesmen yang memerlukan rujukan.'),
        findsOneWidget,
      );
      await container
          .read(appStateProvider.notifier)
          .setProfile(
            const ElderlyProfile(
              gds: 11,
              systolic: '170',
              specialConditions: {'Jatuh 2 kali atau lebih dalam setahun'},
            ),
          );
      await tester.pumpAndSettle();
      for (final reason
          in container.read(appStateProvider).assessment.referralReasons) {
        expect(find.text(reason), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'incomplete saved draft with a hard gate goes directly to referral',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container
          .read(appStateProvider.notifier)
          .setProfile(
            ElderlyProfile.empty.copyWith(
              name: 'Sari',
              specialConditions: {'Jatuh 2 kali atau lebih dalam setahun'},
            ),
          );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const NeuroMoveApp(),
        ),
      );
      appRouter.go('/draft');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lanjut Klasifikasi Risiko'));
      await tester.tap(find.text('Lanjut Klasifikasi Risiko'));
      await tester.pumpAndSettle();
      expect(find.byType(MedicalReferralScreen), findsOneWidget);
      expect(
        find.text('Jatuh 2 kali atau lebih dalam setahun'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Unduh Asesmen Risiko'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Lanjut ke Beranda'));
      await tester.tap(find.text('Lanjut ke Beranda'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      appRouter.go('/');
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'complete 19 ML features save profile, run ML prediction, and display result on assessment screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(402, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Map<String, dynamic>? sentFeatures;
      final container = ProviderContainer(
        overrides: [
          activityInsightServiceProvider.overrideWithValue(
            ActivityInsightService(
              MockClient((request) async {
                expect(request.headers.containsKey('authorization'), isFalse);
                sentFeatures =
                    (jsonDecode(request.body)
                            as Map<String, dynamic>)['features']
                        as Map<String, dynamic>;
                return http.Response(
                  '{"prediction":"Low","target":"Physical_Activity_Level"}',
                  200,
                );
              }),
              endpoint: Uri.parse('https://ml.example.test/predict'),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Seed stale legacy referral flags to verify the 19-feature form clears them.
      await container
          .read(appStateProvider.notifier)
          .setProfile(
            const ElderlyProfile(
              name: 'Sari Lama',
              gds: 11,
              specialConditions: {'Jatuh 2 kali atau lebih dalam setahun'},
            ),
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const NeuroMoveApp(),
        ),
      );
      appRouter.go('/profile');
      await tester.pumpAndSettle();

      Future<void> enter(String id, String value) async {
        final finder = find.byKey(ValueKey('profile-$id'));
        await tester.ensureVisible(finder);
        await tester.enterText(finder, value);
      }

      await enter('name', 'Sari Uji ML');
      await enter('age', '64.1');
      await tester.ensureVisible(find.text('Perempuan'));
      await tester.tap(find.text('Perempuan'));
      await tester.pumpAndSettle();
      await enter('height', '156.7');
      await enter('weight', '68');
      await enter('mmse', '');
      await enter('gds', '');
      await enter('systolic', '');
      await enter('diastolic', '');
      await enter('activity-Exercise_Frequency_Weekly', '0');
      await enter('activity-Walking_Speed_ms', '0.78');
      await enter('activity-ADL_Score', '45');
      await enter('activity-IADL_Score', '2');
      await enter('activity-Muscle_Tone', '3');
      await enter('activity-Coordination', '4');

      for (final key in binaryActivityInputs) {
        final dropdown = find.byKey(ValueKey('activity-$key'));
        await tester.ensureVisible(dropdown);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        final choice = key == 'Diabetes' ? 'Ya' : 'Tidak';
        await tester.tap(find.text(choice).last);
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(find.text('Lanjut Klasifikasi Risiko'));
      await tester.tap(find.text('Lanjut Klasifikasi Risiko'));
      await tester.pumpAndSettle();

      expect(sentFeatures, isNotNull);
      expect(sentFeatures!.length, 19);
      expect(sentFeatures!['Age'], 64.1);
      expect(sentFeatures!['Sex'], 'Female');
      expect(sentFeatures!['Diabetes'], 1);
      expect(sentFeatures!['Hypertension'], 0);
      expect(find.byType(RiskAssessmentScreen), findsOneWidget);
      expect(find.byType(ActivityInsightCard), findsOneWidget);
      expect(find.text('Aktivitas Rendah'), findsOneWidget);
      expect(find.text('Lanjut ke Beranda'), findsOneWidget);
      expect(container.read(appStateProvider).assessment.score, 3);
      expect(tester.takeException(), isNull);
      appRouter.go('/');
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'profile and assessment screens handle large text and landscape',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container
          .read(appStateProvider.notifier)
          .setProfile(
            const ElderlyProfile(
              name: 'Sari Nama Lengkap Panjang',
              gds: 11,
              specialConditions: {'Riwayat operasi atau patah tulang <3 Bulan'},
            ),
          );
      for (final size in const [
        Size(320, 700),
        Size(800, 360),
        Size(800, 1000),
      ]) {
        await tester.binding.setSurfaceSize(size);
        for (final screen in const <Widget>[
          ElderlyHealthProfileScreen(),
          PatientProfileScreen(),
          DraftSavedScreen(),
          RiskAssessmentScreen(),
          MedicalReferralScreen(),
        ]) {
          await show(tester, container, screen, scale: 2);
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -5000),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} at $size',
          );
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    },
  );

  testWidgets(
    'deleting saved profile removes stored profile, schedule, progress, and insight',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [preferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await container
          .read(appStateProvider.notifier)
          .setProfile(const ElderlyProfile(name: 'Sari Hapus'));
      expect(container.read(appStateProvider).hasSavedProfile, isTrue);
      expect(prefs.getString('profile_v1'), isNotNull);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const NeuroMoveApp(),
        ),
      );
      appRouter.go('/profile');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Hapus Data Profil'));
      await tester.tap(find.text('Hapus Data Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus data profil?'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(container.read(appStateProvider).hasSavedProfile, isFalse);
      expect(container.read(appStateProvider).progressHistory, isEmpty);
      expect(prefs.getString('profile_v1'), isNull);
      expect(prefs.getString('schedule_v1'), isNull);
      expect(prefs.getString('progress_v1'), isNull);
      expect(prefs.getString('activity_insight_v1'), isNull);
      expect(find.byType(HomeScreen), findsOneWidget);
      appRouter.go('/');
      await tester.pumpAndSettle();
    },
  );
}
