import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// RFC 4180 CSV encoding. Cells that start with a formula trigger
/// (= + - @) are prefixed with an apostrophe so spreadsheet apps never
/// execute exported text as a formula.
String encodeCsv(List<List<Object?>> rows) {
  String cell(Object? v) {
    var s = v?.toString() ?? '';
    if (s.isNotEmpty && '=+-@'.contains(s[0]) && double.tryParse(s) == null) {
      s = "'$s";
    }
    if (s.contains(',') ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r')) {
      s = '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  return rows.map((r) => r.map(cell).join(',')).join('\r\n');
}

/// UTF-8 with BOM so Excel opens Persian text correctly.
Uint8List csvBytes(List<List<Object?>> rows) =>
    Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(encodeCsv(rows))]);

/// Sanitize a file name: keep letters (any script), digits, dash,
/// underscore and dot; collapse everything else to '-'.
String sanitizeFileName(String name) {
  final s = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001F]'), '-')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'-+'), '-');
  final trimmed = s.length > 80 ? s.substring(0, 80) : s;
  return trimmed.isEmpty ? 'helium' : trimmed;
}

/// Writes bytes to a temporary scoped file and opens the Android share
/// sheet. Temporary exports from earlier shares are cleaned first.
Future<void> shareBytes(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
}) async {
  final tmp = await getTemporaryDirectory();
  final dir = Directory(p.join(tmp.path, 'exports'));
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
  await dir.create(recursive: true);
  final file = File(p.join(dir.path, sanitizeFileName(fileName)));
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: fileName,
    ),
  );
}
