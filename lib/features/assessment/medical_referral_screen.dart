import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/state/app_state.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../shared/services/report_export_service.dart';

class MedicalReferralScreen extends ConsumerStatefulWidget {
  const MedicalReferralScreen({super.key});

  @override
  ConsumerState<MedicalReferralScreen> createState() =>
      _MedicalReferralScreenState();
}

class _MedicalReferralScreenState extends ConsumerState<MedicalReferralScreen> {
  bool exporting = false;

  Future<void> export() async {
    setState(() => exporting = true);
    String path;
    try {
      final state = ref.read(appStateProvider);
      path = await FileReportExportService().export(
        'asesmen-risiko',
        profile: state.profile,
        assessment: state.assessment,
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('PDF tersimpan di: $path')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final referral = state.hasSavedProfile && state.assessment.requiresReferral;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Rujukan'),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/profile'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!referral) ...[
                const Text('Belum ada hasil asesmen yang memerlukan rujukan.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go(
                    state.hasSavedProfile && state.profile.canAssess
                        ? '/assessment'
                        : '/profile',
                  ),
                  child: const Text('Lihat asesmen'),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.dangerPale,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.health_and_safety_outlined,
                        color: AppColors.dark,
                        size: 44,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Perlu Rujukan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          color: AppColors.dark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Jadwal latihan tidak dibuat',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Alasan rujukan',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  state.assessment.reason,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Aturan yang terpicu',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                for (final reason in state.assessment.referralReasons)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.dangerPale,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.dark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reason,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBlue,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Langkah berikutnya',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 16),
                      _Step(
                        number: 1,
                        text:
                            'Tunjukkan hasil asesmen ini kepada tenaga kesehatan.',
                      ),
                      _Step(
                        number: 2,
                        text:
                            'Jadwal otomatis tetap ditahan sampai ada evaluasi dan izin dari tenaga kesehatan.',
                      ),
                      _Step(
                        number: 3,
                        text:
                            'Perbarui profil dan hasil asesmen setelah evaluasi.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  AppStrings.disclaimer,
                  style: TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: exporting || !state.profile.canAssess
                      ? null
                      : export,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: AppColors.primary,
                  ),
                  child: exporting
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          AppStrings.referralDownload,
                          textAlign: TextAlign.center,
                        ),
                ),
                if (!state.profile.canAssess) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Laporan PDF memerlukan data klinis lengkap. Hasil rujukan tetap ditampilkan untuk kondisi khusus yang sudah diisi.',
                    style: TextStyle(fontSize: 12, height: 1.5),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => context.go('/home'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),
                  child: const Text('Lanjut ke Beranda'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => context.go('/profile'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),
                  child: const Text('Kembali ke profil'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});
  final int number;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.paleBlue,
          child: Text(
            '$number',
            style: const TextStyle(color: AppColors.primary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 16, height: 1.5)),
        ),
      ],
    ),
  );
}
