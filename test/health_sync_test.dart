import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/services/health_sync_service.dart';
import 'package:neuromove/shared/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeStore implements HealthCloudStore {
  CloudSnapshot? data;
  int saves = 0;
  @override
  Future<void> save(
    ElderlyProfile profile,
    WeeklySchedule schedule, {
    required bool approved,
  }) async {
    saves++;
    data = CloudSnapshot(
      profile: profile,
      schedule: schedule,
      approved: approved,
    );
  }

  @override
  Future<CloudSnapshot?> load() async => data;
  @override
  Future<void> delete() async => data = null;
}

Future<ProviderContainer> start(FakeStore store) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(prefs),
      healthCloudStoreProvider.overrideWithValue(store),
    ],
  );
  addTearDown(container.dispose);
  container.listen(appStateProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  const profile = ElderlyProfile(name: 'Uji', systolic: '130', diastolic: '80');

  test('profil dan jadwal ikut tersimpan, diubah, dan dihapus', () async {
    final store = FakeStore();
    final container = await start(store);
    final app = container.read(appStateProvider.notifier);
    await app.setProfile(profile);
    await pumpEventQueue();
    expect(store.saves, 0, reason: 'belum ada persetujuan');
    await app.acceptConsent();
    await app.setProfile(profile);
    await pumpEventQueue();
    expect(store.data!.profile.name, 'Uji');
    final count = store.data!.schedule!.activities.length;
    await app.removeScheduleActivity(store.data!.schedule!.activities.first.id);
    await pumpEventQueue();
    expect(store.data!.schedule!.activities.length, count - 1);
    await app.deleteProfileData();
    await pumpEventQueue();
    expect(store.data, isNull);
  });

  test('perangkat baru membaca profil dari cloud', () async {
    final store = FakeStore()
      ..data = const CloudSnapshot(profile: profile, approved: false);
    final container = await start(store);
    expect(container.read(appStateProvider).profile.name, 'Uji');
    expect(container.read(appStateProvider).hasSavedProfile, isTrue);
  });
}
