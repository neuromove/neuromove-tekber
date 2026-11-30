import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as material_ui;
import 'package:neuromove/app/router.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/home/home_screen.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/state/app_state.dart';
import 'package:neuromove/shared/widgets/widgets.dart';

class _PendingProgressController extends AppStateController {
  final save = Completer<void>();

  @override
  Future<void> toggleExercise(String id) async {
    await save.future;
    await super.toggleExercise(id);
  }
}

void _expectReadableLabel(
  WidgetTester tester,
  String label,
  double minimumFontSize,
) {
  final finder = find.text(label);
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final style = paragraph.text.style!;
  expect(
    style.fontSize,
    greaterThanOrEqualTo(minimumFontSize),
    reason: 'Font size of "$label"',
  );

  Color? background;
  tester.element(finder).visitAncestorElements((ancestor) {
    final color = switch (ancestor.widget) {
      Material(type: MaterialType.transparency) => null,
      Material(:final color) => color,
      DecoratedBox(decoration: BoxDecoration(:final color)) => color,
      _ => null,
    };
    if (color?.a != 1) return true;
    background = color;
    return false;
  });
  expect(background, isNotNull, reason: 'Opaque background of "$label"');

  final backgroundColor = background!;
  final backgroundLuminance = backgroundColor.computeLuminance();
  final textLuminance = Color.alphaBlend(
    style.color!,
    backgroundColor,
  ).computeLuminance();
  final contrast =
      (math.max(textLuminance, backgroundLuminance) + 0.05) /
      (math.min(textLuminance, backgroundLuminance) + 0.05);
  // WCAG 2.2 AA contrast threshold for normal-sized text.
  expect(contrast, greaterThanOrEqualTo(4.5), reason: 'Contrast of "$label"');
}

void main() {
  final monday = DateTime(2026, 10, 12, 16);
  final profile = ElderlyProfile(
    name: 'Sari',
    birthDate: DateTime(1965, 1, 1),
    weight: '60',
    height: '165',
    systolic: '120',
    diastolic: '80',
    mmse: 28,
    gds: 2,
    diseases: {},
  );
  Future<void> showHome(
    WidgetTester tester,
    ProviderContainer container, {
    Size size = const Size(360, 800),
    double textScale = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: HomeScreen(referenceDate: monday),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showRoutedHome(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    appRouter.go('/home');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: appRouter,
          // The registered modules use both Material widget libraries.
          localizationsDelegates: const [
            material_ui.DefaultMaterialLocalizations.delegate,
          ],
          builder: (context, child) =>
              Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  }

  Future<void> tapHomeAction(
    WidgetTester tester,
    String label,
    String destination,
  ) async {
    final action = find.text(label);
    await tester.scrollUntilVisible(action, 200);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(
      appRouter.routerDelegate.currentConfiguration.last.matchedLocation,
      destination,
    );
  }

  testWidgets('home does not present sample data as an unsaved user profile', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await showHome(tester, container);
    expect(find.text('Soeharto'), findsNothing);
    expect(find.text('Mulai dari profil kesehatan'), findsOneWidget);
    expect(find.text('Prediksi Kesehatan anda'), findsNothing);
    expect(find.text('Kondisi anda'), findsNothing);
    expect(find.text('SELAMAT SORE!'), findsOneWidget);
  });

  testWidgets(
    'home updates the summary and distinguishes missing values from zero',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(appStateProvider.notifier);
      await controller.setProfile(
        ElderlyProfile.empty.copyWith(name: 'Sari', mmse: 0),
      );
      await showHome(tester, container, size: const Size(430, 932));

      expect(find.text('0/30'), findsOneWidget);
      expect(find.text('Belum diisi'), findsNWidgets(2));
      expect(find.text('Belum ada jadwal'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(3));
      expect(find.text('0%'), findsNothing);
      expect(find.text('Prediksi Kesehatan anda'), findsNothing);

      await controller.setProfile(profile);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('KEPATUHAN'), 200);
      expect(find.text('28/30'), findsOneWidget);
      expect(find.text('2/15'), findsOneWidget);
      expect(find.text('120/80'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Belum diisi'), findsNothing);
      expect(find.text('Belum ada jadwal'), findsNothing);
    },
  );

  testWidgets(
    'home lists all daily activities and updates completion and recommendation',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(appStateProvider.notifier).setProfile(profile);
      await container.read(appStateProvider.notifier).approveSchedule();
      await showHome(tester, container);
      expect(find.text('Jalan Santai'), findsOneWidget);
      expect(find.text('Peregangan Ringan'), findsOneWidget);
      expect(find.text('Latihan Keseimbangan'), findsOneWidget);
      for (var index = 0; index < 3; index++) {
        await tester.ensureVisible(
          find.byIcon(Icons.radio_button_unchecked).first,
        );
        await tester.tap(find.byIcon(Icons.radio_button_unchecked).first);
        await tester.pumpAndSettle();
      }
      final schedule = container.read(appStateProvider).schedule;
      expect(schedule.completedCount, 3);
      expect(
        find.text('Target hari ini selesai. Terima kasih sudah konsisten!'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('KEPATUHAN'), 200);
      expect(
        find.text('3/${schedule.activities.length} selesai'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Rekomendasi AI'), 300);
      expect(
        find.text(
          'Semua target hari ini selesai. Lihat progres Anda bersama caregiver.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('home shows loading until exercise progress has been saved', (
    tester,
  ) async {
    final controller = _PendingProgressController();
    final container = ProviderContainer(
      overrides: [appStateProvider.overrideWith(() => controller)],
    );
    addTearDown(container.dispose);
    await container.read(appStateProvider.notifier).setProfile(profile);
    await controller.approveSchedule();
    await showHome(tester, container);

    final activity = find.text('Jalan Santai');
    await tester.ensureVisible(activity);
    await tester.tap(activity);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Memperbarui progres latihan…'), findsOneWidget);

    controller.save.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('1 dari 3 target hari ini selesai'), findsOneWidget);
  });

  testWidgets(
    'home keeps draft and referral states separate from exercise checklist',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(appStateProvider.notifier).setProfile(profile);
      await showHome(tester, container);
      expect(find.text('Jadwal masih berupa draf'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);
      await container
          .read(appStateProvider.notifier)
          .setProfile(profile.copyWith(gds: 11));
      await tester.pumpAndSettle();
      expect(find.text('Latihan ditahan'), findsOneWidget);
      expect(find.text('Lihat langkah rujukan'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);
    },
  );

  testWidgets(
    'home shortcuts open registered profile, draft, assessment, and chat routes',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await showRoutedHome(tester, container);
      await tapHomeAction(tester, 'Isi profil kesehatan', '/profile');
      appRouter.pop();
      await tester.pumpAndSettle();

      await container.read(appStateProvider.notifier).setProfile(profile);
      await tester.pumpAndSettle();
      for (final (label, destination) in const [
        ('Tinjau draf jadwal', '/schedule-draft'),
        ('Detail', '/assessment'),
        ('Lihat Rekomendasi', '/ai-chat'),
      ]) {
        await tapHomeAction(tester, label, destination);
        appRouter.pop();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      }
    },
  );

  testWidgets('home tabs and daily targets open the registered modules', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(appStateProvider.notifier);
    await controller.setProfile(profile);
    await controller.approveSchedule();
    await showRoutedHome(tester, container);

    Finder tab(String label) => find.descendant(
      of: find.byType(NeuroMoveBottomNavigation),
      matching: find.text(label),
    );

    for (final (label, destination) in const [
      ('Jadwal', '/schedule'),
      ('Laporan', '/report'),
      ('Caregiver', '/caregiver'),
    ]) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(
        appRouter.routerDelegate.currentConfiguration.last.matchedLocation,
        destination,
      );
      await tester.tap(tab('Beranda'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    }
    await tapHomeAction(tester, 'Lihat Semua', '/schedule');
  });

  testWidgets('home button and tab labels meet size and contrast checks', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await showHome(tester, container);

    for (final label in ['Lengkapi profil', 'Isi profil kesehatan']) {
      await tester.scrollUntilVisible(find.text(label), 200);
      _expectReadableLabel(tester, label, 14);
    }
    for (final label in ['Beranda', 'Jadwal', 'Laporan', 'Caregiver']) {
      _expectReadableLabel(tester, label, 12);
    }

    final controller = container.read(appStateProvider.notifier);
    await controller.setProfile(profile);
    await controller.approveSchedule();
    await tester.pumpAndSettle();
    for (final label in ['Lihat Semua', 'Detail']) {
      await tester.scrollUntilVisible(find.text(label), 200);
      _expectReadableLabel(tester, label, 14);
    }
  });

  for (final size in const [Size(320, 568), Size(360, 800), Size(430, 932)]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets(
        'home scrolls without overflow at ${size.width.toInt()} dp and ${(textScale * 100).toInt()}% text',
        (tester) async {
          final container = ProviderContainer();
          addTearDown(container.dispose);
          final controller = container.read(appStateProvider.notifier);
          await controller.setProfile(
            profile.copyWith(name: 'Sari Nama Lengkap yang Lebih Panjang'),
          );
          await controller.approveSchedule();
          await showHome(tester, container, size: size, textScale: textScale);

          final scrollable = find.byType(Scrollable);
          final profileAction = find.text('Edit profil');
          await tester.scrollUntilVisible(profileAction, size.height / 3);
          await tester.pumpAndSettle();
          final paragraph = tester.renderObject<RenderParagraph>(profileAction);
          expect(
            paragraph.textScaler.scale(paragraph.text.style!.fontSize!),
            greaterThanOrEqualTo(14 * textScale),
          );
          expect(
            tester
                .getRect(scrollable)
                .contains(tester.getCenter(profileAction)),
            isTrue,
          );

          for (final label in [
            'Target Hari Ini',
            'Prediksi Kesehatan anda',
            'KEPATUHAN',
            'Lihat Rekomendasi',
          ]) {
            final content = find.text(label);
            await tester.scrollUntilVisible(content, size.height / 3);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(scrollable).contains(tester.getCenter(content)),
              isTrue,
              reason: '"$label" is visible after scrolling',
            );
          }
          expect(
            (Offset.zero & size).contains(
              tester.getCenter(find.text('Caregiver')),
            ),
            isTrue,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
