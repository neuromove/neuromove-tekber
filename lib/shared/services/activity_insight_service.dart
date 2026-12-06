import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../core/config/ml_config.dart';
import '../models/models.dart';
import 'assessment_engine.dart';

const activityInputLabels = {
  'Exercise_Frequency_Weekly': 'Frekuensi olahraga (kali/minggu)',
  'Muscle_Weakness': 'Kelemahan otot',
  'Muscle_Atrophy': 'Atrofi otot',
  'Walking_Speed_ms': 'Kecepatan berjalan (m/s)',
  'Balance_Problems': 'Gangguan keseimbangan',
  'Gait_Instability': 'Ketidakstabilan berjalan',
  'ADL_Score': 'Skor ADL',
  'IADL_Score': 'Skor IADL',
  'Muscle_Tone': 'Skor tonus otot',
  'Coordination': 'Skor koordinasi',
  'Fatigue': 'Kelelahan',
  'Hypertension': 'Riwayat hipertensi',
  'Diabetes': 'Riwayat diabetes',
  'Heart_Disease': 'Riwayat penyakit jantung',
};

const binaryActivityInputs = {
  'Muscle_Weakness',
  'Muscle_Atrophy',
  'Balance_Problems',
  'Gait_Instability',
  'Fatigue',
  'Hypertension',
  'Diabetes',
  'Heart_Disease',
};

String? validateActivityInput(String key, String? text) {
  final input = (text ?? '').trim().replaceAll(',', '.');
  if (binaryActivityInputs.contains(key)) {
    return input == '0' || input == '1' ? null : 'Pilih Ya atau Tidak';
  }
  final value = key == 'Walking_Speed_ms'
      ? double.tryParse(input)
      : int.tryParse(input);
  return value == null || !value.isFinite || value < 0
      ? key == 'Walking_Speed_ms'
            ? 'Isi angka 0 atau lebih'
            : 'Isi bilangan bulat 0 atau lebih'
      : null;
}

String? validatePositiveNumber(String? text, String emptyOrInvalidMessage) {
  final input = (text ?? '').trim().replaceAll(',', '.');
  final value = double.tryParse(input);
  return value == null || !value.isFinite || value <= 0
      ? emptyOrInvalidMessage
      : null;
}

class ActivityInsightService {
  ActivityInsightService(this.client, {Uri? endpoint})
    : _endpoint = endpoint ?? MlConfig.environment.endpointOrNull;

  final http.Client client;
  final Uri? _endpoint;

  static Uri? get endpoint => MlConfig.environment.endpointOrNull;

  static Map<String, Object> featuresFor(ElderlyProfile profile) {
    final rawAge =
        profile.activityInputs['Age']?.trim().replaceAll(',', '.') ?? '';
    final num? age;
    if (rawAge.isNotEmpty) {
      final parsed = int.tryParse(rawAge) ?? double.tryParse(rawAge);
      age = parsed != null && parsed.isFinite && parsed >= 0 ? parsed : null;
    } else {
      final computed = profile.ageOn(DateTime.now());
      age = computed != null && computed >= 0 ? computed : null;
    }
    final height = double.tryParse(profile.height.replaceAll(',', '.'));
    final weight = double.tryParse(profile.weight.replaceAll(',', '.'));
    final bmi = profile.bmi;
    if (age == null ||
        !const ['L', 'P'].contains(profile.gender) ||
        height == null ||
        !height.isFinite ||
        height <= 0 ||
        weight == null ||
        !weight.isFinite ||
        weight <= 0 ||
        bmi == null ||
        !bmi.isFinite) {
      throw const FormatException(
        'Lengkapi usia, jenis kelamin, berat dan tinggi di profil.',
      );
    }
    final features = <String, Object>{
      'Age': age,
      'Sex': profile.gender == 'L' ? 'Male' : 'Female',
      'Height': height,
      'Weight': weight,
      'BMI': double.parse(bmi.toStringAsFixed(2)),
    };
    for (final key in activityInputLabels.keys) {
      final raw = profile.activityInputs[key];
      if (validateActivityInput(key, raw) != null) {
        throw FormatException('Periksa ${activityInputLabels[key]}.');
      }
      final value = raw!.trim().replaceAll(',', '.');
      features[key] = key == 'Walking_Speed_ms'
          ? double.parse(value)
          : int.parse(value);
    }
    return features;
  }

  Future<ActivityInsight> predict(ElderlyProfile profile) async {
    if (!profile.canAssess ||
        AssessmentEngine.assess(profile).requiresReferral) {
      throw const FormatException(
        'Lengkapi asesmen dan ikuti jalur rujukan terlebih dahulu.',
      );
    }
    final targetEndpoint = _endpoint;
    if (targetEndpoint == null) {
      throw const FormatException(
        'Layanan ML belum dikonfigurasi pada environment.',
      );
    }
    final apiKey = MlConfig.environment.apiKey.trim();
    final response = await client
        .post(
          targetEndpoint,
          headers: {
            'Content-Type': 'application/json',
            if (apiKey.isNotEmpty) 'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({'features': featuresFor(profile)}),
        )
        .timeout(const Duration(seconds: 90));
    if (response.statusCode != 200) {
      throw http.ClientException('Insight belum tersedia');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['target'] != 'Physical_Activity_Level') {
      throw const FormatException('Target model tidak cocok');
    }
    return ActivityInsight.fromJson({
      'level': data['prediction'],
      'generatedAt': DateTime.now().toIso8601String(),
    });
  }
}

final activityInsightServiceProvider = Provider<ActivityInsightService>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ActivityInsightService(client);
});
