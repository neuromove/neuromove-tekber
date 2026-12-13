import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../state/cloud_account.dart';

/// Salinan cloud dari profil dan jadwal satu akun. Cache lokal tetap dipakai.
class CloudSnapshot {
  const CloudSnapshot({
    required this.profile,
    this.schedule,
    this.approved = false,
  });
  final ElderlyProfile profile;
  final WeeklySchedule? schedule;
  final bool approved;
}

abstract class HealthCloudStore {
  Future<void> save(
    ElderlyProfile profile,
    WeeklySchedule schedule, {
    required bool approved,
  });
  Future<CloudSnapshot?> load();
  Future<void> delete();
}

class SupabaseHealthStore implements HealthCloudStore {
  SupabaseHealthStore(this.client, this.userId);
  final SupabaseClient client;
  final String userId;

  static num? _number(String raw) =>
      num.tryParse(raw.trim().replaceAll(',', '.'));

  static num? _positive(String raw, num max) {
    final value = _number(raw);
    return value != null && value > 0 && value <= max ? value : null;
  }

  @override
  Future<void> save(
    ElderlyProfile profile,
    WeeklySchedule schedule, {
    required bool approved,
  }) async {
    final name = profile.name.trim();
    if (name.isEmpty) return;
    int count(String key) {
      final value =
          int.tryParse(profile.activityInputs[key]?.trim() ?? '') ?? 0;
      return value < 0 ? 0 : value;
    }

    int flag(String key) => count(key) == 1 ? 1 : 0;
    final age = profile.ageOn(DateTime.now());
    await client.from('elderly_profiles').upsert({
      'user_id': userId,
      'full_name': name.length > 150 ? name.substring(0, 150) : name,
      'age': age != null && age > 0 && age <= 130 ? age : null,
      'sex': switch (profile.gender) {
        'L' => 'Male',
        'P' => 'Female',
        _ => null,
      },
      'height_cm': _positive(profile.height, 300),
      'weight_kg': _positive(profile.weight, 500),
      'exercise_frequency_weekly': count('Exercise_Frequency_Weekly'),
      'muscle_weakness': flag('Muscle_Weakness'),
      'muscle_atrophy': flag('Muscle_Atrophy'),
      'walking_speed_ms':
          _positive(profile.activityInputs['Walking_Speed_ms'] ?? '', 99) ?? 0,
      'balance_problems': flag('Balance_Problems'),
      'gait_instability': flag('Gait_Instability'),
      'adl_score': count('ADL_Score'),
      'iadl_score': count('IADL_Score'),
      'muscle_tone': count('Muscle_Tone'),
      'coordination': count('Coordination'),
      'fatigue': flag('Fatigue'),
      'hypertension': flag('Hypertension'),
      'diabetes': flag('Diabetes'),
      'heart_disease': flag('Heart_Disease'),
      'payload': profile.toJson(),
    }, onConflict: 'user_id');

    final today = DateTime.now();
    final monday = today.subtract(
      Duration(days: today.weekday - DateTime.monday),
    );
    final row = await client
        .from('weekly_schedules')
        .upsert({
          'user_id': userId,
          'week_start': monday.toIso8601String().substring(0, 10),
          'zone': schedule.zone.name,
          'reason': schedule.reason,
          'approved': approved,
          'approved_at': approved ? today.toUtc().toIso8601String() : null,
        }, onConflict: 'user_id,week_start')
        .select('id')
        .single();
    final scheduleId = row['id'] as String;
    await client
        .from('schedule_activities')
        .delete()
        .eq('schedule_id', scheduleId);
    if (schedule.activities.isEmpty) return;
    await client.from('schedule_activities').insert([
      for (final item in schedule.activities)
        {
          'schedule_id': scheduleId,
          'user_id': userId,
          'activity_key': item.id,
          'title': item.title,
          'duration': item.duration,
          'image_asset': item.imageAsset,
          'day_index': item.dayIndex,
          'reason': item.reason,
          'completed': item.completed,
        },
    ]);
  }

  @override
  Future<CloudSnapshot?> load() async {
    final row = await client
        .from('elderly_profiles')
        .select('payload')
        .eq('user_id', userId)
        .maybeSingle();
    final payload = row?['payload'];
    if (payload is! Map<String, dynamic>) return null;
    final week = await client
        .from('weekly_schedules')
        .select('zone, reason, approved, schedule_activities(*)')
        .eq('user_id', userId)
        .order('week_start', ascending: false)
        .limit(1)
        .maybeSingle();
    return CloudSnapshot(
      profile: ElderlyProfile.fromJson(payload),
      approved: week?['approved'] as bool? ?? false,
      schedule: week == null
          ? null
          : WeeklySchedule(
              [
                for (final item
                    in (week['schedule_activities'] as List)
                        .cast<Map<String, dynamic>>())
                  ExerciseActivity(
                    id: item['activity_key'] as String,
                    title: item['title'] as String,
                    duration: item['duration'] as String,
                    imageAsset: item['image_asset'] as String? ?? '',
                    dayIndex: item['day_index'] as int,
                    reason: item['reason'] as String? ?? '',
                    completed: item['completed'] as bool? ?? false,
                  ),
              ],
              zone: RiskZone.values.byName(week['zone'] as String),
              reason: week['reason'] as String? ?? '',
            ),
    );
  }

  @override
  Future<void> delete() async {
    await client.from('weekly_schedules').delete().eq('user_id', userId);
    await client.from('elderly_profiles').delete().eq('user_id', userId);
  }
}

final healthCloudStoreProvider = Provider<HealthCloudStore?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final userId = ref.watch(accountIdProvider);
  return client == null || userId == null
      ? null
      : SupabaseHealthStore(client, userId);
}, dependencies: [supabaseClientProvider, accountIdProvider]);
