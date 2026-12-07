const _unchanged = Object();

class ElderlyProfile {
  const ElderlyProfile({
    this.name = 'Soeharto',
    this.birthPlace = '',
    this.birthDate,
    this.gender = 'L',
    this.weight = '',
    this.height = '',
    this.systolic = '150',
    this.diastolic = '90',
    this.diseases = const {'Alzheimer'},
    this.mobility = 'Mandiri',
    this.specialConditions = const {},
    this.mmse = 22,
    this.gds = 6,
    this.mmseFile,
    this.gdsFile,
    this.otherDisease = '',
    this.activityInputs = const {},
  });

  final String name,
      birthPlace,
      gender,
      weight,
      height,
      systolic,
      diastolic,
      mobility;
  final DateTime? birthDate;
  final Set<String> diseases, specialConditions;
  final int? mmse, gds;
  final String otherDisease;
  final String? mmseFile, gdsFile;
  final Map<String, String> activityInputs;

  bool get hardGate =>
      (gds ?? 0) > 10 ||
      (int.tryParse(systolic) ?? 0) > 160 ||
      (int.tryParse(diastolic) ?? 0) > 100 ||
      specialConditions.isNotEmpty;

  List<String> get hardGateReasons => [
    if ((gds ?? 0) > 10) 'GDS-15 > 10',
    if ((int.tryParse(systolic) ?? 0) > 160 ||
        (int.tryParse(diastolic) ?? 0) > 100)
      'Tekanan darah > 160/100 mmHg',
    ...specialConditions,
  ];

  double? get bmi {
    final kilograms = double.tryParse(weight.replaceAll(',', '.'));
    final centimeters = double.tryParse(height.replaceAll(',', '.'));
    if (kilograms == null || centimeters == null || centimeters <= 0) {
      return null;
    }
    final meters = centimeters / 100;
    return kilograms / (meters * meters);
  }

  int? ageOn(DateTime date) {
    final birth = birthDate;
    if (birth != null) {
      var age = date.year - birth.year;
      if (date.month < birth.month ||
          (date.month == birth.month && date.day < birth.day)) {
        age--;
      }
      return age;
    }
    final rawAge = activityInputs['Age']?.trim().replaceAll(',', '.');
    if (rawAge == null || rawAge.isEmpty) return null;
    final parsed = double.tryParse(rawAge);
    if (parsed == null || !parsed.isFinite || parsed < 0) return null;
    return parsed.round();
  }

  static const _mlBinaryKeys = <String>{
    'Muscle_Weakness',
    'Muscle_Atrophy',
    'Balance_Problems',
    'Gait_Instability',
    'Fatigue',
    'Hypertension',
    'Diabetes',
    'Heart_Disease',
  };

  static const _mlRequiredInputKeys = <String>[
    'Exercise_Frequency_Weekly',
    'Muscle_Weakness',
    'Muscle_Atrophy',
    'Walking_Speed_ms',
    'Balance_Problems',
    'Gait_Instability',
    'ADL_Score',
    'IADL_Score',
    'Muscle_Tone',
    'Coordination',
    'Fatigue',
    'Hypertension',
    'Diabetes',
    'Heart_Disease',
  ];

  bool get hasCompleteMlInputs {
    final age = ageOn(DateTime.now());
    final currentBmi = bmi;
    if (age == null ||
        age < 0 ||
        !const ['L', 'P'].contains(gender) ||
        currentBmi == null ||
        !currentBmi.isFinite ||
        currentBmi <= 0) {
      return false;
    }
    for (final key in _mlRequiredInputKeys) {
      final raw = activityInputs[key]?.trim().replaceAll(',', '.') ?? '';
      if (_mlBinaryKeys.contains(key)) {
        if (raw != '0' && raw != '1') return false;
      } else if (key == 'Walking_Speed_ms') {
        final value = double.tryParse(raw);
        if (value == null || !value.isFinite || value < 0) return false;
      } else {
        final value = int.tryParse(raw);
        if (value == null || value < 0) return false;
      }
    }
    return true;
  }

  bool get hasCompleteClinicalInputs =>
      mmse != null &&
      mmse! >= 0 &&
      mmse! <= 30 &&
      gds != null &&
      gds! >= 0 &&
      gds! <= 15 &&
      (int.tryParse(systolic) ?? 0) > 0 &&
      (int.tryParse(diastolic) ?? 0) > 0;

  bool get canAssess =>
      name.trim().isNotEmpty &&
      (hasCompleteClinicalInputs || hasCompleteMlInputs);

  ElderlyProfile copyWith({
    String? name,
    String? birthPlace,
    DateTime? birthDate,
    String? gender,
    String? weight,
    String? height,
    String? systolic,
    String? diastolic,
    Set<String>? diseases,
    String? mobility,
    Set<String>? specialConditions,
    Object? mmse = _unchanged,
    Object? gds = _unchanged,
    String? otherDisease,
    String? mmseFile,
    String? gdsFile,
    Map<String, String>? activityInputs,
  }) => ElderlyProfile(
    name: name ?? this.name,
    birthPlace: birthPlace ?? this.birthPlace,
    birthDate: birthDate ?? this.birthDate,
    gender: gender ?? this.gender,
    weight: weight ?? this.weight,
    height: height ?? this.height,
    systolic: systolic ?? this.systolic,
    diastolic: diastolic ?? this.diastolic,
    diseases: diseases ?? this.diseases,
    mobility: mobility ?? this.mobility,
    specialConditions: specialConditions ?? this.specialConditions,
    mmse: identical(mmse, _unchanged) ? this.mmse : mmse as int?,
    gds: identical(gds, _unchanged) ? this.gds : gds as int?,
    otherDisease: otherDisease ?? this.otherDisease,
    activityInputs: activityInputs ?? this.activityInputs,
    mmseFile: mmseFile ?? this.mmseFile,
    gdsFile: gdsFile ?? this.gdsFile,
  );

  static const empty = ElderlyProfile(
    name: '',
    gender: '',
    mobility: '',
    systolic: '',
    diastolic: '',
    diseases: {},
    mmse: null,
    gds: null,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'birthPlace': birthPlace,
    'birthDate': birthDate?.toIso8601String(),
    'gender': gender,
    'weight': weight,
    'height': height,
    'systolic': systolic,
    'diastolic': diastolic,
    'diseases': diseases.toList(),
    'mobility': mobility,
    'specialConditions': specialConditions.toList(),
    'mmse': mmse,
    'gds': gds,
    'mmseFile': mmseFile,
    'gdsFile': gdsFile,
    'otherDisease': otherDisease,
    'activityInputs': activityInputs,
  };

  factory ElderlyProfile.fromJson(Map<String, dynamic> json) => ElderlyProfile(
    name: json['name'] as String? ?? '',
    birthPlace: json['birthPlace'] as String? ?? '',
    birthDate: DateTime.tryParse(json['birthDate'] as String? ?? ''),
    gender: json['gender'] as String? ?? '',
    weight: json['weight'] as String? ?? '',
    height: json['height'] as String? ?? '',
    systolic: json['systolic'] as String? ?? '',
    diastolic: json['diastolic'] as String? ?? '',
    diseases: Set<String>.from(json['diseases'] as List? ?? []),
    mobility: json['mobility'] as String? ?? '',
    specialConditions: Set<String>.from(
      json['specialConditions'] as List? ?? [],
    ),
    mmse: json['mmse'] as int?,
    gds: json['gds'] as int?,
    mmseFile: json['mmseFile'] as String?,
    gdsFile: json['gdsFile'] as String?,
    otherDisease: json['otherDisease'] as String? ?? '',
    activityInputs: Map<String, String>.from(
      json['activityInputs'] as Map? ?? {},
    ),
  );
}

enum RiskZone {
  safe('Zona Aman', 'Aman', 0, 9),
  alert('Zona Awas', 'Awas', 10, 19),
  referral('Perlu Rujukan', 'Rujuk', 20, 30);

  const RiskZone(this.label, this.shortLabel, this.minimum, this.maximum);
  final String label, shortLabel;
  final int minimum, maximum;
}

class ScoreFactor {
  const ScoreFactor({
    required this.label,
    required this.value,
    required this.points,
    required this.reason,
  });
  final String label, value, reason;
  final int points;
}

class HealthAssessment {
  const HealthAssessment({
    required this.score,
    required this.zone,
    required this.factors,
    required this.reason,
    this.referralReasons = const [],
    this.eligibleActivityCount = 0,
  });
  final int score, eligibleActivityCount;
  final RiskZone zone;
  final List<ScoreFactor> factors;
  final String reason;
  final List<String> referralReasons;
  bool get requiresReferral => zone == RiskZone.referral;
}

class ExerciseActivity {
  const ExerciseActivity({
    required this.id,
    required this.title,
    required this.duration,
    required this.imageAsset,
    this.dayIndex = 0,
    this.reason = '',
    this.completed = false,
  });
  final String id, title, duration, imageAsset, reason;
  final int dayIndex;
  final bool completed;
  ExerciseActivity copyWith({
    String? id,
    String? title,
    String? duration,
    String? imageAsset,
    int? dayIndex,
    String? reason,
    bool? completed,
  }) => ExerciseActivity(
    id: id ?? this.id,
    title: title ?? this.title,
    duration: duration ?? this.duration,
    imageAsset: imageAsset ?? this.imageAsset,
    dayIndex: dayIndex ?? this.dayIndex,
    reason: reason ?? this.reason,
    completed: completed ?? this.completed,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'duration': duration,
    'imageAsset': imageAsset,
    'dayIndex': dayIndex,
    'reason': reason,
    'completed': completed,
  };

  factory ExerciseActivity.fromJson(Map<String, dynamic> json) =>
      ExerciseActivity(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        duration: json['duration'] as String? ?? '',
        imageAsset: json['imageAsset'] as String? ?? '',
        dayIndex: json['dayIndex'] as int? ?? 0,
        reason: json['reason'] as String? ?? '',
        completed: json['completed'] as bool? ?? false,
      );
}

class WeeklySchedule {
  const WeeklySchedule(
    this.activities, {
    this.zone = RiskZone.alert,
    this.reason = '',
  });
  final List<ExerciseActivity> activities;
  final RiskZone zone;
  final String reason;
  int get completedCount => activities.where((item) => item.completed).length;
  double get progress =>
      activities.isEmpty ? 0 : completedCount / activities.length;
  int get activeDays => {
    for (final item in activities)
      if (item.completed) item.dayIndex,
  }.length;
  List<ExerciseActivity> activitiesForDay(int dayIndex) =>
      activities.where((item) => item.dayIndex == dayIndex).toList();
  double progressForDay(int dayIndex) {
    final items = activitiesForDay(dayIndex);
    return items.isEmpty
        ? 0
        : items.where((item) => item.completed).length / items.length;
  }

  Map<String, dynamic> toJson() => {
    'activities': [for (final item in activities) item.toJson()],
    'zone': zone.name,
    'reason': reason,
  };

  factory WeeklySchedule.fromJson(Map<String, dynamic> json) {
    final zoneName = json['zone'] as String?;
    return WeeklySchedule(
      [
        for (final item in json['activities'] as List? ?? const [])
          ExerciseActivity.fromJson(item as Map<String, dynamic>),
      ],
      zone: RiskZone.values.firstWhere(
        (zone) => zone.name == zoneName,
        orElse: () => RiskZone.alert,
      ),
      reason: json['reason'] as String? ?? '',
    );
  }
}

class ProgressSnapshot {
  const ProgressSnapshot({
    required this.recordedAt,
    required this.mmse,
    required this.gds,
    required this.riskScore,
    required this.zone,
    required this.compliance,
    required this.activeDays,
  });

  final DateTime recordedAt;
  final int? mmse, gds;
  final int riskScore, compliance, activeDays;
  final RiskZone zone;

  Map<String, dynamic> toJson() => {
    'recordedAt': recordedAt.toIso8601String(),
    'mmse': mmse,
    'gds': gds,
    'riskScore': riskScore,
    'zone': zone.name,
    'compliance': compliance,
    'activeDays': activeDays,
  };

  factory ProgressSnapshot.fromJson(Map<String, dynamic> json) {
    final zoneName = json['zone'] as String?;
    return ProgressSnapshot(
      recordedAt:
          DateTime.tryParse(json['recordedAt'] as String? ?? '') ??
          DateTime.now(),
      mmse: json['mmse'] as int?,
      gds: json['gds'] as int?,
      riskScore: json['riskScore'] as int? ?? 0,
      zone: RiskZone.values.firstWhere(
        (zone) => zone.name == zoneName,
        orElse: () => RiskZone.alert,
      ),
      compliance: json['compliance'] as int? ?? 0,
      activeDays: json['activeDays'] as int? ?? 0,
    );
  }
}

class CognitiveReport {
  const CognitiveReport({this.mmse = 20, this.gds = 4});
  final int mmse, gds;
}

class CaregiverSummary {
  const CaregiverSummary({this.compliance = 80, this.activeDays = 25});
  final int compliance, activeDays;
}

class ChatMessage {
  const ChatMessage(this.text, {required this.fromUser});
  final String text;
  final bool fromUser;
}

class ActivityInsight {
  const ActivityInsight({required this.level, required this.generatedAt});
  final String level;
  final DateTime generatedAt;

  String get label => switch (level) {
    'low' => 'Rendah',
    'moderate' => 'Sedang',
    'high' => 'Tinggi',
    _ => throw const FormatException('Label aktivitas tidak dikenal'),
  };

  Map<String, dynamic> toJson() => {
    'level': level,
    'generatedAt': generatedAt.toIso8601String(),
  };

  factory ActivityInsight.fromJson(Map<String, dynamic> json) {
    final level = (json['level'] as String).trim().toLowerCase();
    if (!const ['low', 'moderate', 'high'].contains(level)) {
      throw const FormatException('Label aktivitas tidak dikenal');
    }
    return ActivityInsight(
      level: level,
      generatedAt: DateTime.parse(json['generatedAt'] as String),
    );
  }
}
