import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../shared/services/activity_insight_service.dart';
import '../../shared/state/app_state.dart';
import 'activity_insight_card.dart';
import 'profile_form_widgets.dart';

class ActivityInsightScreen extends ConsumerStatefulWidget {
  const ActivityInsightScreen({super.key});
  @override
  ConsumerState<ActivityInsightScreen> createState() =>
      _ActivityInsightScreenState();
}

class _ActivityInsightScreenState extends ConsumerState<ActivityInsightScreen> {
  final form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> controllers;
  bool busy = false, requesting = false, attempted = false;
  String? error, notice;

  @override
  void initState() {
    super.initState();
    final saved = ref.read(appStateProvider).profile.activityInputs;
    controllers = {
      for (final key in activityInputLabels.keys)
        key: TextEditingController(text: saved[key] ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, String> get inputs => {
    for (final entry in controllers.entries) entry.key: entry.value.text.trim(),
  };

  Future<void> run({bool draftOnly = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final state = ref.read(appStateProvider);
    if (state.assessment.requiresReferral) {
      context.go('/referral');
      return;
    }
    if (!draftOnly) {
      setState(() => attempted = true);
      final invalid = form.currentState!.validateGranularly();
      if (invalid.isNotEmpty) {
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        await Scrollable.ensureVisible(
          invalid.first.context,
          alignment: .15,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
        );
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      final notifier = ref.read(appStateProvider.notifier);
      final profile = await notifier.saveActivityInputs(inputs);
      if (!mounted) return;
      if (draftOnly) {
        setState(
          () =>
              notice = 'Input ML tersimpan di perangkat. Belum dikirim ke API.',
        );
        return;
      }
      try {
        ActivityInsightService.featuresFor(profile);
      } on FormatException catch (e) {
        setState(() => error = e.message.toString());
        return;
      }
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kirim data untuk insight ML?'),
          content: const SingleChildScrollView(
            child: Text(
              'Layanan: neuromove-api.onrender.com.\n\n'
              'Data yang dikirim: usia (bukan tanggal lahir), jenis kelamin, tinggi, berat, IMT, frekuensi olahraga, kondisi otot, kecepatan dan kestabilan berjalan, keseimbangan, skor ADL/IADL, tonus otot, koordinasi, kelelahan, serta indikator hipertensi, diabetes, dan penyakit jantung.\n\n'
              'Nama, email, MMSE, GDS, tekanan darah, dan lampiran tidak dikirim. '
              'Layanan eksternal dapat mencatat permintaan; kebijakan retensinya belum diverifikasi. Gunakan data uji, bukan data kesehatan nyata.\n\n'
              'Model dilatih dengan data sintetis dan hanya mengklasifikasikan tingkat aktivitas. Hasilnya tidak mengubah zona risiko, jadwal, atau rujukan. Anda tetap bisa memakai skrining tanpa fitur ini.',
              style: TextStyle(fontSize: 16, height: 1.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Setuju, kirim'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      final current = ref.read(appStateProvider);
      if (current.profile != profile || current.assessment.requiresReferral) {
        setState(
          () => error =
              'Profil berubah. Tinjau ulang input sebelum mencoba lagi.',
        );
        return;
      }
      setState(() => requesting = true);
      final insight = await ref
          .read(activityInsightServiceProvider)
          .predict(profile);
      if (!mounted) return;
      final saved = await notifier.setActivityInsight(insight, profile);
      if (!mounted) return;
      setState(() {
        if (saved) {
          notice = 'Insight diperbarui. Zona dan jadwal latihan tetap mengikuti asesmen rule-based.';
        } else {
          error = 'Profil berubah. Tinjau ulang input sebelum mencoba lagi.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Insight belum dapat diperbarui. Periksa koneksi dan coba lagi. Skrining serta jadwal rule-based tetap dapat digunakan.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          requesting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Insight aktivitas ML'),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: form,
            autovalidateMode: attempted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Analisis tambahan, bukan penentu latihan',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Fitur opsional untuk mengklasifikasikan pola aktivitas, bukan risiko penyakit. Durasi, intensitas, dan rujukan tetap mengikuti asesmen rule-based.',
                  style: TextStyle(fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 16),
                if (!state.hasSavedProfile ||
                    !state.profile.canAssess ||
                    state.assessment.requiresReferral) ...[
                  Text(
                    state.assessment.requiresReferral
                        ? 'Latihan ditahan. Ikuti jalur rujukan; data tidak dikirim ke model.'
                        : 'Lengkapi dan simpan asesmen terlebih dahulu. Fitur ML tidak diperlukan untuk membuat jadwal.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.go(
                      state.assessment.requiresReferral
                          ? '/referral'
                          : '/profile',
                    ),
                    child: Text(
                      state.assessment.requiresReferral
                          ? 'Lihat rujukan'
                          : 'Lengkapi profil',
                    ),
                  ),
                ] else ...[
                  if (state.activityInsight != null) ...[
                    ActivityInsightCard(insight: state.activityInsight!),
                    const SizedBox(height: 16),
                  ],
                  TextButton(
                    onPressed: busy ? null : () => context.go('/profile'),
                    child: const Text(
                      'Tinjau usia, jenis kelamin, berat dan tinggi di profil',
                    ),
                  ),
                  const Text(
                    'Gunakan hasil pengukuran/asesmen. Jangan menebak skor ADL, IADL, tonus otot, atau koordinasi. Jika belum tersedia, lewati fitur ini.',
                    style: TextStyle(fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  for (final entry in activityInputLabels.entries)
                    if (binaryActivityInputs.contains(entry.key))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              entry.value,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Semantics(
                              label: entry.value,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('activity-${entry.key}'),
                                initialValue:
                                    const [
                                      '0',
                                      '1',
                                    ].contains(controllers[entry.key]!.text)
                                    ? controllers[entry.key]!.text
                                    : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  errorMaxLines: 3,
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: '0',
                                    child: Text('Tidak'),
                                  ),
                                  DropdownMenuItem(
                                    value: '1',
                                    child: Text('Ya'),
                                  ),
                                ],
                                onChanged: busy
                                    ? null
                                    : (value) => controllers[entry.key]!.text =
                                          value ?? '',
                                validator: (value) =>
                                    validateActivityInput(entry.key, value),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ProfileField(
                        id: 'activity-${entry.key}',
                        label: entry.value,
                        controller: controllers[entry.key]!,
                        enabled: !busy,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: entry.key == 'Walking_Speed_ms',
                        ),
                        validator: (value) =>
                            validateActivityInput(entry.key, value),
                      ),
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (notice != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        notice!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (requesting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Memproses… server mungkin perlu waktu untuk menyala. Anda boleh kembali; jadwal rule-based tetap tersedia.',
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy ? null : () => run(),
                    child: requesting
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'Analisis tingkat aktivitas',
                              textAlign: TextAlign.center,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: busy ? null : () => run(draftOnly: true),
                    child: const Text('Simpan input ML tanpa mengirim'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go('/assessment'),
                    child: const Text('Lanjut tanpa analisis ML'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
