import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../shared/models/models.dart';
import '../../shared/services/activity_insight_service.dart';

class ProfileField extends StatelessWidget {
  const ProfileField({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.keyboardType,
    this.validator,
    this.onTap,
    this.suffix,
    this.enabled = true,
  });
  final String id, label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final VoidCallback? onTap;
  final Widget? suffix;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: label,
          child: TextFormField(
            key: ValueKey('profile-$id'),
            controller: controller,
            enabled: enabled,
            readOnly: onTap != null,
            onTap: onTap,
            validator: validator,
            keyboardType: keyboardType,
            textInputAction: TextInputAction.next,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(suffixIcon: suffix, errorMaxLines: 3),
          ),
        ),
      ],
    ),
  );
}

class ProfileSectionTitle extends StatelessWidget {
  const ProfileSectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 16),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 22,
        color: AppColors.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class ProfileRadioGroup extends StatelessWidget {
  const ProfileRadioGroup({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String value;
  final Map<String, String> options;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => RadioGroup<String>(
    groupValue: value,
    onChanged: (value) {
      if (value != null) onChanged?.call(value);
    },
    child: Column(
      children: [
        for (final option in options.entries)
          RadioListTile<String>(
            value: option.key,
            title: Text(option.value),
            contentPadding: EdgeInsets.zero,
            enabled: onChanged != null,
            activeColor: AppColors.primary,
          ),
      ],
    ),
  );
}

class ProfileCheckbox extends StatelessWidget {
  const ProfileCheckbox({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
  });
  final String label;
  final bool selected;
  final ValueChanged<bool?>? onChanged;
  @override
  Widget build(BuildContext context) => CheckboxListTile(
    title: Text(label),
    value: selected,
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    activeColor: AppColors.primary,
  );
}

Map<String, TextEditingController> createMlProfileControllers(
  ElderlyProfile profile,
) {
  final savedAge = profile.activityInputs['Age'];
  final computedAge = profile.ageOn(DateTime.now())?.toString() ?? '';
  return {
    'name': TextEditingController(text: profile.name),
    'age': TextEditingController(
      text: (savedAge != null && savedAge.isNotEmpty) ? savedAge : computedAge,
    ),
    'height': TextEditingController(text: profile.height),
    'weight': TextEditingController(text: profile.weight),
    'mmse': TextEditingController(text: profile.mmse?.toString() ?? ''),
    'gds': TextEditingController(text: profile.gds?.toString() ?? ''),
    'systolic': TextEditingController(text: profile.systolic),
    'diastolic': TextEditingController(text: profile.diastolic),
    for (final key in activityInputLabels.keys)
      key: TextEditingController(text: profile.activityInputs[key] ?? ''),
  };
}

ElderlyProfile buildProfileFromMlControllers(
  ElderlyProfile base,
  Map<String, TextEditingController> controllers,
  String gender,
) {
  final activityInputs = <String, String>{
    'Age': controllers['age']!.text.trim(),
    for (final key in activityInputLabels.keys)
      key: controllers[key]!.text.trim(),
  };
  final diseases = <String>{
    if (activityInputs['Hypertension'] == '1') 'Hipertensi',
    if (activityInputs['Heart_Disease'] == '1') 'Jantung',
  };
  final mmseText = controllers['mmse']?.text.trim() ?? '';
  final gdsText = controllers['gds']?.text.trim() ?? '';
  return ElderlyProfile(
    name: controllers['name']!.text.trim(),
    gender: gender,
    height: controllers['height']!.text.trim(),
    weight: controllers['weight']!.text.trim(),
    systolic: controllers['systolic']?.text.trim() ?? base.systolic,
    diastolic: controllers['diastolic']?.text.trim() ?? base.diastolic,
    diseases: diseases,
    mobility: '',
    specialConditions: const {},
    mmse: mmseText.isEmpty ? null : int.tryParse(mmseText),
    gds: gdsText.isEmpty ? null : int.tryParse(gdsText),
    otherDisease: '',
    activityInputs: Map.unmodifiable(activityInputs),
  );
}

class ProfileGenderFormField extends StatelessWidget {
  const ProfileGenderFormField({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.requiredField = true,
  });
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final bool requiredField;

  @override
  Widget build(BuildContext context) => FormField<String>(
    initialValue: value,
    validator: requiredField
        ? (_) => const ['L', 'P'].contains(value) ? null : 'Pilih jenis kelamin'
        : null,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          requiredField ? 'Jenis Kelamin *' : 'Jenis Kelamin',
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        ProfileRadioGroup(
          value: value,
          options: const {'L': 'Laki-laki', 'P': 'Perempuan'},
          onChanged: enabled
              ? (next) {
                  onChanged(next);
                  field.didChange(next);
                }
              : null,
        ),
        if (field.hasError)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              field.errorText!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
      ],
    ),
  );
}

class ProfileBmiCard extends StatelessWidget {
  const ProfileBmiCard({
    super.key,
    required this.heightText,
    required this.weightText,
  });
  final String heightText, weightText;

  double? get _bmi {
    final kg = double.tryParse(weightText.trim().replaceAll(',', '.'));
    final cm = double.tryParse(heightText.trim().replaceAll(',', '.'));
    if (kg == null ||
        cm == null ||
        !kg.isFinite ||
        !cm.isFinite ||
        kg <= 0 ||
        cm <= 0) {
      return null;
    }
    final meters = cm / 100;
    return kg / (meters * meters);
  }

  @override
  Widget build(BuildContext context) {
    final bmi = _bmi;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceBlue,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'IMT / BMI (otomatis)',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            bmi == null ? '—' : bmi.toStringAsFixed(2),
            key: const ValueKey('profile-bmi'),
            style: const TextStyle(
              color: AppColors.dark,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileActivityInputsFields extends StatelessWidget {
  const ProfileActivityInputsFields({
    super.key,
    required this.controllers,
    required this.enabled,
    this.requireAll = true,
  });
  final Map<String, TextEditingController> controllers;
  final bool enabled;
  final bool requireAll;

  String? _validate(String key, String? value) {
    if (!requireAll && (value == null || value.trim().isEmpty)) {
      return null;
    }
    return validateActivityInput(key, value);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final entry in activityInputLabels.entries)
        if (binaryActivityInputs.contains(entry.key))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  requireAll ? '${entry.value} *' : entry.value,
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
                        const ['0', '1'].contains(controllers[entry.key]!.text)
                        ? controllers[entry.key]!.text
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(errorMaxLines: 3),
                    items: const [
                      DropdownMenuItem(value: '0', child: Text('Tidak')),
                      DropdownMenuItem(value: '1', child: Text('Ya')),
                    ],
                    onChanged: enabled
                        ? (value) => controllers[entry.key]!.text = value ?? ''
                        : null,
                    validator: (value) => _validate(entry.key, value),
                  ),
                ),
              ],
            ),
          )
        else
          ProfileField(
            id: 'activity-${entry.key}',
            label: requireAll ? '${entry.value} *' : entry.value,
            controller: controllers[entry.key]!,
            enabled: enabled,
            keyboardType: TextInputType.numberWithOptions(
              decimal: entry.key == 'Walking_Speed_ms',
            ),
            validator: (value) => _validate(entry.key, value),
          ),
    ],
  );
}
