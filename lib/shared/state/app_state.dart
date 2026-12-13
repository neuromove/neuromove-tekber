import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'cloud_account.dart';
import '../services/assessment_engine.dart';
import '../services/health_sync_service.dart';
import '../services/progress_insights.dart';

class AppState {
  const AppState({
    required this.profile,
    required this.assessment,
    required this.schedule,
    required this.progressHistory,
    this.hasSavedProfile = false,
    this.scheduleApproved = false,
    this.consentAccepted = false,
    this.activityInsight,
    this.syncError,
  });
  final String? syncError;
  final ElderlyProfile profile;
  final HealthAssessment assessment;
  final WeeklySchedule schedule;
  final List<ProgressSnapshot> progressHistory;
  final bool hasSavedProfile;
  final bool scheduleApproved;
  final bool consentAccepted;
  final ActivityInsight? activityInsight;
  AppState copyWith({
    ElderlyProfile? profile,
    HealthAssessment? assessment,
    WeeklySchedule? schedule,
    List<ProgressSnapshot>? progressHistory,
    bool? hasSavedProfile,
    bool? scheduleApproved,
    bool? consentAccepted,
    ActivityInsight? activityInsight,
    bool clearActivityInsight = false,
    String? syncError,
    bool clearSyncError = false,
  }) => AppState(
    syncError: clearSyncError ? null : syncError ?? this.syncError,
    profile: profile ?? this.profile,
    assessment: assessment ?? this.assessment,
    schedule: schedule ?? this.schedule,
    progressHistory: progressHistory ?? this.progressHistory,
    hasSavedProfile: hasSavedProfile ?? this.hasSavedProfile,
    scheduleApproved: scheduleApproved ?? this.scheduleApproved,
    consentAccepted: consentAccepted ?? this.consentAccepted,
    activityInsight: clearActivityInsight
        ? null
        : activityInsight ?? this.activityInsight,
  );
}

class AppStateController extends Notifier<AppState> {
  String _key(String key) =>
      accountStorageKey(key, ref.read(accountIdProvider));
  Future<void> _cloudQueue = Future.value();

  /// Antrean supaya urutan tulis ke database sama dengan urutan aksi pengguna.
  void _cloud(Future<void> Function(HealthCloudStore store) action) {
    final store = ref.read(healthCloudStoreProvider);
    if (store == null) return;
    _cloudQueue = _cloudQueue.then((_) async {
      try {
        await action(store);
        if (ref.mounted) state = state.copyWith(clearSyncError: true);
      } catch (_) {
        if (ref.mounted) {
          state = state.copyWith(
            syncError:
                'Belum tersinkron ke database. Data tetap ada di perangkat.',
          );
        }
      }
    });
  }

  void _sync() {
    if (!state.consentAccepted || !state.hasSavedProfile) return;
    final profile = state.profile;
    final schedule = state.schedule;
    final approved = state.scheduleApproved;
    _cloud((store) => store.save(profile, schedule, approved: approved));
  }

  /// Perangkat tanpa data lokal mengambil profil dan jadwal milik akun.
  Future<void> _restore(SharedPreferences prefs) async {
    final store = ref.read(healthCloudStoreProvider);
    if (store == null) return;
    final profileKey = _key('profile_v1');
    final scheduleKey = _key('schedule_v1');
    final approvedKey = _key('schedule_approved_v1');
    final consentKey = _key('consent_v2');
    try {
      final data = await store.load();
      if (data == null || !ref.mounted || prefs.containsKey(profileKey)) return;
      await prefs.setString(profileKey, jsonEncode(data.profile.toJson()));
      if (data.schedule case final schedule?) {
        await prefs.setString(scheduleKey, jsonEncode(schedule.toJson()));
      }
      await prefs.setBool(approvedKey, data.approved);
      await prefs.setBool(consentKey, true);
      if (ref.mounted) ref.invalidateSelf();
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(syncError: 'Data akun belum bisa dimuat.');
      }
    }
  }

  @override
  AppState build() {
    ref.watch(accountIdProvider);
    ref.watch(healthCloudStoreProvider);
    final prefs = ref.watch(preferencesProvider);
    if (prefs != null && !prefs.containsKey(_key('profile_v1'))) {
      Future.microtask(() => _restore(prefs));
    }
    ElderlyProfile? saved;
    try {
      final raw = prefs?.getString(_key('profile_v1'));
      if (raw != null) {
        saved = ElderlyProfile.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
    } on FormatException {
      /* An unreadable draft must not prevent startup. */
    } on TypeError {
      /* Ignore incompatible local data. */
    }
    final completed = prefs?.getStringList(_key('completed_v1'));
    final profile = saved ?? ElderlyProfile.empty;
    final assessment = AssessmentEngine.assess(profile);
    ActivityInsight? insight;
    try {
      final raw = prefs?.getString(_key('activity_insight_v1'));
      if (raw != null &&
          saved != null &&
          profile.canAssess &&
          !assessment.requiresReferral) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        if (data['profileFingerprint'] == jsonEncode(profile.toJson())) {
          insight = ActivityInsight.fromJson(data);
        }
      }
    } on FormatException {
      // Ignore stale or unreadable optional model output.
    } on TypeError {
      // Older profiles must still open without an ML insight.
    }
    var schedule = saved == null || !profile.canAssess
        ? const WeeklySchedule([])
        : AssessmentEngine.scheduleFor(
            profile,
            assessment,
            completedIds: completed?.toSet() ?? const {},
          );
    try {
      final raw = prefs?.getString(_key('schedule_v1'));
      if (raw != null &&
          saved != null &&
          profile.canAssess &&
          !assessment.requiresReferral) {
        final savedSchedule = WeeklySchedule.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        if (savedSchedule.zone == assessment.zone) schedule = savedSchedule;
      }
    } on FormatException {
      /* Ignore an unreadable locally edited schedule. */
    } on TypeError {
      /* Ignore incompatible local schedule data. */
    }
    var history = <ProgressSnapshot>[];
    try {
      final raw = prefs?.getString(_key('progress_v1'));
      if (raw != null) {
        history = [
          for (final item in jsonDecode(raw) as List)
            ProgressSnapshot.fromJson(item as Map<String, dynamic>),
        ];
      }
    } on FormatException {
      /* Ignore unreadable local progress. */
    } on TypeError {
      /* Ignore incompatible local progress. */
    }
    if (history.isEmpty && saved != null) {
      history = [_snapshot(profile, assessment, schedule, DateTime.now())];
    }
    return AppState(
      profile: profile,
      assessment: assessment,
      hasSavedProfile: saved != null,
      schedule: schedule,
      progressHistory: history,
      scheduleApproved:
          profile.canAssess &&
          !assessment.requiresReferral &&
          (prefs?.getBool(_key('schedule_approved_v1')) ?? false),
      consentAccepted:
          prefs == null || (prefs.getBool(_key('consent_v2')) ?? false),
      activityInsight: insight,
    );
  }

  Future<void> setProfile(
    ElderlyProfile profile, {
    DateTime? recordedAt,
  }) async {
    final prefs = ref.read(preferencesProvider);
    if (prefs != null &&
        !await prefs.setString(
          _key('profile_v1'),
          jsonEncode(profile.toJson()),
        )) {
      throw StateError('Draf tidak dapat disimpan');
    }
    final assessment = AssessmentEngine.assess(profile);
    final completedIds = {
      for (final item in state.schedule.activities)
        if (item.completed) item.id,
    };
    final schedule = profile.canAssess
        ? AssessmentEngine.scheduleFor(
            profile,
            assessment,
            completedIds: completedIds,
          )
        : WeeklySchedule(
            const [],
            zone: assessment.zone,
            reason: assessment.reason,
          );
    final history = _upsertSnapshot(
      state.hasSavedProfile ? state.progressHistory : const [],
      _snapshot(profile, assessment, schedule, recordedAt ?? DateTime.now()),
    );
    state = state.copyWith(
      profile: profile,
      assessment: assessment,
      schedule: schedule,
      progressHistory: history,
      hasSavedProfile: true,
      scheduleApproved: false,
      clearActivityInsight: true,
    );
    if (prefs != null) {
      await prefs.remove(_key('schedule_v1'));
      await prefs.remove(_key('activity_insight_v1'));
      await prefs.setBool(_key('schedule_approved_v1'), false);
    }
    await _persistHistory(history);
    _sync();
  }

  Future<ElderlyProfile> saveActivityInputs(Map<String, String> inputs) async {
    if (!state.hasSavedProfile) {
      throw StateError('Simpan profil terlebih dahulu');
    }
    final previous = state.profile;
    final updated = previous.copyWith(activityInputs: Map.unmodifiable(inputs));
    if (jsonEncode(updated.toJson()) == jsonEncode(previous.toJson())) {
      return previous;
    }
    final prefs = ref.read(preferencesProvider);
    final profileKey = _key('profile_v1');
    final insightKey = _key('activity_insight_v1');
    if (prefs != null &&
        !await prefs.setString(profileKey, jsonEncode(updated.toJson()))) {
      throw StateError('Input aktivitas gagal disimpan');
    }
    if (!ref.mounted || state.profile != previous) {
      throw StateError('Profil berubah saat menyimpan input');
    }
    state = state.copyWith(profile: updated, clearActivityInsight: true);
    if (prefs != null) await prefs.remove(insightKey);
    _sync();
    return updated;
  }

  Future<bool> setActivityInsight(
    ActivityInsight insight,
    ElderlyProfile expectedProfile,
  ) async {
    if (!state.hasSavedProfile ||
        !state.profile.canAssess ||
        state.profile != expectedProfile ||
        state.assessment.requiresReferral) {
      return false;
    }
    ActivityInsight.fromJson(insight.toJson());
    final prefs = ref.read(preferencesProvider);
    final key = _key('activity_insight_v1');
    if (prefs != null &&
        !await prefs.setString(
          key,
          jsonEncode({
            ...insight.toJson(),
            'profileFingerprint': jsonEncode(expectedProfile.toJson()),
          }),
        )) {
      throw StateError('Insight aktivitas gagal disimpan');
    }
    if (!ref.mounted || state.profile != expectedProfile) return false;
    state = state.copyWith(activityInsight: insight);
    return true;
  }

  Future<void> toggleExercise(String id) async {
    final schedule = WeeklySchedule(
      [
        for (final item in state.schedule.activities)
          item.id == id ? item.copyWith(completed: !item.completed) : item,
      ],
      zone: state.schedule.zone,
      reason: state.schedule.reason,
    );
    final history = _upsertSnapshot(
      state.progressHistory,
      _snapshot(state.profile, state.assessment, schedule, DateTime.now()),
    );
    state = state.copyWith(schedule: schedule, progressHistory: history);
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) {
      await prefs.setStringList(_key('completed_v1'), [
        for (final item in state.schedule.activities)
          if (item.completed) item.id,
      ]);
      await prefs.setString(_key('schedule_v1'), jsonEncode(schedule.toJson()));
    }
    await _persistHistory(history);
    _sync();
  }

  Future<bool> replaceScheduleActivity(
    String activityId,
    String replacementId,
  ) async {
    if (state.assessment.requiresReferral) return false;
    final currentIndex = state.schedule.activities.indexWhere(
      (item) => item.id == activityId,
    );
    final definitionIndex = activityCatalog.indexWhere(
      (item) => item.id == replacementId,
    );
    if (currentIndex < 0 || definitionIndex < 0) return false;
    final definition = activityCatalog[definitionIndex];
    if (state.schedule.zone == RiskZone.alert && !definition.suitableForAlert) {
      return false;
    }
    final current = state.schedule.activities[currentIndex];
    final duplicate = state.schedule.activities.any(
      (item) =>
          item.id != activityId &&
          item.dayIndex == current.dayIndex &&
          item.title == definition.title,
    );
    if (duplicate) return false;
    final next = ExerciseActivity(
      id: '${state.schedule.zone.name}-${current.dayIndex}-${definition.id}',
      title: definition.title,
      duration: state.schedule.zone == RiskZone.safe
          ? definition.safeDuration
          : definition.alertDuration,
      imageAsset: definition.imageAsset,
      dayIndex: current.dayIndex,
      reason: state.schedule.zone == RiskZone.safe
          ? 'Menjaga kebugaran, kekuatan, dan fungsi gerak.'
          : 'Dipilih dengan intensitas rendah sesuai zona awas.',
    );
    final activities = [...state.schedule.activities]..[currentIndex] = next;
    await _saveEditedSchedule(
      WeeklySchedule(
        activities,
        zone: state.schedule.zone,
        reason: state.schedule.reason,
      ),
    );
    return true;
  }

  Future<bool> moveScheduleActivity(String activityId, int dayIndex) async {
    if (state.assessment.requiresReferral || dayIndex < 0 || dayIndex > 6) {
      return false;
    }
    final currentIndex = state.schedule.activities.indexWhere(
      (item) => item.id == activityId,
    );
    if (currentIndex < 0) return false;
    final current = state.schedule.activities[currentIndex];
    if (current.dayIndex == dayIndex) return true;
    if (state.schedule.activitiesForDay(dayIndex).length >= 3) return false;
    if (state.schedule.activities.any(
      (item) => item.dayIndex == dayIndex && item.title == current.title,
    )) {
      return false;
    }
    final definitionIndex = activityCatalog.indexWhere(
      (item) => item.title == current.title,
    );
    if (definitionIndex < 0) return false;
    final definitionId = activityCatalog[definitionIndex].id;
    final moved = current.copyWith(
      id: '${state.schedule.zone.name}-$dayIndex-$definitionId',
      dayIndex: dayIndex,
      completed: false,
    );
    final activities = [...state.schedule.activities]..[currentIndex] = moved;
    await _saveEditedSchedule(
      WeeklySchedule(
        activities,
        zone: state.schedule.zone,
        reason: state.schedule.reason,
      ),
    );
    return true;
  }

  Future<void> removeScheduleActivity(String activityId) async {
    final activities = state.schedule.activities
        .where((item) => item.id != activityId)
        .toList();
    if (activities.length == state.schedule.activities.length) return;
    await _saveEditedSchedule(
      WeeklySchedule(
        activities,
        zone: state.schedule.zone,
        reason: state.schedule.reason,
      ),
    );
  }

  Future<bool> addScheduleActivity(int dayIndex, String definitionId) async {
    if (state.assessment.requiresReferral || dayIndex < 0 || dayIndex > 6) {
      return false;
    }
    final index = activityCatalog.indexWhere((item) => item.id == definitionId);
    if (index < 0) return false;
    final definition = activityCatalog[index];
    final safe = state.schedule.zone == RiskZone.safe;
    final today = state.schedule.activitiesForDay(dayIndex);
    if (today.length >= 3 ||
        today.any((item) => item.title == definition.title) ||
        (state.schedule.zone == RiskZone.alert &&
            !definition.suitableForAlert)) {
      return false;
    }
    await _saveEditedSchedule(
      WeeklySchedule(
        [
          ...state.schedule.activities,
          ExerciseActivity(
            id: '${state.schedule.zone.name}-$dayIndex-${definition.id}',
            title: definition.title,
            duration: safe ? definition.safeDuration : definition.alertDuration,
            imageAsset: definition.imageAsset,
            dayIndex: dayIndex,
            reason: 'Ditambahkan oleh pendamping.',
          ),
        ],
        zone: state.schedule.zone,
        reason: state.schedule.reason,
      ),
    );
    return true;
  }

  Future<void> resetScheduleDraft() async {
    if (state.assessment.requiresReferral) return;
    final completedIds = {
      for (final item in state.schedule.activities)
        if (item.completed) item.id,
    };
    await _saveEditedSchedule(
      AssessmentEngine.scheduleFor(
        state.profile,
        state.assessment,
        completedIds: completedIds,
      ),
    );
  }

  Future<void> approveSchedule() async {
    if (!state.profile.canAssess || state.assessment.requiresReferral) return;
    state = state.copyWith(scheduleApproved: true);
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) await prefs.setBool(_key('schedule_approved_v1'), true);
    _sync();
  }

  Future<void> acceptConsent() async {
    state = state.copyWith(consentAccepted: true);
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) await prefs.setBool(_key('consent_v2'), true);
  }

  Future<void> deleteProfileData() async {
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) {
      await prefs.remove(_key('profile_v1'));
      await prefs.remove(_key('schedule_v1'));
      await prefs.remove(_key('schedule_approved_v1'));
      await prefs.remove(_key('progress_v1'));
      await prefs.remove(_key('activity_insight_v1'));
    }
    const empty = ElderlyProfile.empty;
    final assessment = AssessmentEngine.assess(empty);
    state = AppState(
      profile: empty,
      assessment: assessment,
      schedule: AssessmentEngine.scheduleFor(empty, assessment),
      progressHistory: const [],
      hasSavedProfile: false,
      scheduleApproved: false,
      consentAccepted: state.consentAccepted,
      activityInsight: null,
    );
    _cloud((store) => store.delete());
  }

  Future<void> _saveEditedSchedule(WeeklySchedule schedule) async {
    state = state.copyWith(schedule: schedule, scheduleApproved: false);
    final prefs = ref.read(preferencesProvider);
    if (prefs != null) {
      await prefs.setString(_key('schedule_v1'), jsonEncode(schedule.toJson()));
      await prefs.setBool(_key('schedule_approved_v1'), false);
    }
    _sync();
  }

  Future<void> _persistHistory(List<ProgressSnapshot> history) async {
    final prefs = ref.read(preferencesProvider);
    if (prefs != null &&
        !await prefs.setString(
          _key('progress_v1'),
          jsonEncode([for (final item in history) item.toJson()]),
        )) {
      throw StateError('Riwayat progres tidak dapat disimpan');
    }
  }
}

ProgressSnapshot _snapshot(
  ElderlyProfile profile,
  HealthAssessment assessment,
  WeeklySchedule schedule,
  DateTime recordedAt,
) => ProgressSnapshot(
  recordedAt: recordedAt,
  mmse: profile.mmse,
  gds: profile.gds,
  riskScore: assessment.score,
  zone: assessment.zone,
  compliance: (schedule.progress * 100).round(),
  activeDays: schedule.activeDays,
);

List<ProgressSnapshot> _upsertSnapshot(
  List<ProgressSnapshot> history,
  ProgressSnapshot next,
) {
  final monday = _weekStart(next.recordedAt);
  final updated = [
    for (final item in history)
      if (_weekStart(item.recordedAt) != monday) item,
    next,
  ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
  return updated.length <= 4 ? updated : updated.sublist(updated.length - 4);
}

DateTime _weekStart(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

// Null storage keeps widget tests isolated; production supplies native storage.
final preferencesProvider = Provider<SharedPreferences?>(
  (ref) => null,
  dependencies: const [],
);

final appStateProvider = NotifierProvider<AppStateController, AppState>(
  AppStateController.new,
  dependencies: [
    preferencesProvider,
    accountIdProvider,
    healthCloudStoreProvider,
  ],
);

final progressAlertsProvider = Provider<List<ProgressAlert>>((ref) {
  final state = ref.watch(appStateProvider);
  return ProgressInsights.evaluate(
    assessment: state.assessment,
    schedule: state.schedule,
    history: state.progressHistory,
  );
}, dependencies: [appStateProvider]);
