import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import '../../shared/models/models.dart';

class ActivityInsightCard extends StatelessWidget {
  const ActivityInsightCard({super.key, required this.insight});
  final ActivityInsight insight;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.surfaceBlue,
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Insight tingkat aktivitas',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              'Aktivitas ${insight.label}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Klasifikasi pola aktivitas dari model berbasis data sintetis. Bukan skor risiko, ukuran kemampuan latihan, atau anjuran menambah intensitas.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            'Diperbarui ${DateFormat('dd/MM/yyyy HH:mm').format(insight.generatedAt.toLocal())}',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );
}
