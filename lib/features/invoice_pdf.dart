import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/export.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import 'catalog.dart' show docKindLabel, docStatusLabel;

enum PaperSize { a4, a5, roll80 }

PdfPageFormat paperFormat(PaperSize s) => switch (s) {
  PaperSize.a4 => PdfPageFormat.a4,
  PaperSize.a5 => PdfPageFormat.a5,
  PaperSize.roll80 => PdfPageFormat.roll80,
};

/// Immutable snapshot of a document used to render its PDF. Amounts
/// are the stored integer minor units; nothing is recomputed from
/// current product prices.
class InvoiceSnapshot {
  InvoiceSnapshot({
    required this.doc,
    required this.lines,
    required this.business,
  });
  final DbRow doc;
  final List<DbRow> lines;
  final DbRow? business;
}

class PdfOptions {
  const PdfOptions({
    this.paper = PaperSize.a4,
    this.fa = true,
    this.toman = true,
    this.jalali = true,
    this.showQr = true,
  });
  final PaperSize paper;
  final bool fa;
  final bool toman;
  final bool jalali;
  final bool showQr;

  PdfOptions copyWith({PaperSize? paper, bool? fa, bool? showQr}) => PdfOptions(
    paper: paper ?? this.paper,
    fa: fa ?? this.fa,
    toman: toman,
    jalali: jalali,
    showQr: showQr ?? this.showQr,
  );
}

pw.ThemeData? _theme;

/// Embeds the locally bundled Vazirmatn TTFs (never fetched at runtime).
Future<pw.ThemeData> pdfTheme() async {
  if (_theme != null) return _theme!;
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'),
  );
  _theme = pw.ThemeData.withFont(base: regular, bold: bold);
  return _theme!;
}

/// Versioned opaque invoice identity for the optional QR. It carries
/// no names, amounts, phone numbers or other personal data.
String invoiceQrPayload(InvoiceSnapshot s) {
  final created = rs(s.business ?? const {}, 'created_at');
  final ws = '${ri(s.business ?? const {}, 'id')}-${created.replaceAll(RegExp(r'[^0-9]'), '')}';
  return 'helium:invoice:v1:$ws:${ri(s.doc, 'id')}';
}

Future<Uint8List> buildInvoicePdf(InvoiceSnapshot s, PdfOptions o) async {
  final theme = await pdfTheme();
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/helium-mark.png')).buffer
        .asUint8List(),
  );
  final fa = o.fa;
  final d = s.doc;
  final kind = rs(d, 'kind');
  final status = rs(d, 'status');
  final dir = fa ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final small = o.paper == PaperSize.roll80;
  final base = small ? 7.5 : 10.0;
  String money(int v) => formatMoney(v, fa: fa, toman: o.toman);
  String qty(int v) => formatQty(v, fa: fa);
  final watermark = switch (status) {
    'draft' => tr(fa, 'پیش‌نویس', 'DRAFT'),
    'void' || 'voided' => tr(fa, 'باطل شده', 'VOID'),
    _ => null,
  };
  final title = '${docKindLabel(fa, kind)} ${rs(d, 'number')}';
  final bizName = rs(s.business ?? const {}, 'name');

  pw.Widget kv(String k, String v, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(k, style: pw.TextStyle(fontSize: base)),
        pw.Text(
          v,
          style: pw.TextStyle(
            fontSize: base,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    ),
  );

  final headers = [
    tr(fa, 'ردیف', '#'),
    tr(fa, 'کالا / خدمت', 'Item'),
    tr(fa, 'مقدار', 'Qty'),
    tr(fa, 'قیمت واحد', 'Unit price'),
    tr(fa, 'تخفیف', 'Discount'),
    tr(fa, 'مبلغ', 'Amount'),
  ];
  final data = <List<String>>[
    for (var i = 0; i < s.lines.length; i++)
      [
        fa ? toFaDigits('${i + 1}') : '${i + 1}',
        rs(s.lines[i], 'product_name'),
        '${qty(ri(s.lines[i], 'qty_milli'))} ${rs(s.lines[i], 'product_unit')}',
        money(ri(s.lines[i], 'unit_price')),
        money(ri(s.lines[i], 'discount')),
        money(ri(s.lines[i], 'line_total')),
      ],
  ];

  final doc = pw.Document(
    title: title,
    creator: 'Helium',
    producer: 'Helium',
  );
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: paperFormat(o.paper),
        margin: pw.EdgeInsets.all(small ? 8 : 28),
        textDirection: dir,
        theme: theme,
        buildBackground: watermark == null
            ? null
            : (ctx) => pw.FullPage(
                ignoreMargins: true,
                child: pw.Watermark.text(
                  watermark,
                  style: pw.TextStyle(
                    color: PdfColors.red100,
                    fontSize: small ? 28 : 72,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
      ),
      header: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Image(logo, width: small ? 20 : 34, height: small ? 20 : 34),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      bizName,
                      style: pw.TextStyle(
                        fontSize: base + 4,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF0B7A3E),
                      ),
                    ),
                    pw.Text(
                      title,
                      style: pw.TextStyle(
                        fontSize: base + 2,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              if (o.showQr && !small)
                pw.SizedBox(
                  width: 56,
                  height: 56,
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: invoiceQrPayload(s),
                    drawText: false,
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Divider(color: PdfColors.grey400),
        ],
      ),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          fa
              ? 'صفحه ${toFaDigits('${ctx.pageNumber}')} از ${toFaDigits('${ctx.pagesCount}')}'
              : 'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: pw.TextStyle(fontSize: base - 1, color: PdfColors.grey600),
        ),
      ),
      build: (ctx) => [
        kv(tr(fa, 'شخص', 'Contact'), rs(d, 'contact_name')),
        kv(
          tr(fa, 'تاریخ', 'Date'),
          formatDate(rs(d, 'date'), fa: fa, jalali: o.jalali),
        ),
        if (rs(d, 'due_date').isNotEmpty)
          kv(
            tr(fa, 'سررسید', 'Due date'),
            formatDate(rs(d, 'due_date'), fa: fa, jalali: o.jalali),
          ),
        if (rs(d, 'warehouse_name').isNotEmpty)
          kv(tr(fa, 'انبار', 'Warehouse'), rs(d, 'warehouse_name')),
        kv(tr(fa, 'وضعیت', 'Status'), docStatusLabel(fa, status)),
        pw.SizedBox(height: 8),
        if (small)
          ...data.map(
            (r) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.grey300),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(r[1], style: pw.TextStyle(fontSize: base)),
                  kv('${r[2]} × ${r[3]}', r[5]),
                ],
              ),
            ),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: data,
            headerStyle: pw.TextStyle(
              fontSize: base,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF0B7A3E),
            ),
            cellStyle: pw.TextStyle(fontSize: base),
            cellAlignment: fa
                ? pw.Alignment.centerRight
                : pw.Alignment.centerLeft,
            oddRowDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE3F2E7),
            ),
            border: null,
            columnWidths: {
              0: const pw.FixedColumnWidth(22),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(1.3),
              3: const pw.FlexColumnWidth(1.6),
              4: const pw.FlexColumnWidth(1.3),
              5: const pw.FlexColumnWidth(1.8),
            },
          ),
        pw.SizedBox(height: 10),
        pw.Container(
          width: small ? double.infinity : 220,
          child: pw.Column(
            children: [
              kv(tr(fa, 'جمع', 'Subtotal'), money(ri(d, 'subtotal'))),
              kv(tr(fa, 'تخفیف', 'Discount'), money(ri(d, 'discount'))),
              kv(tr(fa, 'مالیات', 'Tax'), money(ri(d, 'tax'))),
              pw.Divider(color: PdfColors.grey400),
              kv(
                tr(fa, 'مبلغ کل', 'Total'),
                money(ri(d, 'total')),
                bold: true,
              ),
            ],
          ),
        ),
        if (rs(d, 'note').isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            '${tr(fa, 'یادداشت', 'Note')}: ${rs(d, 'note')}',
            style: pw.TextStyle(fontSize: base),
          ),
        ],
        if (!small) ...[
          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              pw.Text(
                tr(fa, 'امضای فروشنده', 'Seller signature'),
                style: pw.TextStyle(fontSize: base),
              ),
              pw.Text(
                tr(fa, 'امضای خریدار', 'Buyer signature'),
                style: pw.TextStyle(fontSize: base),
              ),
            ],
          ),
        ],
      ],
    ),
  );
  return doc.save();
}

/// PDF options + live preview of the generated bytes, with share,
/// print and save handled by the platform (no business data changes).
class InvoicePdfPage extends StatefulWidget {
  const InvoicePdfPage({super.key, required this.id});
  final int id;

  @override
  State<InvoicePdfPage> createState() => _InvoicePdfPageState();
}

class _InvoicePdfPageState extends State<InvoicePdfPage> {
  InvoiceSnapshot? _snap;
  PdfOptions? _opts;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = context.app;
    try {
      final doc = await app.repo.document(widget.id);
      if (doc == null) {
        throw StateError(tr(app.fa, 'سند یافت نشد.', 'Document not found.'));
      }
      final lines = await app.repo.documentLines(widget.id);
      final biz = await app.repo.business();
      setState(() {
        _snap = InvoiceSnapshot(doc: doc, lines: lines, business: biz);
        _opts = PdfOptions(
          fa: app.fa,
          toman: app.toman,
          jalali: app.jalali,
          showQr: rs(doc, 'kind') == 'sale' || rs(doc, 'kind') == 'purchase',
        );
      });
    } catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final s = _snap;
    final o = _opts;
    return Scaffold(
      appBar: AppBar(title: Text(tr(fa, 'خروجی PDF', 'PDF export'))),
      body: _error != null
          ? EmptyState(faText: '$_error', enText: '$_error')
          : (s == null || o == null)
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final p in PaperSize.values)
                        ChoiceChip(
                          key: Key('pdf.paper.${p.name}'),
                          label: Text(switch (p) {
                            PaperSize.a4 => 'A4',
                            PaperSize.a5 => 'A5',
                            PaperSize.roll80 => tr(fa, 'رول ۸۰', '80mm'),
                          }),
                          selected: o.paper == p,
                          onSelected: (_) =>
                              setState(() => _opts = o.copyWith(paper: p)),
                        ),
                      ChoiceChip(
                        key: const Key('pdf.lang'),
                        label: Text(o.fa ? 'فارسی' : 'English'),
                        selected: true,
                        onSelected: (_) =>
                            setState(() => _opts = o.copyWith(fa: !o.fa)),
                      ),
                      FilterChip(
                        key: const Key('pdf.qr'),
                        label: Text(tr(fa, 'کد QR', 'QR code')),
                        selected: o.showQr,
                        onSelected: (v) =>
                            setState(() => _opts = o.copyWith(showQr: v)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PdfPreview(
                    key: ValueKey(
                      '${o.paper}-${o.fa}-${o.showQr}',
                    ),
                    build: (_) => buildInvoicePdf(s, o),
                    initialPageFormat: paperFormat(o.paper),
                    canChangePageFormat: false,
                    canChangeOrientation: false,
                    canDebug: false,
                    allowPrinting: true,
                    allowSharing: true,
                    pdfFileName: sanitizeFileName(
                      'helium-${rs(s.doc, 'kind')}-${rs(s.doc, 'number')}.pdf',
                    ),
                    onError: (context, error) => EmptyState(
                      faText: 'ساخت PDF ناموفق بود: $error',
                      enText: 'PDF generation failed: $error',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
