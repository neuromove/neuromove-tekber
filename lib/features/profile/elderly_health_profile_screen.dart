import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../shared/models/models.dart';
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

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    profile = state.hasSavedProfile ? state.profile : ElderlyProfile.empty;
    controllers = {
      'name': TextEditingController(text: profile.name),
      'place': TextEditingController(text: profile.birthPlace),
      'date': TextEditingController(
        text: profile.birthDate == null
            ? ''
            : DateFormat('dd/MM/yyyy').format(profile.birthDate!),
      ),
      'weight': TextEditingController(text: profile.weight),
      'height': TextEditingController(text: profile.height),
      'sys': TextEditingController(text: profile.systolic),
      'dia': TextEditingController(text: profile.diastolic),
      'other': TextEditingController(text: profile.otherDisease),
      'mmse': TextEditingController(text: profile.mmse?.toString() ?? ''),
      'gds': TextEditingController(text: profile.gds?.toString() ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ElderlyProfile readProfile() => profile.copyWith(
    name: controllers['name']!.text,
    birthPlace: controllers['place']!.text,
    weight: controllers['weight']!.text,
    height: controllers['height']!.text,
    systolic: controllers['sys']!.text,
    diastolic: controllers['dia']!.text,
    mmse: int.tryParse(controllers['mmse']!.text),
    gds: int.tryParse(controllers['gds']!.text),
    otherDisease: controllers['other']!.text,
  );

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
              'Lengkapi nama, tekanan darah positif, MMSE (0–30), dan GDS (0–15) pada kolom bertanda merah.',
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
      final current = ref.read(appStateProvider);
      if (route != '/activity-insight' ||
          !current.hasSavedProfile ||
          jsonEncode(value.toJson()) != jsonEncode(current.profile.toJson())) {
        await ref.read(appStateProvider.notifier).setProfile(value);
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
                'Data bertanda * diperlukan untuk klasifikasi. Data lainnya dapat dilengkapi nanti.',
              ),
              const ProfileSectionTitle('Biodata Lansia'),
              field(
                'name',
                'Nama Lengkap *',
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama lengkap wajib diisi'
                    : null,
              ),
              field('place', 'Tempat Lahir (Opsional)'),
              field(
                'date',
                'Tanggal Lahir (Opsional)',
                onTap: _pickDate,
                suffix: const Icon(Icons.calendar_month_outlined),
              ),
              const Text(
                'Jenis Kelamin',
                style: TextStyle(color: AppColors.primary, fontSize: 16),
              ),
              ProfileRadioGroup(
                value: profile.gender,
                options: const {'L': 'Laki-laki', 'P': 'Perempuan'},
                onChanged: saving
                    ? null
                    : (value) => setState(
                        () => profile = profile.copyWith(gender: value),
                      ),
              ),
              field(
                'weight',
                'Berat Badan (kg)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              field(
                'height',
                'Tinggi Badan (cm)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const ProfileSectionTitle('Tekanan Darah (mmHg)'),
              field(
                'sys',
                'Sistolik *',
                keyboardType: TextInputType.number,
                validator: _requiredNumber,
              ),
              field(
                'dia',
                'Diastolik *',
                keyboardType: TextInputType.number,
                validator: _requiredNumber,
              ),
              const ProfileSectionTitle('Riwayat Penyakit (Opsional)'),
              const Text(
                'Boleh pilih lebih dari satu. Kosongkan jika tidak ada riwayat yang diketahui.',
              ),
              for (final disease in const [
                'Hipertensi',
                'Alzheimer',
                'Stroke',
                'Jantung',
              ])
                ProfileCheckbox(
                  label: disease,
                  selected: profile.diseases.contains(disease),
                  onChanged: saving
                      ? null
                      : (_) => setState(() {
                          final diseases = {...profile.diseases};
                          diseases.contains(disease)
                              ? diseases.remove(disease)
                              : diseases.add(disease);
                          profile = profile.copyWith(diseases: diseases);
                        }),
                ),
              field('other', 'Penyakit Lainnya (Opsional)'),
              const ProfileSectionTitle('Status Mobilitas'),
              const Text('Pilih satu yang paling sesuai.'),
              ProfileRadioGroup(
                value: profile.mobility,
                options: const {
                  'Mandiri': 'Mandiri',
                  'Alat bantu': 'Alat bantu',
                  'Didampingi': 'Didampingi',
                },
                onChanged: saving
                    ? null
                    : (value) => setState(
                        () => profile = profile.copyWith(mobility: value),
                      ),
              ),
              const ProfileSectionTitle('Kondisi Khusus'),
              const Text(
                'Jika salah satu kondisi berikut dipilih, jadwal tidak dibuat dan hasil diarahkan ke rujukan.',
              ),
              for (final condition in const [
                'Jatuh 2 kali atau lebih dalam setahun',
                'Riwayat operasi atau patah tulang <3 Bulan',
              ])
                ProfileCheckbox(
                  label: condition,
                  selected: profile.specialConditions.contains(condition),
                  onChanged: saving
                      ? null
                      : (_) => setState(() {
                          final conditions = {...profile.specialConditions};
                          conditions.contains(condition)
                              ? conditions.remove(condition)
                              : conditions.add(condition);
                          profile = profile.copyWith(
                            specialConditions: conditions,
                          );
                        }),
                ),
              const ProfileSectionTitle('Hasil Asesmen'),
              field(
                'mmse',
                'Skor MMSE * (0–30)',
                keyboardType: TextInputType.number,
                validator: (value) => _scoreValidator(value, 30),
              ),
              _ProfileUploadField(
                label: 'Upload Tes MMSE',
                fileName: profile.mmseFile,
                enabled: !saving,
                onSelected: (file) {
                  if (mounted) {
                    setState(() => profile = profile.copyWith(mmseFile: file));
                  }
                },
              ),
              const SizedBox(height: 20),
              field(
                'gds',
                'Skor GDS - 15 * (0–15)',
                keyboardType: TextInputType.number,
                validator: (value) => _scoreValidator(value, 15),
              ),
              _ProfileUploadField(
                label: 'Upload Tes GDS-15',
                fileName: profile.gdsFile,
                enabled: !saving,
                onSelected: (file) {
                  if (mounted) {
                    setState(() => profile = profile.copyWith(gdsFile: file));
                  }
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Lampiran opsional. Versi lokal hanya menyimpan nama file, bukan mengunggah dokumen.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              const Text(
                'Belum punya hasil? Simpan sebagai draf dan lanjutkan nanti.',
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
              const SizedBox(height: 16),
              const Text(
                AppStrings.disclaimer,
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: saving
                    ? null
                    : () => save(
                        readProfile().hardGate
                            ? '/referral'
                            : '/activity-insight',
                        validate: !readProfile().hardGate,
                      ),
                icon: const Icon(Icons.insights_outlined),
                label: const Text(
                  'Insight aktivitas ML (opsional)',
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
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    VoidCallback? onTap,
    Widget? suffix,
  }) => ProfileField(
    id: id,
    label: label,
    controller: controllers[id]!,
    keyboardType: keyboardType,
    validator: validator,
    onTap: onTap,
    suffix: suffix,
    enabled: !saving,
  );

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: profile.birthDate ?? DateTime(1956, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    controllers['date']!.text = DateFormat('dd/MM/yyyy').format(date);
    setState(() => profile = profile.copyWith(birthDate: date));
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

String? _requiredNumber(String? value) => (int.tryParse(value ?? '') ?? 0) <= 0
    ? 'Isi angka positif dalam mmHg'
    : null;
String? _scoreValidator(String? value, int max) {
  final number = int.tryParse(value ?? '');
  return number == null || number < 0 || number > max
      ? 'Masukkan skor antara 0 dan $max'
      : null;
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
            'NeuroMove menyimpan data profil secara lokal di perangkat untuk menghitung zona risiko dan menyusun jadwal latihan.',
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
                ? 'Login dan profil akun menggunakan Supabase. Data kesehatan disimpan lokal per akun dan belum dienkripsi atau disinkronkan. Insight ML opsional mengirim sebagian data ke API eksternal hanya setelah persetujuan terpisah. Gunakan data uji.'
                : 'Data profil disimpan lokal dan belum dienkripsi atau disinkronkan. Insight ML opsional mengirim sebagian data ke API eksternal hanya setelah persetujuan terpisah. Gunakan data uji.',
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

class _ProfileUploadField extends StatefulWidget {
  const _ProfileUploadField({
    required this.label,
    required this.onSelected,
    required this.enabled,
    this.fileName,
  });
  final String label;
  final String? fileName;
  final bool enabled;
  final ValueChanged<String> onSelected;
  @override
  State<_ProfileUploadField> createState() => _ProfileUploadFieldState();
}

class _ProfileUploadFieldState extends State<_ProfileUploadField> {
  bool picking = false;
  Future<void> pick() async {
    setState(() => picking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
      );
      if (mounted && result != null) {
        widget.onSelected(result.files.single.name);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File belum bisa dipilih. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: widget.enabled && !picking ? pick : null,
    style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(16)),
    icon: picking
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.attach_file),
    label: Text(widget.fileName ?? widget.label, textAlign: TextAlign.center),
  );
}