import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/models.dart';

abstract class ReportExportService {
  Future<String> export(
    String reportName, {
    required ElderlyProfile profile,
    required HealthAssessment assessment,
    List<ProgressSnapshot> history = const [],
  });
}

class FileReportExportService implements ReportExportService {
  @override
  Future<String> export(
    String reportName, {
    required ElderlyProfile profile,
    required HealthAssessment assessment,
    List<ProgressSnapshot> history = const [],
  }) async {
    if (!profile.canAssess) {
      throw StateError(
        'Lengkapi profil dan asesmen sebelum mengunduh laporan.',
      );
    }
    final document = pw.Document();
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-Bold.ttf'),
    );
    final title = reportName == 'asesmen-risiko'
        ? 'Asesmen Risiko NeuroMove'
        : 'Laporan Kognitif NeuroMove';
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 16),
          pw.Text('Dibuat pada ${DateTime.now().toLocal()}'),
          pw.SizedBox(height: 12),
          pw.Text('Nama: ${profile.name}'),
          pw.Text('Zona: ${assessment.zone.label}'),
          pw.Text('Skor aturan aplikasi: ${assessment.score}/30'),
          pw.SizedBox(height: 12),
          pw.Text(assessment.reason),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: ['Faktor', 'Nilai', 'Poin'],
            data: [
              for (final factor in assessment.factors)
                [factor.label, factor.value, '+${factor.points}'],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          if (history.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              'Riwayat Asesmen',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: [
                'Tanggal',
                'MMSE',
                'GDS',
                'Progres jadwal',
                'Hari aktif',
              ],
              data: [
                for (final item in history)
                  [
                    '${item.recordedAt.day}/${item.recordedAt.month}/${item.recordedAt.year}',
                    item.mmse?.toString() ?? 'Belum diisi',
                    item.gds?.toString() ?? 'Belum diisi',
                    '${item.compliance}%',
                    '${item.activeDays}',
                  ],
              ],
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 10),
            ),
          ],
          pw.SizedBox(height: 24),
          pw.Text(
            'Dokumen ini merupakan ringkasan informasi dari aplikasi dan bukan diagnosis medis.',
          ),
        ],
      ),
    );
    final directory =
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${directory.path}${Platform.pathSeparator}$reportName-$stamp.pdf',
    );
    await file.writeAsBytes(await document.save(), flush: true);
    return file.path;
  }
}
