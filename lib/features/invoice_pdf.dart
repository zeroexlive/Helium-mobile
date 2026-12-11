import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/export.dart';
import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import '../widgets/kit_assets.dart';
import 'catalog.dart' show docKindLabel, docStatusLabel;
import 'documents.dart'
    show DocumentsNavBar, amountDigits, counterpartyLabel, isInvoiceKind;
import 'scanner.dart' show scanCode;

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
    this.showLogo = true,
  });
  final PaperSize paper;
  final bool fa;
  final bool toman;
  final bool jalali;
  final bool showQr;
  final bool showLogo;

  PdfOptions copyWith({
    PaperSize? paper,
    bool? fa,
    bool? showQr,
    bool? showLogo,
  }) => PdfOptions(
    paper: paper ?? this.paper,
    fa: fa ?? this.fa,
    toman: toman,
    jalali: jalali,
    showQr: showQr ?? this.showQr,
    showLogo: showLogo ?? this.showLogo,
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
String invoiceQrPayload(InvoiceSnapshot s) =>
    'helium:invoice:v1:${invoiceWorkspaceId(s.business)}:${ri(s.doc, 'id')}';

/// Opaque identity of the local workspace (business row id + creation
/// stamp digits). Used to refuse invoice QR codes from other workspaces.
String invoiceWorkspaceId(DbRow? business) {
  final created = rs(business ?? const {}, 'created_at');
  return '${ri(business ?? const {}, 'id')}-${created.replaceAll(RegExp(r'[^0-9]'), '')}';
}

/// Parses a scanned invoice QR. Returns the document id when the code
/// is a v1 Helium invoice code of workspace [ws], otherwise null.
int? parseInvoiceQr(String code, String ws) {
  final parts = code.trim().split(':');
  if (parts.length != 5) return null;
  if (parts[0] != 'helium' || parts[1] != 'invoice' || parts[2] != 'v1') {
    return null;
  }
  if (parts[3] != ws) return null;
  return int.tryParse(parts[4]);
}

Future<Uint8List> buildInvoicePdf(InvoiceSnapshot s, PdfOptions o) async {
  final theme = await pdfTheme();
  final logo = pw.MemoryImage(
    (await rootBundle.load(
      'assets/images/helium-mark.png',
    )).buffer.asUint8List(),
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

  final doc = pw.Document(title: title, creator: 'Helium', producer: 'Helium');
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
              if (o.showLogo) ...[
                pw.Image(logo, width: small ? 20 : 34, height: small ? 20 : 34),
                pw.SizedBox(width: 8),
              ],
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
              kv(tr(fa, 'مبلغ کل', 'Total'), money(ri(d, 'total')), bold: true),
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

// ---------------------------------------------------------------------------
// shared helpers
// ---------------------------------------------------------------------------

/// Loads the immutable snapshot of document [id] (null when missing).
Future<InvoiceSnapshot?> loadInvoiceSnapshot(
  BuildContext context,
  int id,
) async {
  final app = context.app;
  final doc = await app.repo.document(id);
  if (doc == null) return null;
  final lines = await app.repo.documentLines(id);
  final biz = await app.repo.business();
  return InvoiceSnapshot(doc: doc, lines: lines, business: biz);
}

PdfOptions defaultPdfOptions(BuildContext context, DbRow doc) {
  final app = context.app;
  return PdfOptions(
    fa: app.fa,
    toman: app.toman,
    jalali: app.jalali,
    showQr: isInvoiceKind(rs(doc, 'kind')),
  );
}

String defaultPdfFileName(DbRow doc) =>
    sanitizeFileName('Helium-${rs(doc, 'number')}.pdf');

String _docTitle(bool fa, DbRow doc) {
  final kind = rs(doc, 'kind');
  final label = isInvoiceKind(kind)
      ? tr(fa, 'فاکتور', 'Invoice')
      : docKindLabel(fa, kind);
  return '$label ${rs(doc, 'number')}';
}

/// Snapshot loader + not-found / error states shared by the pushed pages.
class _SnapshotPage extends StatefulWidget {
  const _SnapshotPage({
    required this.id,
    required this.title,
    required this.builder,
  });
  final int id;
  final String title;
  final Widget Function(BuildContext context, InvoiceSnapshot snap) builder;

  @override
  State<_SnapshotPage> createState() => _SnapshotPageState();
}

class _SnapshotPageState extends State<_SnapshotPage> {
  late final Future<InvoiceSnapshot?> _future = loadInvoiceSnapshot(
    context,
    widget.id,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<InvoiceSnapshot?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return KitPage(
            title: widget.title,
            bottomNav: const DocumentsNavBar(),
            children: const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          );
        }
        final s = snap.data;
        if (snap.hasError || s == null) {
          return KitPage(
            title: widget.title,
            bottomNav: const DocumentsNavBar(),
            children: [
              KitSection(
                children: [
                  snap.hasError
                      ? EmptyState(
                          faText: '${snap.error}',
                          enText: '${snap.error}',
                        )
                      : const EmptyState(
                          faText: 'سند یافت نشد.',
                          enText: 'Document not found.',
                        ),
                ],
              ),
            ],
          );
        }
        return widget.builder(context, s);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// document summary (print.html section, reused by the document view)
// ---------------------------------------------------------------------------

/// «فاکتور {number}» section: counterparty + status, one row per line
/// with its stored total, and the document total.
class DocumentSummarySection extends StatelessWidget {
  const DocumentSummarySection({
    super.key,
    required this.doc,
    required this.lines,
  });
  final DbRow doc;
  final List<DbRow> lines;

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final toman = context.app.toman;
    final kind = rs(doc, 'kind');
    final contact = rs(doc, 'contact_name');
    return KitSection(
      title: _docTitle(fa, doc),
      children: [
        KitRecord(
          title: counterpartyLabel(fa, kind),
          subtitle: contact.isEmpty ? '—' : contact,
          status: docStatusLabel(fa, rs(doc, 'status')),
          showChevron: false,
        ),
        for (final l in lines)
          KitRecord(
            title: rs(l, 'product_name'),
            subtitle:
                '${formatQty(ri(l, 'qty_milli'), fa: fa)} ${rs(l, 'product_unit')}'
                    .trim(),
            status: amountDigits(ri(l, 'line_total'), fa: fa, toman: toman),
            showChevron: false,
          ),
        KitRecord(
          title: tr(fa, 'جمع', 'Total'),
          subtitle: '',
          status: amountDigits(ri(doc, 'total'), fa: fa, toman: toman),
          showChevron: false,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// print preview (print.html)
// ---------------------------------------------------------------------------

class InvoicePrintPage extends StatefulWidget {
  const InvoicePrintPage({super.key, required this.id});
  final int id;

  @override
  State<InvoicePrintPage> createState() => _InvoicePrintPageState();
}

class _InvoicePrintPageState extends State<InvoicePrintPage> {
  bool _busy = false;

  Future<void> _share(InvoiceSnapshot s) async {
    setState(() => _busy = true);
    try {
      final bytes = await buildInvoicePdf(s, defaultPdfOptions(context, s.doc));
      await shareBytes(
        bytes,
        fileName: defaultPdfFileName(s.doc),
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final title = tr(fa, 'پیش‌نمایش چاپ فاکتور', 'Invoice print preview');
    return _SnapshotPage(
      id: widget.id,
      title: title,
      builder: (context, s) => KitPage(
        title: title,
        bottomNav: const DocumentsNavBar(),
        children: [
          DocumentSummarySection(doc: s.doc, lines: s.lines),
          KitButton(
            tr(fa, 'اشتراک PDF', 'Share PDF'),
            key: const Key('print.share-pdf'),
            primary: true,
            busy: _busy,
            onPressed: _busy ? null : () => _share(s),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// invoice QR (invoice-qr.html)
// ---------------------------------------------------------------------------

class InvoiceQrPage extends StatefulWidget {
  const InvoiceQrPage({super.key, required this.id});
  final int id;

  @override
  State<InvoiceQrPage> createState() => _InvoiceQrPageState();
}

class _InvoiceQrPageState extends State<InvoiceQrPage> {
  final _qrKey = GlobalKey();
  bool _busy = false;

  Future<void> _shareImage(InvoiceSnapshot s) async {
    setState(() => _busy = true);
    try {
      final boundary =
          _qrKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      await shareBytes(
        data.buffer.asUint8List(),
        fileName: sanitizeFileName('Helium-QR-${rs(s.doc, 'number')}.png'),
        mimeType: 'image/png',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyId(InvoiceSnapshot s) async {
    await Clipboard.setData(ClipboardData(text: invoiceQrPayload(s)));
    if (mounted) showOk(context, 'شناسه سند کپی شد.', 'Document ID copied.');
  }

  Future<void> _scan(InvoiceSnapshot s) async {
    final router = GoRouter.of(context);
    final code = await scanCode(
      context,
      titleFa: 'اسکن QR فاکتور',
      titleEn: 'Scan invoice QR',
    );
    if (code == null || !mounted) return;
    final id = parseInvoiceQr(code, invoiceWorkspaceId(s.business));
    if (id == null) {
      showError(
        context,
        tr(
          context.fa,
          'این کد QR متعلق به فاکتوری از این فضای کاری نیست.',
          'This QR code is not an invoice of this workspace.',
        ),
      );
      return;
    }
    final doc = await context.app.repo.document(id);
    if (!mounted) return;
    if (doc == null) {
      showError(
        context,
        tr(context.fa, 'سند یافت نشد.', 'Document not found.'),
      );
      return;
    }
    router.push('/document/$id');
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final title = tr(fa, 'QR فاکتور', 'Invoice QR');
    return _SnapshotPage(
      id: widget.id,
      title: title,
      builder: (context, s) {
        final svg = pw.Barcode.qrCode().toSvg(
          invoiceQrPayload(s),
          width: 180,
          height: 180,
          drawText: false,
        );
        return KitPage(
          title: title,
          backFirst: true,
          bottomNav: const DocumentsNavBar(),
          children: [
            KitSection(
              title: _docTitle(fa, s.doc),
              children: [
                Center(
                  child: RepaintBoundary(
                    key: _qrKey,
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: SvgPicture.string(svg, width: 180, height: 180),
                    ),
                  ),
                ),
                KitParagraph(
                  tr(
                    fa,
                    'شناسه محلی سند · فقط در فضای کاری مربوط قابل باز کردن است.',
                    'Local document ID · opens only in its own workspace.',
                  ),
                ),
                KitButton(
                  tr(fa, 'اشتراک تصویر QR', 'Share QR image'),
                  key: const Key('invoice-qr.share'),
                  primary: true,
                  busy: _busy,
                  onPressed: _busy ? null : () => _shareImage(s),
                ),
                KitButton(
                  tr(fa, 'کپی شناسه سند', 'Copy document ID'),
                  key: const Key('invoice-qr.copy'),
                  onPressed: () => _copyId(s),
                ),
                KitButton(
                  tr(fa, 'اسکن QR فاکتور', 'Scan invoice QR'),
                  key: const Key('invoice-qr.scan'),
                  icon: 'qr',
                  onPressed: () => _scan(s),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// PDF export flow (pdf-options -> pdf-preview -> pdf-success / pdf-error)
// ---------------------------------------------------------------------------

enum _PdfStep { options, preview, success, error }

/// PDF options, rendered preview, then save / share / print with
/// success and error states. Never changes business data.
class InvoicePdfPage extends StatefulWidget {
  const InvoicePdfPage({super.key, required this.id});
  final int id;

  @override
  State<InvoicePdfPage> createState() => _InvoicePdfPageState();
}

class _InvoicePdfPageState extends State<InvoicePdfPage> {
  InvoiceSnapshot? _snap;
  PdfOptions? _opts;
  Object? _loadError;
  bool _loaded = false;
  final _fileCtrl = TextEditingController();

  _PdfStep _step = _PdfStep.options;

  /// Bytes + raster pages of the current preview.
  Uint8List? _bytes;
  List<Uint8List> _pages = const [];
  bool _rendering = false;
  Object? _renderError;
  double _zoom = 1;

  bool _busy = false;
  String _savedName = '';
  String _errorText = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _fileCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await loadInvoiceSnapshot(context, widget.id);
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _snap = s;
        if (s != null) {
          _opts = defaultPdfOptions(context, s.doc);
          _fileCtrl.text = defaultPdfFileName(s.doc);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _loadError = e;
        });
      }
    }
  }

  String get _fileName {
    var n = _fileCtrl.text.trim();
    if (n.isEmpty) n = defaultPdfFileName(_snap!.doc);
    if (!n.toLowerCase().endsWith('.pdf')) n = '$n.pdf';
    return sanitizeFileName(n);
  }

  Future<void> _preview() async {
    final s = _snap!, o = _opts!;
    setState(() {
      _step = _PdfStep.preview;
      _rendering = true;
      _renderError = null;
      _pages = const [];
      _bytes = null;
      _zoom = 1;
    });
    try {
      final bytes = await buildInvoicePdf(s, o);
      final pages = <Uint8List>[];
      await for (final page in Printing.raster(bytes, dpi: 110)) {
        pages.add(await page.toPng());
      }
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _pages = pages;
        _rendering = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rendering = false;
        _renderError = e;
      });
    }
  }

  Future<Uint8List> _ensureBytes() async =>
      _bytes ??= await buildInvoicePdf(_snap!, _opts!);

  Future<void> _save() async {
    final dialogTitle = tr(context.fa, 'ذخیره PDF', 'Save PDF');
    setState(() => _busy = true);
    try {
      final bytes = await _ensureBytes();
      final name = _fileName;
      final path = await FilePicker.saveFile(
        dialogTitle: dialogTitle,
        fileName: name,
        bytes: bytes,
      );
      if (!mounted) return;
      if (path == null) return; // cancelled by the user
      setState(() {
        _savedName = name;
        _step = _PdfStep.success;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = '$e';
        _step = _PdfStep.error;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    try {
      final bytes = await _ensureBytes();
      await shareBytes(bytes, fileName: _fileName, mimeType: 'application/pdf');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _print() async {
    try {
      final bytes = await _ensureBytes();
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: _fileName);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _openFile() {
    final bytes = _bytes;
    if (bytes == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PdfFileViewer(
          title: _savedName,
          bytes: bytes,
          fileName: _savedName,
        ),
      ),
    );
  }

  void _back() {
    switch (_step) {
      case _PdfStep.options:
        Navigator.of(context).maybePop();
      case _PdfStep.preview:
        setState(() => _step = _PdfStep.options);
      case _PdfStep.success:
      case _PdfStep.error:
        setState(() => _step = _PdfStep.preview);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final s = _snap;
    final o = _opts;
    if (!_loaded || _loadError != null || s == null || o == null) {
      return KitPage(
        title: tr(fa, 'تنظیمات خروجی PDF', 'PDF export settings'),
        backFirst: true,
        bottomNav: const DocumentsNavBar(),
        children: [
          if (!_loaded)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            KitSection(
              children: [
                _loadError != null
                    ? EmptyState(faText: '$_loadError', enText: '$_loadError')
                    : const EmptyState(
                        faText: 'سند یافت نشد.',
                        enText: 'Document not found.',
                      ),
              ],
            ),
        ],
      );
    }
    return PopScope(
      canPop: _step == _PdfStep.options,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: switch (_step) {
        _PdfStep.options => _optionsView(fa, s, o),
        _PdfStep.preview => _previewView(fa, s, o),
        _PdfStep.success => _successView(fa),
        _PdfStep.error => _errorView(fa),
      },
    );
  }

  Widget _optionsView(bool fa, InvoiceSnapshot s, PdfOptions o) {
    String yesNo(bool v) => v ? tr(fa, 'بله', 'Yes') : tr(fa, 'خیر', 'No');
    final yn = [(true, yesNo(true)), (false, yesNo(false))];
    return KitPage(
      title: tr(fa, 'تنظیمات خروجی PDF', 'PDF export settings'),
      backFirst: true,
      onBack: _back,
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSection(
          title: tr(fa, 'محتوای سند', 'Document content'),
          children: [
            KitSelect<PaperSize>(
              label: tr(fa, 'اندازه کاغذ', 'Paper size'),
              fieldKey: const Key('pdf.paper'),
              value: o.paper,
              items: [
                (PaperSize.a4, 'A4'),
                (PaperSize.a5, 'A5'),
                (PaperSize.roll80, tr(fa, '۸۰ میلی‌متر', '80 mm')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _opts = o.copyWith(paper: v));
              },
            ),
            KitSelect<bool>(
              label: tr(fa, 'زبان', 'Language'),
              fieldKey: const Key('pdf.lang'),
              value: o.fa,
              items: const [(true, 'فارسی'), (false, 'English')],
              onChanged: (v) {
                if (v != null) setState(() => _opts = o.copyWith(fa: v));
              },
            ),
            KitSelect<bool>(
              label: tr(fa, 'نمایش لوگو', 'Show logo'),
              fieldKey: const Key('pdf.logo'),
              value: o.showLogo,
              items: yn,
              onChanged: (v) {
                if (v != null) setState(() => _opts = o.copyWith(showLogo: v));
              },
            ),
            if (isInvoiceKind(rs(s.doc, 'kind')))
              KitSelect<bool>(
                label: tr(fa, 'نمایش QR فاکتور', 'Show invoice QR'),
                fieldKey: const Key('pdf.qr'),
                value: o.showQr,
                items: yn,
                onChanged: (v) {
                  if (v != null) setState(() => _opts = o.copyWith(showQr: v));
                },
              ),
            KitField(
              label: tr(fa, 'نام فایل', 'File name'),
              fieldKey: const Key('pdf.file-name'),
              controller: _fileCtrl,
              ltr: true,
            ),
            KitButton(
              tr(fa, 'پیش‌نمایش PDF', 'Preview PDF'),
              key: const Key('pdf.preview'),
              icon: 'pdf',
              primary: true,
              onPressed: _preview,
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('pdf.cancel'),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _previewView(bool fa, InvoiceSnapshot s, PdfOptions o) {
    final ready = !_rendering && _renderError == null && _bytes != null;
    Widget paper;
    if (_rendering) {
      paper = const KitPaper(
        children: [
          Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    } else if (_renderError != null) {
      paper = KitSection(
        children: [
          EmptyState(
            faText: 'ساخت PDF ناموفق بود: $_renderError',
            enText: 'PDF generation failed: $_renderError',
          ),
        ],
      );
    } else {
      paper = LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth * _zoom;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFCBD5CF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x15234B33),
                  blurRadius: 18,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: w,
                child: Column(
                  key: const Key('pdf.preview-pages'),
                  children: [
                    for (var i = 0; i < _pages.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, color: Color(0xFFCBD5CF)),
                      Image.memory(
                        _pages[i],
                        width: w,
                        fit: BoxFit.fitWidth,
                        gaplessPlayback: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
    return KitPage(
      title: tr(fa, 'پیش‌نمایش PDF', 'PDF preview'),
      backFirst: true,
      onBack: _back,
      bottomNav: const DocumentsNavBar(),
      children: [
        paper,
        KitPair(
          KitButton(
            tr(fa, 'بزرگ‌نمایی +', 'Zoom in +'),
            key: const Key('pdf.zoom-in'),
            margin: EdgeInsets.zero,
            onPressed: ready && _zoom < 3
                ? () => setState(
                    () => _zoom = _zoom + 0.5 > 3 ? 3.0 : _zoom + 0.5,
                  )
                : null,
          ),
          KitButton(
            tr(fa, 'کوچک‌نمایی −', 'Zoom out −'),
            key: const Key('pdf.zoom-out'),
            margin: EdgeInsets.zero,
            onPressed: ready && _zoom > 1
                ? () => setState(
                    () => _zoom = _zoom - 0.5 < 1 ? 1.0 : _zoom - 0.5,
                  )
                : null,
          ),
        ),
        KitButton(
          tr(fa, 'تنظیمات خروجی', 'Export settings'),
          key: const Key('pdf.options'),
          icon: 'settings',
          onPressed: () => setState(() => _step = _PdfStep.options),
        ),
        KitButton(
          tr(fa, 'ذخیره PDF', 'Save PDF'),
          key: const Key('pdf.save'),
          icon: 'download',
          primary: true,
          busy: _busy,
          onPressed: ready && !_busy ? _save : null,
        ),
        KitButton(
          tr(fa, 'اشتراک PDF', 'Share PDF'),
          key: const Key('pdf.share'),
          icon: 'share',
          onPressed: ready ? _share : null,
        ),
        KitButton(
          tr(fa, 'چاپ', 'Print'),
          key: const Key('pdf.print'),
          icon: 'print',
          onPressed: ready ? _print : null,
        ),
        KitButton(
          tr(fa, 'بازگشت', 'Back'),
          key: const Key('pdf.back'),
          onPressed: _back,
        ),
      ],
    );
  }

  Widget _successView(bool fa) {
    return KitPage(
      title: tr(fa, 'PDF آماده است', 'PDF is ready'),
      backFirst: true,
      onBack: _back,
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSection(
          title: tr(fa, 'فایل ایجاد شد', 'File created'),
          children: [
            const Center(child: KitImage('receipt-success', width: 115)),
            KitRecord(
              title: tr(fa, 'نام فایل', 'File name'),
              subtitle: '',
              status: _savedName,
              showChevron: false,
            ),
            KitButton(
              tr(fa, 'باز کردن فایل', 'Open file'),
              key: const Key('pdf.open'),
              onPressed: _openFile,
            ),
            KitButton(
              tr(fa, 'اشتراک PDF', 'Share PDF'),
              key: const Key('pdf.success-share'),
              icon: 'share',
              onPressed: _share,
            ),
            KitButton(
              tr(fa, 'پایان', 'Done'),
              key: const Key('pdf.done'),
              primary: true,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _errorView(bool fa) {
    return KitPage(
      title: tr(fa, 'خطای خروجی PDF', 'PDF export error'),
      backFirst: true,
      onBack: _back,
      bottomNav: const DocumentsNavBar(),
      children: [
        KitSection(
          title: tr(fa, 'فایل ذخیره نشد', 'File was not saved'),
          children: [
            KitParagraph(
              tr(
                fa,
                'فضای ذخیره یا مجوز مقصد را بررسی کنید. هیچ سند مالی تغییر نکرده است.',
                'Check storage space or destination permission. No financial document was changed.',
              ),
            ),
            if (_errorText.isNotEmpty) KitSmall(_errorText),
            KitButton(
              tr(fa, 'تلاش دوباره', 'Try again'),
              key: const Key('pdf.retry'),
              primary: true,
              busy: _busy,
              onPressed: _busy ? null : _save,
            ),
            KitButton(
              tr(fa, 'انتخاب محل دیگر', 'Choose another location'),
              key: const Key('pdf.other-location'),
              onPressed: _busy ? null : _save,
            ),
            KitButton(
              tr(fa, 'انصراف', 'Cancel'),
              key: const Key('pdf.error-cancel'),
              onPressed: () => setState(() => _step = _PdfStep.preview),
            ),
          ],
        ),
      ],
    );
  }
}

/// In-app viewer for a saved PDF («باز کردن فایل»).
class _PdfFileViewer extends StatelessWidget {
  const _PdfFileViewer({
    required this.title,
    required this.bytes,
    required this.fileName,
  });
  final String title;
  final Uint8List bytes;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KitHeader(
        title: title,
        backFirst: true,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: PdfPreview(
        build: (_) async => bytes,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        pdfFileName: fileName,
      ),
    );
  }
}
