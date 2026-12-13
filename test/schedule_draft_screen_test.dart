import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/schedule/schedule_draft_screen.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/state/app_state.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await loader.load();
  });

  Future<ProviderContainer> pumpDraft(
    WidgetTester tester, {
    Size size = const Size(402, 874),
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(appStateProvider.notifier)
        .setProfile(const ElderlyProfile());
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ScheduleDraftScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('preview shows the title and all seven days', (tester) async {
    await pumpDraft(tester);
    expect(find.text('Draf jadwal'), findsOneWidget);
    for (final day in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) {
      expect(find.text(day), findsOneWidget, reason: day);
    }
    expect(
      find.text('Belum dikirim. Lansia belum bisa melihat jadwal ini.'),
      findsOneWidget,
    );
  });

  testWidgets('action buttons are present and clearly labelled', (
    tester,
  ) async {
    await pumpDraft(tester);
    expect(find.text('Setujui dan kirim ke lansia'), findsOneWidget);
    expect(find.text('Susun ulang'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets('selecting another day keeps the preview intact', (tester) async {
    await pumpDraft(tester);
    for (final day in ['Sen', 'Rab', 'Min', 'Sel']) {
      await tester.tap(find.text(day));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: day);
    }
    expect(find.text('Draf jadwal'), findsOneWidget);
  });

  testWidgets('can replace an activity from the safe catalog', (tester) async {
    final container = await pumpDraft(tester);
    await tester.tap(find.byTooltip('Edit Jalan Santai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti aktivitas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latihan Pernapasan').last);
    await tester.pumpAndSettle();
    expect(
      container
          .read(appStateProvider)
          .schedule
          .activitiesForDay(1)
          .any((item) => item.title == 'Latihan Pernapasan'),
      isTrue,
    );
    expect(container.read(appStateProvider).scheduleApproved, isFalse);
  });

  testWidgets('can delete then add an activity from the screen', (
    tester,
  ) async {
    final container = await pumpDraft(tester);
    int count() => container.read(appStateProvider).schedule.activities.length;
    final before = count();
    await tester.tap(find.byTooltip('Edit Jalan Santai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus aktivitas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(count(), before - 1);

    await tester.ensureVisible(find.text('Tambah aktivitas'));
    await tester.tap(find.text('Tambah aktivitas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jalan Santai').last);
    await tester.pumpAndSettle();
    expect(count(), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Susun ulang restores the original recommendation', (
    tester,
  ) async {
    final container = await pumpDraft(tester);
    final original = container.read(appStateProvider).schedule.toJson();
    await tester.tap(find.byTooltip('Edit Jalan Santai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti aktivitas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latihan Pernapasan').last);
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).schedule.toJson(), isNot(original));
    await tester.tap(find.text('Susun ulang'));
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).schedule.toJson(), original);
    expect(
      find.text('Draf disusun ulang dari rekomendasi awal.'),
      findsOneWidget,
    );
  });

  testWidgets('Setujui approves the schedule and opens the schedule page', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(appStateProvider.notifier)
        .setProfile(const ElderlyProfile());
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ScheduleDraftScreen()),
        GoRoute(
          path: '/schedule',
          builder: (_, _) => const Scaffold(body: Text('halaman jadwal')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).scheduleApproved, isFalse);
    await tester.tap(find.text('Setujui dan kirim ke lansia'));
    await tester.pumpAndSettle();
    expect(container.read(appStateProvider).scheduleApproved, isTrue);
    expect(find.text('halaman jadwal'), findsOneWidget);
  });

  testWidgets('renders without overflow at 360dp and 320dp width', (
    tester,
  ) async {
    for (final size in const [Size(360, 800), Size(320, 640)]) {
      await pumpDraft(tester, size: size);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
