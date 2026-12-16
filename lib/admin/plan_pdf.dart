import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../planning.dart';

/// Fiche "Planning quotidien des prestations" au format A5, texte en gras,
/// comme le modele de la direction (14/12). Police Helvetica (equivalente
/// a Arial, integree aux PDF).
Future<Uint8List> planningPdf({
  required String team,
  required DateTime day,
  required List<PlanRow> rows,
}) async {
  final bold = pw.Font.helveticaBold();
  final style = pw.TextStyle(font: bold, fontSize: 9);
  final head = pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white);
  const navy = PdfColor.fromInt(0xFF12345A);
  const orange = PdfColor.fromInt(0xFFF28C28);
  String two(int v) => v.toString().padLeft(2, '0');
  String clean(Object? v) =>
      '${v ?? ''}'.replaceAll('–', '-').replaceAll('’', "'");

  pw.Widget cell(String t, {pw.TextStyle? s, PdfColor? bg}) => pw.Container(
    color: bg,
    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
    child: pw.Text(clean(t), style: s ?? style),
  );

  final tableRows = <pw.TableRow>[
    pw.TableRow(
      children: [
        for (final h in [
          'N°',
          'DÉSIGNATION',
          'HORAIRE',
          'TÉLÉPHONE',
          'QUARTIER',
          'STATUTS',
        ])
          cell(h, s: head, bg: navy),
      ],
    ),
  ];
  void line(
    String n,
    String what,
    String hours, [
    Map<String, dynamic>? o,
    PdfColor? bg,
  ]) {
    tableRows.add(
      pw.TableRow(
        children: [
          cell(n, bg: bg),
          cell(what, bg: bg),
          cell(hours, bg: bg),
          cell(o == null ? '' : clean(o['telephone']), bg: bg),
          cell(o == null ? '' : clean(o['quartier']), bg: bg),
          cell(o == null ? '' : planStatus(o, forTeam: team), bg: bg),
        ],
      ),
    );
  }

  const grey = PdfColor.fromInt(0xFFEFF1F4);
  for (var i = 0; i < rows.length; i++) {
    final r = rows[i];
    final hours = r.hours.replaceAll('–', '-');
    line(
      r.label,
      r.order == null
          ? (r.label == 'R' ? 'C. DE RÉSERVE' : 'CLIENT ${r.label}')
          : clean(r.order!['nom']),
      r.label == 'R' && r.order == null ? 'disponibilité' : hours,
      r.order,
    );
    if (i == 0 || i == 2) {
      line(
        '',
        'DÉPLACEMENT',
        i == 0 ? '10h00 - 10h30' : '15h00 - 15h30',
        null,
        grey,
      );
    }
    if (i == 1) line('', 'PAUSE', '12h30 - 13h00', null, grey);
  }

  final doc = pw.Document(title: 'Planning équipe $team');
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(22),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            'AMANA NADIF',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: bold, fontSize: 16, color: navy),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'PLANNING QUOTIDIEN DES PRESTATIONS - ÉQUIPE $team',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: bold, fontSize: 11),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'DATE : ${two(day.day)}/${two(day.month)}/${day.year}',
            style: pw.TextStyle(font: bold, fontSize: 11),
          ),
          pw.Divider(color: orange, thickness: 2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
            columnWidths: const {
              0: pw.FixedColumnWidth(20),
              1: pw.FlexColumnWidth(2.2),
              2: pw.FlexColumnWidth(2),
              3: pw.FlexColumnWidth(2),
              4: pw.FlexColumnWidth(1.8),
              5: pw.FlexColumnWidth(1.5),
            },
            children: tableRows,
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'ORGANISATION : 2 h par prestation - 30 min de déplacement - Pause : 30 min - Réserve selon disponibilité.',
            style: pw.TextStyle(font: bold, fontSize: 8.5),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'STATUTS : En attente - Confirmé - En cours - Terminé - Absent - Annulé - Remplacé',
            style: pw.TextStyle(font: bold, fontSize: 8.5),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}
