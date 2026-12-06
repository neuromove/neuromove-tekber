import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../shared/models/models.dart';
import '../../shared/services/activity_insight_service.dart';
import '../../shared/state/app_state.dart';
import 'profile_form_widgets.dart';

class PatientProfileScreen extends ConsumerStatefulWidget {
  const PatientProfileScreen({super.key});

  @override
  ConsumerState<PatientProfileScreen> createState() =>
      _PatientProfileScreenState();
}

class _PatientProfileScreenState extends ConsumerState<PatientProfileScreen> {
  String gender = '';
  bool saving = false;
  final formKey = GlobalKey<FormState>();
  late ElderlyProfile profile;
  late final Map<String, TextEditingController> fields;

  void _onBodyMetricChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    profile = state.hasSavedProfile ? state.profile : ElderlyProfile.empty;
    gender = profile.gender;
    fields = createMlProfileControllers(profile);
    fields['height']!.addListener(_onBodyMetricChanged);
    fields['weight']!.addListener(_onBodyMetricChanged);
  }

  @override
  void dispose() {
    fields['height']!.removeListener(_onBodyMetricChanged);
    fields['weight']!.removeListener(_onBodyMetricChanged);
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    if (!(formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Periksa data profil terlebih dahulu.')),
      );
      return;
    }
    final value = buildProfileFromMlControllers(profile, fields, gender);
    setState(() => saving = true);
    try {
      await ref.read(appStateProvider.notifier).setProfile(value);
      if (value.hasCompleteMlInputs && !value.hardGate) {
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
          // Optional background prediction should not block profile entry.
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data gagal disimpan. Coba lagi.')),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (mounted) {
      context.go(
        ref.read(appStateProvider).assessment.requiresReferral
            ? '/referral'
            : '/home',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profil Pasien'),
      leading: BackButton(
        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
      ),
    ),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Lengkapi Profil dulu yuk!',
                style: TextStyle(
                  fontSize: 26,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const ProfileSectionTitle('Biodata & Antropometri'),
              ProfileField(
                id: 'name',
                label: 'Nama Lengkap *',
                controller: fields['name']!,
                enabled: !saving,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama lengkap wajib diisi'
                    : null,
              ),
              field(
                'age',
                'Usia (tahun)',
                numeric: true,
                validator: (value) => value == null || value.trim().isEmpty
                    ? null
                    : validatePositiveNumber(value, 'Isi usia lebih dari 0'),
              ),
              ProfileGenderFormField(
                value: gender,
                enabled: !saving,
                requiredField: false,
                onChanged: (value) => setState(() => gender = value),
              ),
              field(
                'height',
                'Tinggi Badan (cm)',
                numeric: true,
                validator: (value) => value == null || value.trim().isEmpty
                    ? null
                    : validatePositiveNumber(
                        value,
                        'Isi tinggi badan positif (cm)',
                      ),
              ),
              field(
                'weight',
                'Berat Badan (kg)',
                numeric: true,
                validator: (value) => value == null || value.trim().isEmpty
                    ? null
                    : validatePositiveNumber(
                        value,
                        'Isi berat badan positif (kg)',
                      ),
              ),
              ProfileBmiCard(
                heightText: fields['height']!.text,
                weightText: fields['weight']!.text,
              ),
              const ProfileSectionTitle('Aktivitas & Kondisi Fungsional'),
              ProfileActivityInputsFields(
                controllers: fields,
                enabled: !saving,
                requireAll: false,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: saving ? null : save,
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
                        'Masuk Ke NeuroMove!',
                        textAlign: TextAlign.center,
                      ),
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
    bool numeric = false,
    String? Function(String?)? validator,
  }) => ProfileField(
    id: id,
    label: label,
    controller: fields[id]!,
    enabled: !saving,
    validator: validator,
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
  );
}
