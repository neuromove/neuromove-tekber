import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/services/progress_insights.dart';
import '../../shared/state/app_state.dart';
import '../../shared/widgets/widgets.dart';
import 'caregiver_notes_section.dart';

class CaregiverMonitorScreen extends ConsumerWidget {
  const CaregiverMonitorScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final profile = state.profile;
    final schedule = state.schedule;
    final alerts = ref.watch(progressAlertsProvider);
    final compliance = (schedule.progress * 100).round();
    final age = profile.ageOn(DateTime.now());
    final bmi = profile.bmi;
    final readings = <(String, String)>[
      ('Usia', age == null ? 'Belum diisi' : '$age Tahun'),
      ('IMT', bmi == null ? 'Belum diisi' : bmi.toStringAsFixed(1)),
      (
        'Tekanan Darah',
        profile.systolic.isEmpty || profile.diastolic.isEmpty
            ? 'Belum diisi'
            : '${profile.systolic}/${profile.diastolic} mmHg',
      ),
      ('MMSE', profile.mmse == null ? 'Belum diisi' : '${profile.mmse} / 30'),
      ('GDS', profile.gds == null ? 'Belum diisi' : '${profile.gds} / 15'),
    ];
    return Scaffold(
      bottomNavigationBar: const NeuroMoveBottomNavigation(currentIndex: 3),
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const PageStorageKey('caregiver-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  const Text(
                    'Monitor Caregiver',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const AssetView(
                    AppAssets.caregiverAvatar,
                    width: 76,
                    height: 76,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.hasSavedProfile ? profile.name : 'Profil Lansia',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (!state.hasSavedProfile) ...[
              const Text(
                'Belum ada profil lansia untuk dipantau. Isi profil dan asesmen terlebih dahulu.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.push('/profile'),
                child: const Text('Isi profil kesehatan'),
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Summary(
                      title: 'Risk Profiling',
                      value: state.assessment.zone.shortLabel,
                      caption: state.scheduleApproved
                          ? 'Jadwal disetujui'
                          : 'Jadwal belum disetujui',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Summary(
                      title: 'Compliance',
                      value: schedule.activities.isEmpty ? '—' : '$compliance%',
                      caption:
                          '${schedule.completedCount}/${schedule.activities.length} latihan selesai',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (final alert in alerts) ...[
                _EarlyWarningCard(alert: alert),
                const SizedBox(height: 12),
              ],
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.lavender,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Data Kesehatan',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final reading in readings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  reading.$1,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  reading.$2,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _ComplianceCard(
                dailyProgress: [
                  for (var day = 0; day < 7; day++)
                    schedule.progressForDay(day),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Summary(
                      title: 'Kepatuhan',
                      value: schedule.activities.isEmpty ? '—' : '$compliance%',
                      caption: 'Progres seluruh rencana minggu ini',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Summary(
                      title: 'Hari Aktif',
                      value: '${schedule.activeDays}',
                      caption: 'hari aktif dari 7 hari',
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            const CaregiverNotesSection(),
          ],
        ),
      ),
    );
  }
}

class _EarlyWarningCard extends StatelessWidget {
  const _EarlyWarningCard({required this.alert});
  final ProgressAlert alert;
  @override
  Widget build(BuildContext context) {
    final color = switch (alert.severity) {
      AlertSeverity.urgent => const Color(0xFFB42318),
      AlertSeverity.attention => const Color(0xFF9A6700),
      AlertSeverity.stable => const Color(0xFF287D2B),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        border: Border.all(color: color.withValues(alpha: .3)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            alert.severity == AlertSeverity.stable
                ? Icons.check_circle_outline
                : Icons.error_outline,
            color: color,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  alert.message,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComplianceCard extends StatelessWidget {
  const _ComplianceCard({required this.dailyProgress});
  final List<double> dailyProgress;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Progres Harian',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Persentase aktivitas selesai per hari',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 180,
          width: double.infinity,
          child: CustomPaint(painter: _CompliancePainter(dailyProgress)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var day = 0; day < 7; day++)
              Expanded(
                child: Tooltip(
                  message:
                      '${_days[day]}: ${(dailyProgress[day] * 100).round()}% selesai',
                  child: Text(
                    _days[day],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

class _CompliancePainter extends CustomPainter {
  const _CompliancePainter(this.dailyProgress);
  final List<double> dailyProgress;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = AppColors.dark
      ..strokeWidth = 1.5;
    final line = Paint()
      ..color = const Color(0xFF287D2B)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dots = Paint()..color = const Color(0xFF92BE94);
    final bottom = size.height - 12;
    canvas.drawLine(Offset(8, bottom), Offset(size.width - 8, bottom), axis);
    final points = [
      for (var i = 0; i < dailyProgress.length; i++)
        Offset(
          size.width * (i + .5) / 7,
          bottom - dailyProgress[i].clamp(0, 1) * (bottom - 12),
        ),
    ];
    if (points.isEmpty) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, line);
    for (final point in points) {
      canvas.drawCircle(point, 5, dots);
    }
  }

  @override
  bool shouldRepaint(covariant _CompliancePainter oldDelegate) =>
      oldDelegate.dailyProgress != dailyProgress;
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.title,
    required this.value,
    required this.caption,
  });
  final String title, value, caption;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(caption, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}
