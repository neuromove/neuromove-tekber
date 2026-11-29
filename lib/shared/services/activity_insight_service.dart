import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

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

class ActivityInsightService {
  ActivityInsightService(this.client);
  final http.Client client;
  static final endpoint = Uri.parse(
    'https://neuromove-api.onrender.com/predict',
  );

  static Map<String, Object> featuresFor(ElderlyProfile profile) {
    final age = profile.ageOn(DateTime.now());
    final height = double.tryParse(profile.height.replaceAll(',', '.'));
    final weight = double.tryParse(profile.weight.replaceAll(',', '.'));
    final bmi = profile.bmi;
    if (age == null ||
        age < 0 ||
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
        'Lengkapi tanggal lahir, jenis kelamin, berat dan tinggi di profil.',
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
    final response = await client
        .post(
          endpoint,
          headers: {'Content-Type': 'application/json'},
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
