import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/caregiver/caregiver_monitor_screen.dart';
import 'package:neuromove/shared/services/caregiver_notes_service.dart';
import 'package:neuromove/shared/state/app_state.dart';

void main() {
  testWidgets('caregiver notes support create, read, and delete with storage', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CaregiverMonitorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Catatan Harian Caregiver'), findsOneWidget);
    expect(find.text('Belum ada catatan caregiver.'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('caregiver-note-input')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('caregiver-note-input')),
      'Tensi stabil setelah jalan pagi',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('caregiver-note-add')),
    );
    await tester.tap(find.byKey(const ValueKey('caregiver-note-add')));
    await tester.pumpAndSettle();

    expect(find.text('Tensi stabil setelah jalan pagi'), findsOneWidget);
    expect(container.read(caregiverNotesProvider).notes.length, 1);
    expect(prefs.getString('caregiver_notes_v1'), contains('Tensi stabil'));

    ScaffoldMessenger.of(tester.element(find.byType(CaregiverMonitorScreen)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();

    final noteId = container.read(caregiverNotesProvider).notes.first.id;

    // Update
    await tester.ensureVisible(find.byKey(ValueKey('edit-note-$noteId')));
    await tester.tap(find.byKey(ValueKey('edit-note-$noteId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('caregiver-note-edit')),
      'Tensi naik sedikit',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(
      container.read(caregiverNotesProvider).notes.single.note,
      'Tensi naik sedikit',
    );
    expect(prefs.getString('caregiver_notes_v1'), contains('Tensi naik'));
    ScaffoldMessenger.of(tester.element(find.byType(CaregiverMonitorScreen)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('delete-note-$noteId')));
    await tester.tap(find.byKey(ValueKey('delete-note-$noteId')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus catatan?'), findsOneWidget);

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Tensi naik sedikit'), findsNothing);
    expect(container.read(caregiverNotesProvider).notes, isEmpty);
    expect(find.text('Belum ada catatan caregiver.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
