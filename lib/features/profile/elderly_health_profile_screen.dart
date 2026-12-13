import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../shared/models/models.dart';
import '../../shared/services/activity_insight_service.dart';
import '../../shared/state/app_state.dart';
import '../../shared/state/cloud_account.dart';
import 'profile_form_widgets.dart';

class ElderlyHealthProfileScreen extends ConsumerStatefulWidget {
  const ElderlyHealthProfileScreen({super.key});
  @override
  ConsumerState<ElderlyHealthProfileScreen> createState() =>
      _ElderlyHealthProfileScreenState();
}

class _ElderlyHealthProfileScreenState
    extends ConsumerState<ElderlyHealthProfileScreen> {
  final formKey = GlobalKey<FormState>();
  bool saving = false, attempted = false;
  late ElderlyProfile profile;
  late final Map<String, TextEditingController> controllers;

  void _onBodyMetricChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    profile = state.hasSavedProfile ? state.profile : ElderlyProfile.empty;
    controllers = createMlProfileControllers(profile);
    controllers['height']!.addListener(_onBodyMetricChanged);
    controllers['weight']!.addListener(_onBodyMetricChanged);
  }

  @override
  void dispose() {
    controllers['height']!.removeListener(_onBodyMetricChanged);
    controllers['weight']!.removeListener(_onBodyMetricChanged);
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ElderlyProfile readProfile() =>
      buildProfileFromMlControllers(profile, controllers, profile.gender);

  Future<void> save(String route, {bool validate = false}) async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    if (validate) {
      setState(() => attempted = true);
      final invalid = formKey.currentState!.validateGranularly();
      if (invalid.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lengkapi nama dan seluruh fitur profil pada kolom bertanda merah.',
            ),
          ),
        );
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        await Scrollable.ensureVisible(
          invalid.first.context,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          alignment: .15,
        );
        return;
      }
    }
    final value = readProfile();
    setState(() => saving = true);
    try {
      if (!ref.read(appStateProvider).consentAccepted &&
          !(await _requestConsent())) {
        return;
      }
      if (!mounted) return;
      await ref.read(appStateProvider.notifier).setProfile(value);
      if (!mounted) return;
      if (validate) {
        try {
          final insight = await ref
              .read(activityInsightServiceProvider)
              .predict(value);
          if (mounted) {
            await ref
                .read(appStateProvider.notifier)
                .setActivityInsight(insight, value);
          }
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Prediksi ML belum tersedia. Hasil asesmen lokal tetap ditampilkan.',
                ),
              ),
            );
          }
        }
      }
      if (!mounted) return;
      context.go(
        route == '/assessment' && value.hardGate ? '/referral' : route,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draf gagal disimpan. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profil Lansia'),
      leading: BackButton(
        onPressed: saving
            ? null
            : () => context.canPop() ? context.pop() : context.go('/'),
      ),
    ),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const PageStorageKey('health-profile-scroll'),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Form(
          key: formKey,
          autovalidateMode: attempted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Lengkapi Profil Lansia',
                style: TextStyle(
                  fontSize: 26,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Isi nama dan fitur yang diperlukan model prediksi aktivitas. IMT/BMI dihitung otomatis dari tinggi dan berat badan.',
              ),
              const ProfileSectionTitle('Biodata & Antropometri'),
              field(
                'name',
                'Nama Lengkap *',
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama lengkap wajib diisi'
                    : null,
              ),
              field(
                'age',
                'Usia (tahun) *',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) =>
                    validatePositiveNumber(value, 'Isi usia lebih dari 0'),
              ),
              ProfileGenderFormField(
                value: profile.gender,
                enabled: !saving,
                onChanged: (value) =>
                    setState(() => profile = profile.copyWith(gender: value)),
              ),
              field(
                'height',
                'Tinggi Badan (cm) *',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) => validatePositiveNumber(
                  value,
                  'Isi tinggi badan positif (cm)',
                ),
              ),
              field(
                'weight',
                'Berat Badan (kg) *',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) => validatePositiveNumber(
                  value,
                  'Isi berat badan positif (kg)',
                ),
              ),
              ProfileBmiCard(
                heightText: controllers['height']!.text,
                weightText: controllers['weight']!.text,
              ),
              const ProfileSectionTitle(
                'Skrining Klinis & Tekanan Darah (Opsional)',
              ),
              field(
                'mmse',
                'Skor MMSE (0–30)',
                keyboardType: TextInputType.number,
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final parsed = int.tryParse(raw);
                  return parsed == null || parsed < 0 || parsed > 30
                      ? 'Isi skor MMSE antara 0 sampai 30'
                      : null;
                },
              ),
              field(
                'gds',
                'Skor GDS-15 (0–15)',
                keyboardType: TextInputType.number,
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final parsed = int.tryParse(raw);
                  return parsed == null || parsed < 0 || parsed > 15
                      ? 'Isi skor GDS-15 antara 0 sampai 15'
                      : null;
                },
              ),
              field(
                'systolic',
                'Tekanan Darah Sistolik (mmHg)',
                keyboardType: TextInputType.number,
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final parsed = int.tryParse(raw);
                  return parsed == null || parsed <= 0
                      ? 'Isi tekanan sistolik valid (mmHg)'
                      : null;
                },
              ),
              field(
                'diastolic',
                'Tekanan Darah Diastolik (mmHg)',
                keyboardType: TextInputType.number,
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final parsed = int.tryParse(raw);
                  return parsed == null || parsed <= 0
                      ? 'Isi tekanan diastolik valid (mmHg)'
                      : null;
                },
              ),
              const ProfileSectionTitle('Aktivitas & Kondisi Fungsional'),
              ProfileActivityInputsFields(
                controllers: controllers,
                enabled: !saving,
              ),
              const SizedBox(height: 16),
              const Text(
                'Belum selesai mengisi? Simpan sebagai draf dan lanjutkan nanti.',
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: saving
                    ? null
                    : () => save('/assessment', validate: true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.all(16),
                ),
                child: saving
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        AppStrings.classify,
                        textAlign: TextAlign.center,
                      ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: saving ? null : () => save('/draft'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
                child: const Text('Simpan Sebagai Draf'),
              ),
              if (ref.watch(appStateProvider).hasSavedProfile) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: saving ? null : _confirmDeleteProfile,
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                  label: const Text(
                    'Hapus Data Profil',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    side: const BorderSide(color: AppColors.danger),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                AppStrings.disclaimer,
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget field(
    String id,
    String label, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) => ProfileField(
    id: id,
    label: label,
    controller: controllers[id]!,
    keyboardType: keyboardType,
    validator: validator,
    enabled: !saving,
  );

  Future<void> _confirmDeleteProfile() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus data profil?'),
        content: const Text(
          'Semua data profil lansia, jadwal latihan, riwayat progres, dan hasil insight AI akan dihapus dari perangkat. Profil dan jadwal di database akun juga dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => saving = true);
    try {
      await ref.read(appStateProvider.notifier).deleteProfileData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data profil berhasil dihapus.')),
      );
      context.go('/home');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<bool> _requestConsent() async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ConsentDialog(
        cloudAccount: ref.read(supabaseClientProvider) != null,
      ),
    );
    if (accepted != true || !mounted) return false;
    await ref.read(appStateProvider.notifier).acceptConsent();
    return true;
  }
}

class _ConsentDialog extends StatefulWidget {
  const _ConsentDialog({required this.cloudAccount});
  final bool cloudAccount;

  @override
  State<_ConsentDialog> createState() => _ConsentDialogState();
}

class _ConsentDialogState extends State<_ConsentDialog> {
  bool dataConsent = false;
  bool medicalConsent = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Persetujuan penggunaan data'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'NeuroMove menyimpan data profil di perangkat dan, bila masuk dengan akun, di database Supabase. Aplikasi juga dapat mengirimkan fitur aktivitas ke model ML untuk memprediksi tingkat aktivitas serta menyusun jadwal latihan.',
            style: TextStyle(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: dataConsent,
            onChanged: (value) => setState(() => dataConsent = value ?? false),
            title: const Text(
              'Saya setuju data digunakan untuk personalisasi.',
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: medicalConsent,
            onChanged: (value) =>
                setState(() => medicalConsent = value ?? false),
            title: const Text('Saya memahami ini bukan alat diagnosis.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 4),
          Text(
            widget.cloudAccount
                ? 'Login dan profil akun menggunakan Supabase. Data kesehatan disimpan lokal per akun dan belum dienkripsi atau disinkronkan. Gunakan data uji.'
                : 'Data profil disimpan lokal dan belum dienkripsi atau disinkronkan. Gunakan data uji.',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              height: 1.35,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: dataConsent && medicalConsent
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Setuju dan lanjut'),
      ),
    ],
  );
}
