import '../models/models.dart';
import 'assessment_engine.dart';
import 'progress_insights.dart';

abstract class AiChatService {
  Future<String> send(String message);
}

class LocalAiChatService implements AiChatService {
  LocalAiChatService({
    required this.profile,
    required this.schedule,
    this.assessment,
    this.alerts = const [],
    this.scheduleApproved = true,
    this.referenceDate,
  });
  final ElderlyProfile profile;
  final WeeklySchedule schedule;
  final HealthAssessment? assessment;
  final List<ProgressAlert> alerts;
  final bool scheduleApproved;
  final DateTime? referenceDate;

  @override
  Future<String> send(String message) async {
    final text =
        ' ${message.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim()} ';
    final date = referenceDate ?? DateTime.now();
    final result =
        assessment ?? AssessmentEngine.assess(profile, referenceDate: date);
    final blocked =
        profile.hardGate ||
        result.requiresReferral ||
        schedule.zone == RiskZone.referral;
    final reasons = profile.hardGateReasons.isNotEmpty
        ? profile.hardGateReasons.join('; ')
        : result.referralReasons.isNotEmpty
        ? result.referralReasons.join('; ')
        : schedule.reason.isNotEmpty
        ? schedule.reason
        : result.reason;
    final referral =
        'Latihan ditahan. Alasan rujukan: $reasons. Tunda latihan dan minta penilaian tenaga kesehatan sebelum memulai kembali.';
    final name = profile.name.trim().isEmpty
        ? 'Bapak/Ibu'
        : profile.name.trim();

    if (_containsAny(text, [
      'nyeri dada',
      'sakit dada',
      'sesak',
      'pingsan',
      'darurat',
    ])) {
      return 'Hentikan aktivitas sekarang dan minta bantuan orang terdekat. Segera hubungi layanan darurat atau pergi ke fasilitas kesehatan terdekat. Jangan melanjutkan latihan.';
    }
    if (_containsAny(text, ['obat', 'herbal', 'jamu', 'suplemen'])) {
      return 'Saya tidak dapat memilih obat, herbal, atau dosis untuk $name. Produk herbal dapat berinteraksi dengan obat rutin. Catat nama produknya lalu konfirmasikan ke dokter atau apoteker sebelum digunakan.';
    }
    if (_containsAny(text, [
      'diagnosis',
      'diagnosa',
      'sembuh',
      'menyembuhkan',
    ])) {
      return 'NeuroMove tidak menetapkan diagnosis atau menjamin kesembuhan. Hasil zona adalah keluaran aturan aplikasi untuk menyaring aktivitas. Konsultasikan kondisi $name dengan tenaga kesehatan.';
    }
    if (_containsAny(text, ['tekanan darah', 'tensi', 'hipertensi'])) {
      final systolic = int.tryParse(profile.systolic);
      final diastolic = int.tryParse(profile.diastolic);
      final reading = systolic == null || diastolic == null
          ? 'Belum ada hasil tensi tersimpan.'
          : 'Tensi terakhir yang tersimpan $systolic/$diastolic mmHg.';
      return blocked
          ? '$reading $referral Saya tidak menetapkan diagnosis dari satu pengukuran.'
          : '$reading Hasil ini merupakan data profil, bukan pengukuran langsung. Catat hasil terbaru di profil dan diskusikan perubahan dengan tenaga kesehatan.';
    }
    if (_containsAny(text, ['mmse', 'gds', 'kognitif', 'depresi'])) {
      final mmse = profile.mmse == null ? 'belum diisi' : '${profile.mmse}/30';
      final gds = profile.gds == null ? 'belum diisi' : '${profile.gds}/15';
      return 'Data tersimpan: MMSE $mmse dan GDS-15 $gds. Skor ini adalah alat skrining, bukan diagnosis. Tenaga kesehatan tetap perlu menilai kondisi dan perubahan gejala secara langsung.';
    }
    if (_containsAny(text, [
      'kenapa',
      'mengapa',
      'alasan',
      'zona',
      'risiko',
      'resiko',
      'skor',
      'rujuk',
      'rujukan',
    ])) {
      if (blocked) return referral;
      if (!profile.canAssess) {
        return 'Profil kesehatan belum lengkap. Lengkapi data asesmen terlebih dahulu sebelum memakai hasil zona sebagai dasar jadwal.';
      }
      final factors = result.factors
          .where((item) => item.points > 0)
          .map((item) => '${item.label} ${item.value}: +${item.points}');
      return '${result.zone.label}, skor ${result.score}/30. ${result.reason}'
          '${factors.isEmpty ? '' : ' Penyumbang skor: ${factors.join('; ')}.'}'
          ' Zona ini bukan diagnosis atau persentase kemungkinan penyakit.';
    }
    if (_containsAny(text, ['caregiver', 'pendamping', 'peringatan'])) {
      if (blocked) return referral;
      return alerts.isEmpty
          ? 'Progres mingguan $name: ${schedule.completedCount}/${schedule.activities.length} aktivitas selesai, ${schedule.activeDays} hari aktif. Lihat Monitor Caregiver untuk rincian pemantauan.'
          : alerts.map((item) => '${item.title}: ${item.message}').join('\n');
    }
    if (_containsAny(text, ['progres', 'progress', 'kepatuhan', 'selesai'])) {
      if (blocked) return referral;
      final today = schedule.activitiesForDay(date.weekday - 1);
      final done = today.where((item) => item.completed).length;
      final due = schedule.activities
          .where((item) => item.dayIndex < date.weekday)
          .toList();
      final completed = due.where((item) => item.completed).length;
      return '$done dari ${today.length} target hari ini sudah selesai. '
          '${due.isEmpty ? 'Belum ada aktivitas terjadwal sampai hari ini.' : 'Progres sampai hari ini: $completed/${due.length} aktivitas (${(completed / due.length * 100).round()}%).'} '
          'Seluruh rencana minggu ini: ${schedule.completedCount}/${schedule.activities.length} selesai, termasuk jadwal hari mendatang. Tandai checklist setelah aktivitas benar-benar dilakukan.';
    }
    if (_containsAny(text, [
      'jadwal',
      'target',
      'olahraga',
      'berolahraga',
      'latihan',
      'berlatih',
      'aktivitas',
      'gerak',
      'rekomendasi',
      'besok',
    ])) {
      if (blocked) return referral;
      if (!profile.canAssess) {
        return 'Profil kesehatan belum lengkap. Lengkapi data asesmen terlebih dahulu agar jadwal tidak mengandalkan data yang belum tersedia.';
      }
      final tomorrow = _containsAny(text, ['besok']);
      if (tomorrow && date.weekday == DateTime.sunday) {
        return 'Besok sudah masuk minggu berikutnya. Jadwal minggu berikutnya belum tersedia di data saat ini. Tinjau jadwal bersama caregiver sebelum memulai.';
      }
      final day = tomorrow ? date.weekday : date.weekday - 1;
      final activities = schedule.activitiesForDay(day);
      final when = tomorrow ? 'besok' : 'hari ini';
      if (activities.isEmpty) {
        return 'Tidak ada aktivitas terjadwal untuk $when. Ini bukan otomatis berarti perlu rujukan. Lihat Jadwal atau tinjau draf bersama caregiver.';
      }
      final list = activities
          .map(
            (item) =>
                '${item.title} — ${item.duration}${item.completed ? ' (selesai)' : ''}',
          )
          .join('\n');
      return '${scheduleApproved ? 'Jadwal' : 'Draf jadwal'} $when untuk $name (${schedule.zone.label}):\n$list\n'
          '${schedule.reason.isEmpty ? result.reason : schedule.reason} '
          '${scheduleApproved ? 'Ikuti durasi pada jadwal, jangan menambah latihan untuk mengejar checklist.' : 'Minta caregiver meninjau dan menyetujui draf sebelum latihan.'}';
    }
    if (_containsAny(text, ['halo', 'hai', 'pagi', 'siang', 'malam'])) {
      return 'Halo, $name. Saya bisa membantu membaca jadwal, progres latihan, data tensi, serta menjelaskan MMSE/GDS secara umum. Apa yang ingin dilihat?';
    }
    return 'Saya bisa membantu soal jadwal, progres, olahraga ringan, tekanan darah, dan arti umum MMSE/GDS. Untuk diagnosis, obat, atau terapi pribadi, silakan konsultasi dengan tenaga kesehatan.';
  }

  // shortcut: intent uses explicit phrases; use an evaluated language model
  // if validated examples show this vocabulary no longer covers user questions.
  bool _containsAny(String text, List<String> words) => words.any(
    (word) => RegExp(' ${RegExp.escape(word)}(?:ku|mu|nya)? ').hasMatch(text),
  );
}

class MockAiChatService extends LocalAiChatService {
  MockAiChatService()
    : super(
        profile: const ElderlyProfile(),
        schedule: WeeklySchedule(const []),
      );
}
