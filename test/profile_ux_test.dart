import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:neuromove/app/app.dart';
import 'package:neuromove/app/router.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/profile/elderly_health_profile_screen.dart';
import 'package:neuromove/features/profile/patient_profile_screen.dart';
import 'package:neuromove/features/profile/draft_saved_screen.dart';
import 'package:neuromove/features/assessment/risk_assessment_screen.dart';
import 'package:neuromove/features/assessment/medical_referral_screen.dart';
import 'package:neuromove/shared/models/models.dart';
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
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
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
      expect(find.text('Isi angka positif dalam mmHg'), findsNWidgets(2));
      expect(find.text('Masukkan skor antara 0 dan 30'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const ValueKey('profile-name'))).top,
        lessThan(300),
      );
      expect(container.read(appStateProvider).hasSavedProfile, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'radio choices are exclusive while disease and condition checkboxes combine',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await show(tester, container, const ElderlyHealthProfileScreen());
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
      expect(groups.first.groupValue, 'P');
      await choose('Hipertensi');
      await choose('Stroke');
      final checks = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(checks[0].value, isTrue);
      expect(checks[2].value, isTrue);
      await choose('Mandiri');
      await choose('Didampingi');
      expect(
        tester
            .widgetList<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .last
            .groupValue,
        'Didampingi',
      );
      await choose('Jatuh 2 kali atau lebih dalam setahun');
      await choose('Riwayat operasi atau patah tulang <3 Bulan');
      expect(
        tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .skip(4)
            .every((tile) => tile.value == true),
        isTrue,
      );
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
      appRouter.go('/');
      await tester.pumpAndSettle();
    },
  );

  testWidgets('file selection handles selection, cancellation and failure', (
    tester,
  ) async {
    final picker = _TestFilePicker();
    FilePicker.platform = picker;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await show(tester, container, const ElderlyHealthProfileScreen());
    await tester.ensureVisible(find.text('Upload Tes MMSE'));
    await tester.tap(find.text('Upload Tes MMSE'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(picker.calls, 1);
    const name = 'hasil-asesmen-MMSE-nama-file-panjang-dari-perangkat.pdf';
    picker.result.complete(
      FilePickerResult([PlatformFile(name: name, size: 120)]),
    );
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    picker.result = Completer<FilePickerResult?>();
    await tester.ensureVisible(find.text(name));
    await tester.tap(find.text(name));
    await tester.pump();
    picker.result.complete(null);
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    picker.result = Completer<FilePickerResult?>();
    await tester.tap(find.text(name));
    await tester.pump();
    picker.result.completeError(StateError('picker unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('File belum bisa dipilih. Coba lagi.'), findsOneWidget);
    expect(picker.calls, 3);
    expect(tester.takeException(), isNull);
  });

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
}

class _TestFilePicker extends FilePicker {
  var result = Completer<FilePickerResult?>();
  int calls = 0;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) {
    calls++;
    return result.future;
  }
}
