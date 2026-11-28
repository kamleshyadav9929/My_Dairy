import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../utils/json_response.dart';

class PdfService {
  Future<Uint8List> generateDailyReport({
    required String date,
    required List<Map<String, dynamic>> entries,
    required Map<String, dynamic> settings,
  }) async {
    final doc = pw.Document();
    final dairyName = settings['dairy_name']?.toString() ?? 'My Dairy';

    double totalQty = 0;
    double totalAmt = 0;
    for (final e in entries) {
      totalQty += toDouble(e['quantity_litre']);
      totalAmt += toDouble(e['amount']);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      dairyName,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text('Daily Milk Collection Report — $date'),
                  ],
                ),
                pw.Text(
                  'Entries: ${entries.length}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const [
              'ID',
              'Customer',
              'Shift',
              'Type',
              'Qty (L)',
              'Fat',
              'SNF',
              'Rate',
              'Amount (INR)',
            ],
            data: entries.map((e) {
              final customer = e['customers'];
              final amcuId = customer is Map
                  ? (customer['amcu_customer_id'] ?? '')
                  : (e['amcu_customer_id'] ?? '');
              final name = customer is Map
                  ? (customer['name'] ?? '')
                  : (e['customer_name'] ?? '');
              return [
                amcuId.toString(),
                name.toString(),
                (e['shift'] ?? '').toString(),
                (e['milk_type'] ?? '').toString(),
                toDouble(e['quantity_litre']).toStringAsFixed(2),
                toDouble(e['fat']).toStringAsFixed(1),
                toDouble(e['snf']).toStringAsFixed(1),
                toDouble(e['rate_per_litre']).toStringAsFixed(2),
                toDouble(e['amount']).toStringAsFixed(2),
              ];
            }).toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 16),
          pw.Divider(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Total Quantity: ${totalQty.toStringAsFixed(2)} L',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'Total Amount: INR ${totalAmt.toStringAsFixed(2)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }
}
