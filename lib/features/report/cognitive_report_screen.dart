import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/models/models.dart';
import '../../shared/services/report_export_service.dart';
import '../../shared/state/app_state.dart';
import '../../shared/widgets/widgets.dart';

class CognitiveReportScreen extends ConsumerStatefulWidget {
  const CognitiveReportScreen({super.key});
  @override
  ConsumerState<CognitiveReportScreen> createState() =>
      _CognitiveReportScreenState();
}

class _CognitiveReportScreenState extends ConsumerState<CognitiveReportScreen> {
  String? selectedMonth;
  bool exporting = false;
  Future<void> export() async {
    setState(() => exporting = true);
    String path;
    try {
      final state = ref.read(appStateProvider);
      final month =
          selectedMonth ??
          (state.progressHistory.isEmpty
              ? ''
              : _monthKey(state.progressHistory.last.recordedAt));
      final history = state.progressHistory
          .where((item) => _monthKey(item.recordedAt) == month)
          .toList();
      path = await FileReportExportService().export(
        'laporan-kognitif',
        profile: state.profile,
        assessment: state.assessment,
        history: history,
      );
    } catch (_) {
      if (mounted) {
        setState(() => exporting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF gagal dibuat. Coba lagi.')),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => exporting = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('PDF tersimpan di: $path')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final history = state.progressHistory;
    if (!state.hasSavedProfile || history.isEmpty) {
      return Scaffold(
        bottomNavigationBar: const NeuroMoveBottomNavigation(currentIndex: 2),
        appBar: AppBar(title: const Text('Laporan Kognitif')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Belum ada asesmen yang tersimpan. Isi profil dan asesmen untuk melihat perkembangan.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push('/profile'),
                child: const Text('Isi profil kesehatan'),
              ),
            ],
          ),
        ),
      );
    }
    final months = {
      for (final item in history) _monthKey(item.recordedAt),
    }.toList()..sort();
    final month = months.contains(selectedMonth) ? selectedMonth! : months.last;
    final snapshots =
        history.where((item) => _monthKey(item.recordedAt) == month).toList()
          ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final visibleSnapshots = snapshots.length <= 4
        ? snapshots
        : snapshots.sublist(snapshots.length - 4);
    final latest = visibleSnapshots.last;
    return Scaffold(
      bottomNavigationBar: const NeuroMoveBottomNavigation(currentIndex: 2),
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const PageStorageKey('report-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Laporan Kognitif',
                    style: TextStyle(
                      fontSize: 26,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: month,
                          isExpanded: true,
                          items: [
                            for (final item in months)
                              DropdownMenuItem(
                                value: item,
                                child: Text(_monthLabel(item)),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => selectedMonth = value),
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.primary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ReportMetricCard(
                      title: 'MMSE',
                      value: latest.mmse?.toString() ?? '—',
                      status: _mmseStatus(latest.mmse),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ReportMetricCard(
                      title: 'GDS',
                      value: latest.gds?.toString() ?? '—',
                      status: _gdsStatus(latest.gds),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _CognitiveChart(snapshots: visibleSnapshots),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (sheetContext) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ringkasan Progres',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(_progressSummary(visibleSnapshots)),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            context.push('/ai-chat');
                          },
                          child: const Text('Tanya AI'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              icon: const AssetView(AppAssets.reportAi, width: 26, height: 24),
              label: const Text('Ringkasan Progres'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: exporting ? null : export,
              child: exporting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Unduh Laporan Kognitif'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CognitiveChart extends StatelessWidget {
  const _CognitiveChart({required this.snapshots});
  final List<ProgressSnapshot> snapshots;
  @override
  Widget build(BuildContext context) {
    final slots = <ProgressSnapshot?>[
      ...snapshots.take(4),
      ...List<ProgressSnapshot?>.filled(4 - snapshots.length, null),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceBlue,
        border: Border.all(color: AppColors.secondary),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Progres 4 Minggu',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Skor asesmen dan kepatuhan aktivitas',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 142,
                          child: _WeekBars(snapshot: slots[i]),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Pekan ${i + 1}\n${slots[i] == null ? 'Belum ada' : '${slots[i]!.compliance}% patuh'}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.dark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _LegendDot(color: AppColors.success, label: 'MMSE'),
              _LegendDot(color: AppColors.warning, label: 'GDS'),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.snapshot});
  final ProgressSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final item = snapshot;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ProgressBar(
          value: item == null ? 0 : (item.mmse ?? 0) / 30,
          color: AppColors.success,
          empty: item == null,
        ),
        const SizedBox(width: 6),
        _ProgressBar(
          value: item == null ? 0 : (item.gds ?? 0) / 15,
          color: AppColors.warning,
          empty: item == null,
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.value,
    required this.color,
    required this.empty,
  });
  final double value;
  final Color color;
  final bool empty;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .72),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFD5DAEF)),
    ),
    alignment: Alignment.bottomCenter,
    child: FractionallySizedBox(
      heightFactor: empty ? .04 : value.clamp(.04, 1),
      widthFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: empty ? const Color(0xFFD5DAEF) : color,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
  );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 14)),
    ],
  );
}

String _monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

String _monthLabel(String key) {
  const names = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final parts = key.split('-');
  final month = int.parse(parts[1]);
  return '${names[month - 1]} ${parts[0]}';
}

String _progressSummary(List<ProgressSnapshot> snapshots) {
  final latest = snapshots.last;
  if (snapshots.length == 1) {
    return 'Data awal tercatat: MMSE ${latest.mmse ?? '–'}/30, GDS ${latest.gds ?? '–'}/15, dan kepatuhan ${latest.compliance}%. Tambahkan asesmen mingguan untuk melihat tren.';
  }
  final first = snapshots.first;
  final complianceDelta = latest.compliance - first.compliance;
  final direction = complianceDelta > 0
      ? 'meningkat $complianceDelta%'
      : complianceDelta < 0
      ? 'menurun ${complianceDelta.abs()}%'
      : 'tetap';
  return 'Dibanding pekan pertama, kepatuhan $direction. Skor terbaru MMSE ${latest.mmse ?? '–'}/30 dan GDS ${latest.gds ?? '–'}/15. Ringkasan ini bukan diagnosis medis.';
}

String _mmseStatus(int? value) => value == null
    ? 'Belum tersedia'
    : value >= 24
    ? 'Rentang baik'
    : value >= 18
    ? 'Perlu dipantau'
    : 'Perlu evaluasi';

String _gdsStatus(int? value) => value == null
    ? 'Belum tersedia'
    : value <= 4
    ? 'Rentang minimal'
    : value <= 8
    ? 'Perlu dipantau'
    : 'Perlu evaluasi';
