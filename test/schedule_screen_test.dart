import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/schedule/schedule_screen.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/state/app_state.dart';

void main() {
  // Rabu, 14 Oktober 2026 -> pekan Senin 12/10 sampai Minggu 18/10.
  final reference = DateTime(2026, 10, 14);

  setUpAll(() async {
    final loader = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await loader.load();
  });

  Future<void> pumpSchedule(
    WidgetTester tester,
    ProviderContainer container, {
    Size size = const Size(402, 1401),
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
          home: Material(child: ScheduleScreen(referenceDate: reference)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<ProviderContainer> approvedContainer() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(appStateProvider.notifier);
    await notifier.setProfile(const ElderlyProfile());
    await notifier.approveSchedule();
    return container;
  }

  testWidgets('shows seven days and the selected date from referenceDate', (
    tester,
  ) async {
    final container = await approvedContainer();
    await pumpSchedule(tester, container);
    for (final day in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) {
      expect(find.text(day), findsOneWidget, reason: day);
    }
    expect(find.text('Rabu, 14/10/2026'), findsOneWidget);
  });

  testWidgets('tapping a day chip changes the selected date', (tester) async {
    final container = await approvedContainer();
    await pumpSchedule(tester, container);
    await tester.tap(find.text('Sen'));
    await tester.pumpAndSettle();
    expect(find.text('Senin, 12/10/2026'), findsOneWidget);
    await tester.ensureVisible(find.text('Min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Min'));
    await tester.pumpAndSettle();
    expect(find.text('Minggu, 18/10/2026'), findsOneWidget);
  });

  testWidgets('activity card checkbox updates count and percentage', (
    tester,
  ) async {
    final container = await approvedContainer();
    await pumpSchedule(tester, container);
    expect(find.text('0 Dari 14 Selesai'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(find.text('1 Dari 14 Selesai'), findsOneWidget);
    expect(find.text('7%'), findsOneWidget);
  });

  testWidgets('without a saved profile the screen asks to fill the profile', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpSchedule(tester, container);
    expect(
      find.text('Lengkapi profil kesehatan untuk melihat jadwal Anda.'),
      findsOneWidget,
    );
    expect(find.text('Isi profil kesehatan'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('unapproved schedule is shown as a draft with a review button', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(appStateProvider.notifier)
        .setProfile(const ElderlyProfile());
    await pumpSchedule(tester, container);
    expect(find.textContaining('Jadwal masih berupa draf'), findsOneWidget);
    expect(find.text('Tinjau draf jadwal'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('renders without overflow at 360dp and 2x text', (tester) async {
    final container = await approvedContainer();
    await pumpSchedule(
      tester,
      container,
      size: const Size(360, 800),
      textScale: 2,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('list scrolls without overflow on a short screen', (
    tester,
  ) async {
    final container = await approvedContainer();
    await pumpSchedule(tester, container, size: const Size(360, 640));
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Tanya AI tentang jadwal'), findsOneWidget);
  });
}
