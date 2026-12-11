import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/format.dart';
import '../core/strings.dart';
import '../widgets/common.dart';
import '../widgets/kit_assets.dart';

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
Future<String?> scanCode(BuildContext context, {String? titleFa, String? titleEn}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScannerPage(titleFa: titleFa, titleEn: titleEn),
    ),
  );
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key, this.titleFa, this.titleEn});
  final String? titleFa;
  final String? titleEn;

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
  bool _handled = false;
  bool _manualMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_manualMode || _handled) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.start());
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
    super.dispose();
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
    Navigator.of(context).pop(code);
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

  Widget _manualEntry(bool fa) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('scanner.manual-input'),
            controller: _manual,
            autofocus: _manualMode,
            textDirection: TextDirection.ltr,
            maxLength: kMaxCodeLength,
            decoration: InputDecoration(
              labelText: tr(fa, 'ورود دستی کد', 'Enter code manually'),
              prefixIcon: const KitIcon('qr'),
            ),
            onSubmitted: _finish,
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('scanner.manual-submit'),
            onPressed: () => _finish(_manual.text),
            child: Text(tr(fa, 'تأیید کد', 'Use code')),
          ),
        ],
      ),
    );
  }

  Widget _cameraError(bool fa, MobileScannerException error) {
    final denied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const KitIcon('scan', size: 56),
          const SizedBox(height: 12),
          Text(
            denied
                ? tr(
                    fa,
                    'دسترسی دوربین داده نشده است. می‌توانید کد را دستی وارد کنید یا از تنظیمات اندروید اجازه دهید.',
                    'Camera permission was denied. Enter the code manually, or allow the camera in Android settings.',
                  )
                : tr(
                    fa,
                    'دوربین در دسترس نیست. کد را دستی وارد کنید.',
                    'Camera unavailable. Enter the code manually.',
                  ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fa = context.fa;
    final title = tr(
      fa,
      widget.titleFa ?? 'اسکن بارکد',
      widget.titleEn ?? 'Scan barcode',
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (!_manualMode)
            IconButton(
              key: const Key('scanner.torch'),
              tooltip: tr(fa, 'چراغ قوه', 'Torch'),
              icon: const KitIcon('flash'),
              onPressed: () => _controller.toggleTorch(),
            ),
          if (!_manualMode)
            IconButton(
              key: const Key('scanner.flip'),
              tooltip: tr(fa, 'تعویض دوربین', 'Switch camera'),
              icon: const KitIcon('return'),
              onPressed: () => _controller.switchCamera(),
            ),
        ],
      ),
      body: SafeArea(
        child: _manualMode
            ? SingleChildScrollView(child: _manualEntry(fa))
            : Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _controller,
                          onDetect: _onDetect,
                          errorBuilder: (context, error) =>
                              _cameraError(fa, error),
                        ),
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 260,
                              height: 160,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 3,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton.icon(
                      key: const Key('scanner.manual'),
                      onPressed: () {
                        unawaited(_controller.stop());
                        setState(() => _manualMode = true);
                      },
                      icon: const KitIcon('edit'),
                      label: Text(tr(fa, 'ورود دستی کد', 'Enter code manually')),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
