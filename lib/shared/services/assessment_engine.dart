import '../../core/constants/app_assets.dart';
import '../models/models.dart';

class ActivityDefinition {
  const ActivityDefinition({
    required this.id,
    required this.title,
    required this.safeDuration,
    required this.alertDuration,
    required this.imageAsset,
    this.suitableForAlert = true,
  });

  final String id, title, safeDuration, alertDuration, imageAsset;
  final bool suitableForAlert;
}

const activityCatalog = <ActivityDefinition>[
  ActivityDefinition(
    id: 'walk',
    title: 'Jalan Santai',
    safeDuration: '25 Menit',
    alertDuration: '10 Menit',
    imageAsset: AppAssets.jogging,
  ),
  ActivityDefinition(
    id: 'aerobic',
    title: 'Senam Aerobik Ringan',
    safeDuration: '20 Menit',
    alertDuration: '10 Menit',
    imageAsset: AppAssets.aerobic,
  ),
  ActivityDefinition(
    id: 'balance',
    title: 'Latihan Keseimbangan',
    safeDuration: '15 Menit',
    alertDuration: '5 Menit',
    imageAsset: AppAssets.scheduleBalance,
  ),
  ActivityDefinition(
    id: 'stretch',
    title: 'Peregangan Ringan',
    safeDuration: '15 Menit',
    alertDuration: '8 Menit',
    imageAsset: AppAssets.scheduleBalance,
  ),
  ActivityDefinition(
    id: 'sit_stand',
    title: 'Duduk–Berdiri',
    safeDuration: '3 × 8 Ulangan',
    alertDuration: '2 × 5 Ulangan',
    imageAsset: AppAssets.aerobic,
  ),
  ActivityDefinition(
    id: 'breathing',
    title: 'Latihan Pernapasan',
    safeDuration: '10 Menit',
    alertDuration: '8 Menit',
    imageAsset: AppAssets.scheduleBalance,
  ),
  ActivityDefinition(
    id: 'joint',
    title: 'Gerak Sendi Duduk',
    safeDuration: '15 Menit',
    alertDuration: '10 Menit',
    imageAsset: AppAssets.aerobic,
  ),
  ActivityDefinition(
    id: 'march',
    title: 'Jalan di Tempat',
    safeDuration: '15 Menit',
    alertDuration: '7 Menit',
    imageAsset: AppAssets.jogging,
  ),
  ActivityDefinition(
    id: 'relaxation',
    title: 'Relaksasi Terpandu',
    safeDuration: '10 Menit',
    alertDuration: '10 Menit',
    imageAsset: AppAssets.scheduleBalance,
  ),
  ActivityDefinition(
    id: 'tai_chi',
    title: 'Tai Chi Dasar',
    safeDuration: '20 Menit',
    alertDuration: '10 Menit',
    imageAsset: AppAssets.aerobic,
    suitableForAlert: false,
  ),
  ActivityDefinition(
    id: 'ball',
    title: 'Lempar Tangkap Bola',
    safeDuration: '15 Menit',
    alertDuration: '8 Menit',
    imageAsset: AppAssets.aerobic,
    suitableForAlert: false,
  ),
  ActivityDefinition(
    id: 'heel_toe',
    title: 'Langkah Tumit–Jari',
    safeDuration: '10 Menit',
    alertDuration: '5 Menit',
    imageAsset: AppAssets.jogging,
    suitableForAlert: false,
  ),
];

class AssessmentEngine {
  const AssessmentEngine._();

  static HealthAssessment assess(
    ElderlyProfile profile, {
    DateTime? referenceDate,
  }) {
    final date = referenceDate ?? DateTime.now();
    final optionalClinical = profile.hasCompleteMlInputs;
    final factors = <ScoreFactor>[
      _mmse(profile.mmse, optionalWhenNull: optionalClinical),
      _gds(profile.gds, optionalWhenNull: optionalClinical),
      _pressure(
        profile.systolic,
        profile.diastolic,
        optionalWhenNull: optionalClinical,
      ),
      _bmi(profile.bmi),
      _age(profile.ageOn(date)),
    ];
    final score = factors.fold<int>(0, (sum, item) => sum + item.points);
    final hardGateReasons = profile.hardGateReasons;
    final zone = hardGateReasons.isNotEmpty || score >= 20
        ? RiskZone.referral
        : score >= 10
        ? RiskZone.alert
        : RiskZone.safe;
    final referralReasons = [
      ...hardGateReasons,
      if (hardGateReasons.isEmpty && score >= 20)
        'Skor risiko $score/30 berada pada cut-off rujuk',
    ];
    final eligible = zone == RiskZone.safe
        ? activityCatalog.length
        : zone == RiskZone.alert
        ? activityCatalog.where((item) => item.suitableForAlert).length
        : 0;
    final reason = switch (zone) {
      RiskZone.safe =>
        'Skor $score/30 berada pada rentang aman. Latihan ringan–sedang dapat dilakukan bertahap.',
      RiskZone.alert =>
        'Skor $score/30 berada pada rentang awas. Jadwal dibuat lebih ringan dengan durasi lebih pendek.',
      RiskZone.referral =>
        'Latihan ditahan karena ${referralReasons.join('; ')}. Lanjutkan setelah mendapat izin tenaga kesehatan.',
    };
    return HealthAssessment(
      score: score,
      zone: zone,
      factors: factors,
      reason: reason,
      referralReasons: referralReasons,
      eligibleActivityCount: eligible,
    );
  }

  static WeeklySchedule scheduleFor(
    ElderlyProfile profile,
    HealthAssessment assessment, {
    Set<String> completedIds = const {},
  }) {
    final template = switch (assessment.zone) {
      RiskZone.safe => _safeTemplate,
      RiskZone.alert => _alertTemplate,
      RiskZone.referral => _referralTemplate,
    };
    final catalog = {for (final item in activityCatalog) item.id: item};
    final activities = <ExerciseActivity>[];
    for (var day = 0; day < template.length; day++) {
      for (final activityId in template[day]) {
        final definition = catalog[activityId]!;
        final id = '${assessment.zone.name}-$day-$activityId';
        activities.add(
          ExerciseActivity(
            id: id,
            title: definition.title,
            duration: assessment.zone == RiskZone.safe
                ? definition.safeDuration
                : definition.alertDuration,
            imageAsset: definition.imageAsset,
            dayIndex: day,
            reason: assessment.zone == RiskZone.safe
                ? 'Menjaga kebugaran, kekuatan, dan fungsi gerak.'
                : 'Dipilih dengan intensitas rendah sesuai zona awas.',
            completed: completedIds.contains(id),
          ),
        );
      }
    }
    return WeeklySchedule(
      activities,
      zone: assessment.zone,
      reason: assessment.reason,
    );
  }

  static const _safeTemplate = <List<String>>[
    ['walk', 'stretch', 'balance'],
    ['aerobic', 'breathing', 'joint'],
    ['march', 'sit_stand', 'relaxation'],
    ['walk', 'tai_chi', 'heel_toe'],
    ['aerobic', 'balance', 'ball'],
    ['walk', 'joint', 'sit_stand'],
    ['stretch', 'breathing', 'relaxation'],
  ];

  static const _alertTemplate = <List<String>>[
    ['breathing', 'joint'],
    ['walk', 'stretch'],
    ['balance', 'relaxation'],
    ['march', 'breathing'],
    ['sit_stand', 'joint'],
    ['walk', 'balance'],
    ['stretch', 'relaxation'],
  ];

  // Zona rujuk sengaja memiliki tujuh hari kosong: hard gate tidak boleh
  // menghasilkan rekomendasi latihan sebelum ada izin tenaga kesehatan.
  static const _referralTemplate = <List<String>>[[], [], [], [], [], [], []];

  static ScoreFactor _mmse(int? value, {bool optionalWhenNull = false}) {
    final points = value == null
        ? (optionalWhenNull ? 0 : 3)
        : value >= 24
        ? 0
        : value >= 18
        ? 3
        : 6;
    return ScoreFactor(
      label: 'MMSE',
      value: value == null ? 'Belum diisi' : '$value/30',
      points: points,
      reason: points == 0 ? 'Rentang baik' : 'Perlu perhatian kognitif',
    );
  }

  static ScoreFactor _gds(int? value, {bool optionalWhenNull = false}) {
    final points = value == null
        ? (optionalWhenNull ? 0 : 3)
        : value <= 4
        ? 0
        : value <= 8
        ? 3
        : 6;
    return ScoreFactor(
      label: 'GDS-15',
      value: value == null ? 'Belum diisi' : '$value/15',
      points: points,
      reason: points == 0 ? 'Rentang minimal' : 'Gejala perlu dipantau',
    );
  }

  static ScoreFactor _pressure(
    String systolic,
    String diastolic, {
    bool optionalWhenNull = false,
  }) {
    final sys = int.tryParse(systolic);
    final dia = int.tryParse(diastolic);
    final points = sys == null || dia == null
        ? (optionalWhenNull ? 0 : 3)
        : sys >= 160 || dia >= 100
        ? 6
        : sys >= 140 || dia >= 90
        ? 3
        : 0;
    return ScoreFactor(
      label: 'Tensi',
      value: sys == null || dia == null ? 'Belum diisi' : '$sys/$dia',
      points: points,
      reason: points == 0 ? 'Dalam batas latihan' : 'Tekanan darah meningkat',
    );
  }

  static ScoreFactor _bmi(double? value) {
    final points = value == null
        ? 3
        : value < 17 || value > 30
        ? 6
        : value < 18.5 || value > 27
        ? 3
        : 0;
    return ScoreFactor(
      label: 'IMT',
      value: value == null ? 'Belum tersedia' : value.toStringAsFixed(1),
      points: points,
      reason: points == 0 ? 'Rentang sesuai' : 'Komposisi tubuh perlu dipantau',
    );
  }

  static ScoreFactor _age(int? value) {
    final points = value == null
        ? 3
        : value >= 80
        ? 6
        : value >= 70
        ? 3
        : 0;
    return ScoreFactor(
      label: 'Usia',
      value: value == null ? 'Belum tersedia' : '$value Tahun',
      points: points,
      reason: points == 0 ? 'Di bawah 70 tahun' : 'Intensitas disesuaikan usia',
    );
  }
}
