import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static Future<Uint8List> buildPassbookPdf({
    required String customerName,
    required String amcuId,
    required List<Map<String, dynamic>> transactions,
    required Map<String, dynamic> summary,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'My Dairy — Customer Passbook',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text('$customerName (ID: $amcuId)'),
                ],
              ),
              pw.Text(
                'Balance: INR ${(summary['balance'] ?? 0).toString()}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const ['Date', 'Type', 'Details', 'Credit (INR)', 'Debit (INR)'],
            data: transactions.map((t) {
              final isMilk = t['type'] == 'milk';
              final details = isMilk
                  ? '${t['quantity_litre'] ?? 0}L (${t['shift'] ?? 'M'}) Fat ${t['fat'] ?? 0}'
                  : '${t['payment_mode'] ?? 'CASH'}';
              return [
                (t['date'] ?? '').toString(),
                isMilk ? 'Milk' : 'Payment',
                details,
                (t['credit'] ?? 0).toString(),
                (t['debit'] ?? 0).toString(),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> printOrSharePdf(Uint8List bytes, String filename) async {
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}
