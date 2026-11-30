import 'package:flutter_test/flutter_test.dart';
import 'package:neuromove/shared/models/models.dart';
import 'package:neuromove/shared/services/ai_chat_service.dart';
import 'package:neuromove/shared/services/assessment_engine.dart';
import 'package:neuromove/shared/services/progress_insights.dart';

void main() {
  final monday = DateTime(2026, 10, 12);
  final safe = ElderlyProfile(
    name: 'Sari',
    birthDate: DateTime(1965, 1, 1),
    weight: '60',
    height: '165',
    systolic: '120',
    diastolic: '80',
    diseases: {},
    mmse: 28,
    gds: 2,
  );

  LocalAiChatService service(
    ElderlyProfile profile, {
    WeeklySchedule? schedule,
  }) {
    final result = AssessmentEngine.assess(profile, referenceDate: monday);
    return LocalAiChatService(
      profile: profile,
      assessment: result,
      schedule: schedule ?? AssessmentEngine.scheduleFor(profile, result),
      referenceDate: monday,
    );
  }

  test(
    'recommendations quote each persona schedule rather than fixed doses',
    () async {
      final alert = safe.copyWith(
        birthDate: DateTime(1950, 1, 1),
        mmse: 22,
        gds: 6,
        systolic: '150',
        diastolic: '95',
      );
      final safeReply = await service(safe).send('Rekomendasi olahraga saya');
      final alertReply = await service(alert).send('Rekomendasi olahraga saya');
      expect(safeReply, contains('Jalan Santai — 25 Menit'));
      expect(alertReply, contains('Latihan Pernapasan — 8 Menit'));
      expect(alertReply, isNot(contains('Jalan Santai — 25 Menit')));
      expect(safeReply, isNot(equals(alertReply)));
    },
  );

  test('chat quotes replaced activities and completed status', () async {
    const edited = WeeklySchedule([
      ExerciseActivity(
        id: 'edited',
        title: 'Relaksasi Terpandu',
        duration: '8 Menit',
        imageAsset: '',
        completed: true,
      ),
    ], zone: RiskZone.safe);
    final reply = await service(safe, schedule: edited).send('Jadwalku apa?');
    expect(reply, contains('Relaksasi Terpandu — 8 Menit (selesai)'));
    expect(reply, isNot(contains('jalan santai 20 menit')));
  });

  test('hard gate wins even when the supplied schedule is stale', () async {
    final referral = safe.copyWith(gds: 11);
    final stale = AssessmentEngine.scheduleFor(
      safe,
      AssessmentEngine.assess(safe),
    );
    final chat = service(referral, schedule: stale);
    for (final question in [
      'Jadwal latihan saya',
      'Progres saya',
      'Kenapa zona saya?',
      'Apakah saya perlu rujukan?',
      'Tensi saya berapa?',
    ]) {
      final reply = await chat.send(question);
      expect(reply, contains('GDS-15 > 10'), reason: question);
      expect(reply, contains('Latihan ditahan'), reason: question);
      expect(reply, isNot(contains('Jalan Santai —')), reason: question);
      expect(reply, isNot(contains('Nilainya melewati')), reason: question);
    }
  });

  test(
    'urgent symptoms take priority over schedule and medicine questions',
    () async {
      final reply = await service(safe)
          .send('Saat latihan saya sesak. Obat apa?');
      expect(reply, contains('layanan darurat'));
      expect(reply, contains('Hentikan aktivitas'));
    },
  );

  test('risk explanation uses assessment factors and does not invent a probability', () async {
    final chat = service(safe.copyWith(mmse: 22, gds: 6, systolic: '150'));
    final reply = await chat.send('Kenapa saya zona awas?');
    expect(reply, contains('MMSE 22/30: +3'));
    expect(reply, contains('GDS-15 6/15: +3'));
    expect(reply, contains('bukan diagnosis atau persentase'));
  });

  test(
    'cognitive questions retain priority when they mention exercise',
    () async {
      final reply = await service(safe)
          .send('Apa arti MMSE saya untuk latihan?');
      expect(reply, contains('MMSE 28/30'));
      expect(reply, isNot(contains('Jadwal hari ini')));
      final missing = await service(ElderlyProfile.empty)
          .send('MMSE dan GDS saya?');
      expect(missing, contains('MMSE belum diisi'));
      expect(missing, isNot(contains('belum diisi/')));
    },
  );

  test(
    'empty day and incomplete profile do not fabricate exercises or referral',
    () async {
      final reply = await service(
        safe,
        schedule: const WeeklySchedule([], zone: RiskZone.safe),
      ).send('Latihan hari ini?');
      expect(reply, contains('Tidak ada aktivitas terjadwal'));
      expect(reply, isNot(contains('minta penilaian tenaga kesehatan')));
      final missing = await service(ElderlyProfile.empty)
          .send('Rekomendasi olahraga');
      expect(missing, contains('Profil kesehatan belum lengkap'));
      expect(
        await service(ElderlyProfile.empty).send('Apa zona risiko saya?'),
        contains('Profil kesehatan belum lengkap'),
      );
    },
  );

  test(
    'progress separates due activities from the entire weekly plan',
    () async {
      const schedule = WeeklySchedule([
        ExerciseActivity(
          id: 'done',
          title: 'A',
          duration: '10 Menit',
          imageAsset: '',
          completed: true,
        ),
        ExerciseActivity(
          id: 'pending',
          title: 'B',
          duration: '10 Menit',
          imageAsset: '',
        ),
        ExerciseActivity(
          id: 'tomorrow',
          title: 'C',
          duration: '10 Menit',
          imageAsset: '',
          dayIndex: 1,
        ),
      ], zone: RiskZone.safe);
      final reply = await service(
        safe,
        schedule: schedule,
      ).send('Progresku minggu ini?');
      expect(reply, contains('1 dari 2'));
      expect(reply, contains('Progres sampai hari ini: 1/2 aktivitas (50%)'));
      expect(reply, contains('Seluruh rencana minggu ini: 1/3'));
    },
  );

  test('tomorrow does not reuse last Monday across a week boundary', () async {
    final reply = await LocalAiChatService(
      profile: safe,
      schedule: const WeeklySchedule([], zone: RiskZone.safe),
      referenceDate: DateTime(2026, 10, 18),
    ).send('Jadwal besok?');
    expect(reply, contains('Jadwal minggu berikutnya belum tersedia'));
  });

  test('unapproved schedule is identified as a draft', () async {
    final result = AssessmentEngine.assess(safe, referenceDate: monday);
    final reply = await LocalAiChatService(
      profile: safe,
      assessment: result,
      schedule: AssessmentEngine.scheduleFor(safe, result),
      scheduleApproved: false,
      referenceDate: monday,
    ).send('Apa aktivitas saya?');
    expect(reply, contains('Draf jadwal'));
    expect(reply, contains('menyetujui draf sebelum latihan'));
  });

  test('caregiver answer shares the dashboard alerts', () async {
    final result = AssessmentEngine.assess(safe, referenceDate: monday);
    final reply = await LocalAiChatService(
      profile: safe,
      assessment: result,
      schedule: const WeeklySchedule([]),
      alerts: const [
        ProgressAlert(
          title: 'Perubahan skor terdeteksi',
          message: 'MMSE turun 2 poin.',
          severity: AlertSeverity.attention,
        ),
      ],
      referenceDate: monday,
    ).send('Peringatan caregiver apa?');
    expect(reply, equals('Perubahan skor terdeteksi: MMSE turun 2 poin.'));
  });
}
