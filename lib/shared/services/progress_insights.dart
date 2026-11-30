import '../models/models.dart';

enum AlertSeverity { stable, attention, urgent }

class ProgressAlert {
  const ProgressAlert({
    required this.title,
    required this.message,
    required this.severity,
  });

  final String title, message;
  final AlertSeverity severity;
}

class ProgressInsights {
  const ProgressInsights._();

  static List<ProgressAlert> evaluate({
    required HealthAssessment assessment,
    required WeeklySchedule schedule,
    required List<ProgressSnapshot> history,
    int? currentDayIndex,
  }) {
    if (assessment.requiresReferral) {
      return [
        ProgressAlert(
          title: 'Rujukan diperlukan',
          message: assessment.referralReasons.isEmpty
              ? assessment.reason
              : assessment.referralReasons.join(' • '),
          severity: AlertSeverity.urgent,
        ),
      ];
    }

    final alerts = <ProgressAlert>[];
    if (assessment.zone == RiskZone.alert) {
      alerts.add(
        const ProgressAlert(
          title: 'Zona Awas perlu dipantau',
          message: 'Gunakan jadwal intensitas rendah dan evaluasi kondisi sebelum menambah latihan.',
          severity: AlertSeverity.attention,
        ),
      );
    }

    if (history.length >= 2) {
      final previous = history[history.length - 2];
      final latest = history.last;
      final mmseDeclined =
          previous.mmse != null &&
          latest.mmse != null &&
          latest.mmse! <= previous.mmse! - 2;
      final gdsIncreased =
          previous.gds != null &&
          latest.gds != null &&
          latest.gds! >= previous.gds! + 2;
      if (mmseDeclined || gdsIncreased) {
        alerts.add(
          const ProgressAlert(
            title: 'Perubahan skor terdeteksi',
            message: 'MMSE turun atau GDS naik sedikitnya 2 poin dibanding asesmen sebelumnya. Pertimbangkan evaluasi tenaga kesehatan.',
            severity: AlertSeverity.attention,
          ),
        );
      }
    }

    final today = (currentDayIndex ?? DateTime.now().weekday - 1).clamp(0, 6);
    final missedDays = _consecutiveMissedDays(schedule, today);
    if (missedDays >= 3) {
      alerts.add(
        ProgressAlert(
          title: 'Aktivitas terlewat $missedDays hari',
          message: 'Tanyakan kondisi lansia dan bantu mulai kembali dari aktivitas paling ringan.',
          severity: AlertSeverity.attention,
        ),
      );
    } else {
      final due = schedule.activities
          .where((item) => item.dayIndex <= today)
          .toList();
      final dueProgress = due.isEmpty
          ? 1.0
          : due.where((item) => item.completed).length / due.length;
      if (today >= 2 && dueProgress < .6) {
        alerts.add(
          ProgressAlert(
            title: 'Kepatuhan ${(dueProgress * 100).round()}%',
            message: 'Kepatuhan aktivitas yang sudah dijadwalkan berada di bawah batas pemantauan 60%.',
            severity: AlertSeverity.attention,
          ),
        );
      }
    }

    return alerts.isEmpty
        ? const [
            ProgressAlert(
              title: 'Kondisi terpantau',
              message: 'Belum ada perubahan penting dari asesmen dan aktivitas minggu ini.',
              severity: AlertSeverity.stable,
            ),
          ]
        : alerts;
  }

  static int _consecutiveMissedDays(WeeklySchedule schedule, int today) {
    var streak = 0;
    for (var day = today - 1; day >= 0; day--) {
      final activities = schedule.activitiesForDay(day);
      if (activities.isEmpty || activities.any((item) => item.completed)) break;
      streak++;
    }
    return streak;
  }
}
