import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../state/app_state.dart';
import '../utils/format.dart';

/// Membuat PDF pembagian kelompok lalu membuka lembar bagikan/simpan.
Future<void> exportGroupsPdf({
  required String course,
  required DateTime date,
  required List<DrawGroup> groups,
}) async {
  final doc = pw.Document();
  final total = groups.fold<int>(0, (a, g) => a + g.members.length);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Text(
          'Teman Kelompok',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      build: (ctx) => [
        pw.Text(
          'Pembagian Kelompok',
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(course, style: const pw.TextStyle(fontSize: 14)),
        pw.Text(
          '${fmtDate(date)} - ${groups.length} kelompok - $total mahasiswa',
          style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 18),
        for (final g in groups)
          pw.Container(
            width: double.infinity,
            margin: const pw.EdgeInsets.only(bottom: 12),
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.indigo200, width: 1),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${g.name}  (${g.members.length} anggota)',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.indigo800,
                  ),
                ),
                pw.SizedBox(height: 6),
                for (var i = 0; i < g.members.length; i++)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                    child: pw.Text(
                      '${i + 1}. ${g.members[i].name}   -   NIM ${g.members[i].nim}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  final safe = course.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'kelompok-$safe.pdf',
  );
}
