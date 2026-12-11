import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../data/db.dart';
import '../widgets/common.dart';
import '../widgets/kit_ui.dart';
import 'catalog.dart' show ProductEditPage;
import 'documents.dart' show DocumentsNavBar;

/// Maximum accepted code length. Raw content is treated as data only:
/// never launched, never interpreted as a command or URL.
const int kMaxCodeLength = 128;

/// Sanitize a raw scanned/typed code: strip control characters,
/// normalize Persian/Arabic digits, trim, and cap length. Leading
/// zeroes are preserved.
String sanitizeCode(String raw) {
  final noCtrl = raw.replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), '');
  final s = normalizeDigits(noCtrl).trim();
  return s.length > kMaxCodeLength ? s.substring(0, kMaxCodeLength) : s;
}

/// Validate EAN-13 / EAN-8 / UPC-A check digits when the code is
/// purely numeric with one of those lengths. Other symbologies pass.
bool checksumOk(String code) {
  if (!RegExp(r'^\d+$').hasMatch(code)) return true;
  if (code.length != 8 && code.length != 12 && code.length != 13) {
    return true;
  }
  final digits = code.split('').map(int.parse).toList();
  final check = digits.removeLast();
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    // Weights alternate 3,1 starting from the digit next to the check.
    final fromRight = digits.length - 1 - i;
    sum += digits[i] * (fromRight.isEven ? 3 : 1);
  }
  return (10 - sum % 10) % 10 == check;
}

/// Opens the scanner and returns a sanitized code, or null when the
/// user cancels. Manual entry is always available and needs no camera
/// permission. The scanner never mutates data itself.
Future<String?> scanCode(
  BuildContext context, {
  String? titleFa,
  String? titleEn,
  String? draftLabel,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScannerPage(
        titleFa: titleFa,
        titleEn: titleEn,
        draftLabel: draftLabel,
      ),
    ),
  );
}

/// Callback used by [scanProducts]: add [qtyMilli] of [product] to the
/// caller's draft. Throw to reject (the error is shown and the scanner
/// stays on the result step).
typedef ScanAddProduct = FutureOr<void> Function(DbRow product, int qtyMilli);

/// Product scanning flow for drafts (scan -> result / unknown /
/// ambiguous). Every confirmed product is handed to [onAdd]; the
/// scanner itself never writes data. «افزودن و ادامه اسکن» keeps the
/// camera open for the next item.
Future<void> scanProducts(
  BuildContext context, {
  required ScanAddProduct onAdd,
  String? draftLabel,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScannerPage(onAdd: onAdd, draftLabel: draftLabel),
    ),
  );
}

enum _Step { camera, manual, permission, result, unknown, ambiguous }

class ScannerPage extends StatefulWidget {
  const ScannerPage({
    super.key,
    this.titleFa,
    this.titleEn,
    this.draftLabel,
    this.onAdd,
  });
  final String? titleFa;
  final String? titleEn;

  /// Draft number shown in the privacy notice («پیش‌نویس F-10433»).
  final String? draftLabel;

  /// When set the page resolves codes to products (result / unknown /
  /// ambiguous steps) instead of returning the raw code.
  final ScanAddProduct? onAdd;

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );
  final _manual = TextEditingController();
  final _qty = TextEditingController(text: '1');
  bool _handled = false;
  bool _busy = false;
  _Step _step = _Step.camera;

  /// The code being resolved (result / unknown / ambiguous).
  String _code = '';
  DbRow? _product;
  List<DbRow> _matches = const [];

  bool get _resolve => widget.onAdd != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_step != _Step.camera || _handled) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_safeStart());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_controller.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _manual.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _safeStart() async {
    try {
      await _controller.start();
    } catch (_) {
      // The preview's errorBuilder reports the failure.
    }
  }

  void _toStep(_Step step) {
    if (step != _Step.camera) unawaited(_controller.stop());
    setState(() => _step = step);
    // Re-entering the camera step re-mounts MobileScanner, which
    // starts the (auto-start) controller itself.
    if (step == _Step.camera) _handled = false;
  }

  void _finish(String raw) {
    if (_handled) return;
    final code = sanitizeCode(raw);
    if (code.isEmpty) return;
    if (!checksumOk(code)) {
      showError(
        context,
        tr(
          context.fa,
          'رقم کنترل بارکد نامعتبر است. دوباره اسکن کنید.',
          'Invalid barcode check digit. Scan again.',
        ),
      );
      return;
    }
    _handled = true;
    unawaited(_controller.stop());
    if (_resolve) {
      unawaited(_lookup(code));
    } else {
      Navigator.of(context).pop(code);
    }
  }

  Future<void> _lookup(String code) async {
    final repo = context.app.repo;
    final exact = await repo.productByBarcode(code);
    final bySku = await repo.q(
      'SELECT * FROM products WHERE archived=0 AND sku=? ORDER BY name',
      [code],
    );
    final all = <int, DbRow>{};
    if (exact != null) all[ri(exact, 'id')] = exact;
    for (final r in bySku) {
      all[ri(r, 'id')] = r;
    }
    final matches = all.values.toList();
    if (!mounted) return;
    _code = code;
    if (matches.isEmpty) {
      setState(() => _step = _Step.unknown);
    } else if (matches.length == 1) {
      await _showResult(ri(matches.first, 'id'));
    } else {
      setState(() {
        _matches = matches;
        _step = _Step.ambiguous;
      });
    }
  }

  Future<void> _showResult(int productId) async {
    final rows = await context.app.repo.q(
      'SELECT p.*, COALESCE((SELECT SUM(qty_milli) FROM stock_balances b '
      'WHERE b.product_id=p.id),0) AS stock_milli FROM products p '
      'WHERE p.id=?',
      [productId],
    );
    if (!mounted) return;
    if (rows.isEmpty) {
      setState(() => _step = _Step.unknown);
      return;
    }
    setState(() {
      _product = rows.first;
      _qty.text = '1';
      _step = _Step.result;
    });
  }

  Future<void> _add({required bool again}) async {
    final p = _product;
    final onAdd = widget.onAdd;
    if (p == null || onAdd == null) return;
    final qty = parseQty(_qty.text);
    if (qty == null || qty <= 0) {
      showError(
        context,
        tr(context.fa, 'تعداد معتبر وارد کنید.', 'Enter a valid quantity.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await onAdd(p, qty);
      if (!mounted) return;
      if (again) {
        _product = null;
        _toStep(_Step.camera);
      } else {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickExisting() async {
    final picked = await Navigator.of(context).push<DbRow>(
      MaterialPageRoute(builder: (_) => const _ProductPickerPage()),
    );
    if (picked == null || !mounted) return;
    await _showResult(ri(picked, 'id'));
  }

  Future<void> _defineNew() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ProductEditPage(id: 0, initialBarcode: _code),
      ),
    );
    if (!mounted) return;
    final p = await context.app.repo.productByBarcode(_code);
    if (p != null && mounted) await _showResult(ri(p, 'id'));
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && v.trim().isNotEmpty) {
        _finish(v);
        return;
      }
    }
  }

  void _onCameraError(MobileScannerException error) {
    if (error.errorCode != MobileScannerErrorCode.permissionDenied) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _step == _Step.camera) _toStep(_Step.permission);
    });
  }

  String _title(bool fa) => switch (_step) {
    _Step.camera => tr(
      fa,
      widget.titleFa ?? 'اسکن کالا',
      widget.titleEn ?? 'Scan item',
    ),
    _Step.manual => tr(fa, 'ورود دستی کد', 'Enter code manually'),
    _Step.permission => tr(fa, 'دسترسی دوربین', 'Camera access'),
    _Step.result => tr(fa, 'کالا شناسایی شد', 'Item found'),
    _Step.unknown => tr(fa, 'کد ناشناخته', 'Unknown code'),
    _Step.ambiguous => tr(fa, 'چند نتیجه برای کد', 'Several matches'),
  };

  void _back() {
    switch (_step) {
      case _Step.camera:
        Navigator.of(context).pop();
      case _Step.manual:
      case _Step.permission:
      case _Step.result:
      case _Step.unknown:
      case _Step.ambiguous:
        _toStep(_Step.camera);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return PopScope(
      canPop: _step == _Step.camera,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: KitPage(
        title: _title(fa),
        onBack: _back,
        bottomNav: const DocumentsNavBar(),
        children: switch (_step) {
          _Step.camera => _camera(fa),
          _Step.manual => _manualStep(fa),
          _Step.permission => _permission(fa),
          _Step.result => _result(fa),
          _Step.unknown => _unknown(fa),
          _Step.ambiguous => _ambiguous(fa),
        },
      ),
    );
  }

  Widget _cancel(bool fa, {String? faText, String? enText, Key? key}) =>
      KitButton(
        tr(fa, faText ?? 'لغو', enText ?? 'Cancel'),
        key: key,
        onPressed: () => Navigator.of(context).pop(),
      );

  List<Widget> _camera(bool fa) {
    final draft = widget.draftLabel;
    return [
      KitNotice(
        tr(
          fa,
          'دوربین فقط روی دستگاه پردازش می‌شود${draft == null ? '' : ' · پیش‌نویس $draft'}',
          'The camera is processed on this device only${draft == null ? '' : ' · draft $draft'}',
        ),
      ),
      KitScannerFrame(
        camera: MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error) {
            _onCameraError(error);
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(
                    fa,
                    'دوربین در دسترس نیست. کد را دستی وارد کنید.',
                    'Camera unavailable. Enter the code manually.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFC5E3CE)),
                ),
              ),
            );
          },
        ),
      ),
      KitParagraph(
        tr(
          fa,
          'بارکد یا QR کالا را داخل کادر قرار دهید.',
          'Place the item barcode or QR inside the frame.',
        ),
      ),
      ValueListenableBuilder<MobileScannerState>(
        valueListenable: _controller,
        builder: (context, state, _) {
          final torchOk =
              state.isInitialized && state.torchState != TorchState.unavailable;
          final flipOk =
              state.isInitialized && (state.availableCameras ?? 2) > 1;
          return KitPair(
            KitButton(
              tr(fa, 'چراغ قوه', 'Torch'),
              key: const Key('scanner.torch'),
              icon: 'flash',
              onPressed: torchOk ? () => _controller.toggleTorch() : null,
            ),
            KitButton(
              tr(fa, 'تعویض دوربین', 'Switch camera'),
              key: const Key('scanner.flip'),
              icon: 'scan',
              onPressed: flipOk ? () => _controller.switchCamera() : null,
            ),
          );
        },
      ),
      KitButton(
        tr(fa, 'ورود دستی کد', 'Enter code manually'),
        key: const Key('scanner.manual'),
        icon: 'edit',
        onPressed: () => _toStep(_Step.manual),
      ),
      _cancel(
        fa,
        faText: 'لغو اسکن',
        enText: 'Cancel scan',
        key: const Key('scanner.cancel'),
      ),
    ];
  }

  List<Widget> _manualStep(bool fa) => [
    KitSection(
      title: tr(fa, 'بارکد یا شناسه کالا', 'Barcode or item code'),
      children: [
        KitField(
          label: tr(fa, 'کد', 'Code'),
          fieldKey: const Key('scanner.manual-input'),
          controller: _manual,
          ltr: true,
        ),
        KitButton(
          tr(fa, 'جست‌وجوی کد', 'Look up code'),
          key: const Key('scanner.manual-submit'),
          primary: true,
          onPressed: () => _finish(_manual.text),
        ),
        KitButton(
          tr(fa, 'بازگشت به دوربین', 'Back to camera'),
          key: const Key('scanner.manual-camera'),
          icon: 'scan',
          onPressed: () => _toStep(_Step.camera),
        ),
      ],
    ),
  ];

  List<Widget> _permission(bool fa) => [
    KitSection(
      title: tr(
        fa,
        'برای اسکن به دوربین نیاز داریم',
        'We need the camera to scan',
      ),
      children: [
        KitParagraph(
          tr(
            fa,
            'مجوز دوربین فقط هنگام اسکن درخواست می‌شود. تصاویر ذخیره یا ارسال نمی‌شوند.',
            'Camera permission is requested only while scanning. Images are never stored or sent.',
          ),
        ),
        KitButton(
          tr(fa, 'درخواست مجوز دوربین', 'Request camera permission'),
          key: const Key('scanner.permission-request'),
          primary: true,
          onPressed: () => _toStep(_Step.camera),
        ),
        KitButton(
          tr(fa, 'ورود دستی کد', 'Enter code manually'),
          key: const Key('scanner.permission-manual'),
          icon: 'edit',
          onPressed: () => _toStep(_Step.manual),
        ),
        _cancel(
          fa,
          faText: widget.draftLabel != null || _resolve
              ? 'بازگشت به پیش‌نویس'
              : 'لغو اسکن',
          enText: widget.draftLabel != null || _resolve
              ? 'Back to draft'
              : 'Cancel scan',
        ),
      ],
    ),
  ];

  List<Widget> _result(bool fa) {
    final p = _product;
    if (p == null) return const [];
    final app = context.app;
    final code = rs(p, 'sku').isNotEmpty ? rs(p, 'sku') : rs(p, 'barcode');
    return [
      KitSection(
        title: rs(p, 'name'),
        children: [
          KitRecord(
            title: tr(fa, 'کد کالا', 'Item code'),
            showChevron: false,
            trailing: Text(code.isEmpty ? '—' : code),
          ),
          if (!rb(p, 'is_service'))
            KitRecord(
              title: tr(fa, 'موجودی انبار', 'In stock'),
              showChevron: false,
              trailing: Text(
                '${formatQty(ri(p, 'stock_milli'), fa: fa)} ${rs(p, 'unit')}',
              ),
            ),
          KitRecord(
            title: tr(fa, 'قیمت واحد', 'Unit price'),
            showChevron: false,
            trailing: Text(
              formatMoney(ri(p, 'sale_price'), fa: fa, toman: app.toman),
            ),
          ),
          KitField(
            label: tr(fa, 'تعداد', 'Quantity'),
            fieldKey: const Key('scanner.result-qty'),
            controller: _qty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ltr: true,
          ),
          KitButton(
            tr(fa, 'افزودن به پیش‌نویس', 'Add to draft'),
            key: const Key('scanner.result-add'),
            primary: true,
            busy: _busy,
            onPressed: _busy ? null : () => _add(again: false),
          ),
          KitButton(
            tr(fa, 'افزودن و ادامه اسکن', 'Add and keep scanning'),
            key: const Key('scanner.result-add-continue'),
            onPressed: _busy ? null : () => _add(again: true),
          ),
          _cancel(fa),
        ],
      ),
    ];
  }

  List<Widget> _unknown(bool fa) => [
    KitSection(
      title: tr(fa, 'کالا پیدا نشد', 'Item not found'),
      children: [
        KitRecord(
          title: tr(fa, 'کد خوانده شده', 'Scanned code'),
          showChevron: false,
          trailing: Text(_code, textDirection: TextDirection.ltr),
        ),
        KitButton(
          tr(fa, 'انتخاب کالای موجود', 'Choose existing item'),
          key: const Key('scanner.unknown-pick'),
          icon: 'search',
          onPressed: _pickExisting,
        ),
        KitButton(
          tr(fa, 'تعریف کالای جدید', 'Define new item'),
          key: const Key('scanner.unknown-new'),
          icon: 'plus',
          onPressed: _defineNew,
        ),
        KitButton(
          tr(fa, 'اسکن دوباره', 'Scan again'),
          key: const Key('scanner.unknown-rescan'),
          icon: 'scan',
          onPressed: () => _toStep(_Step.camera),
        ),
        _cancel(fa),
      ],
    ),
  ];

  List<Widget> _ambiguous(bool fa) => [
    KitSection(
      title: tr(fa, 'کالای صحیح را انتخاب کنید', 'Choose the right item'),
      children: [
        for (final m in _matches)
          KitButton(
            [
              rs(m, 'name'),
              if (rs(m, 'sku').isNotEmpty) rs(m, 'sku'),
            ].join(' · '),
            key: Key('scanner.ambiguous.${ri(m, 'id')}'),
            onPressed: () => _showResult(ri(m, 'id')),
          ),
        _cancel(fa),
      ],
    ),
  ];
}

/// product-picker.html: search + one button per product.
class _ProductPickerPage extends StatefulWidget {
  const _ProductPickerPage();

  @override
  State<_ProductPickerPage> createState() => _ProductPickerPageState();
}

class _ProductPickerPageState extends State<_ProductPickerPage> {
  String _search = '';
  late Future<List<DbRow>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.app.repo.products();
  }

  void _reload(String v) {
    setState(() {
      _search = v;
      _future = context.app.repo.products(search: _search);
    });
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    return KitPage(
      title: tr(fa, 'انتخاب کالا', 'Choose item'),
      bottomNav: const DocumentsNavBar(),
      children: [
        KitField(
          label: tr(fa, 'جست‌وجو', 'Search'),
          fieldKey: const Key('picker.search'),
          onChanged: _reload,
        ),
        FutureBuilder<List<DbRow>>(
          future: _future,
          builder: (context, snap) {
            final rows = snap.data ?? const <DbRow>[];
            return KitSection(
              title: tr(fa, 'نتایج', 'Results'),
              children: [
                if (snap.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator())
                else if (rows.isEmpty)
                  const EmptyState(
                    faText: 'کالایی پیدا نشد.',
                    enText: 'No items found.',
                  ),
                for (final p in rows)
                  KitButton(
                    rb(p, 'is_service')
                        ? rs(p, 'name')
                        : '${rs(p, 'name')} · ${tr(fa, 'موجودی', 'stock')} ${formatQty(ri(p, 'stock_milli'), fa: fa)}',
                    key: Key('picker.product.${ri(p, 'id')}'),
                    onPressed: () => Navigator.of(context).pop(p),
                  ),
                KitButton(
                  tr(fa, 'انصراف', 'Cancel'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
