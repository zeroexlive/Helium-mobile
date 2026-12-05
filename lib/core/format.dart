/// Money is int64 minor units (IRR). Quantities are int64 milli-units.
/// No double is ever used for money.
library;

const _faDigits = '۰۱۲۳۴۵۶۷۸۹';
const _arDigits = '٠١٢٣٤٥٦٧٨٩';

/// Normalize Persian/Arabic digits and letters for parsing/lookup only.
String normalizeDigits(String input) {
  final b = StringBuffer();
  for (final ch in input.split('')) {
    final fa = _faDigits.indexOf(ch);
    final ar = _arDigits.indexOf(ch);
    if (fa >= 0) {
      b.write(fa);
    } else if (ar >= 0) {
      b.write(ar);
    } else if (ch == 'ي') {
      b.write('ی');
    } else if (ch == 'ك') {
      b.write('ک');
    } else if (ch == '٬' || ch == ',' || ch == ' ' || ch == '‌') {
      continue;
    } else {
      b.write(ch);
    }
  }
  return b.toString().trim();
}

String normalizeForSearch(String input) =>
    normalizeDigits(input).toLowerCase().replaceAll('‌', ' ');

/// Parse a money amount typed by the user (in display unit when
/// [toman] is true: 1 toman = 10 IRR) into minor units. Returns null
/// on invalid input. Exact: non-divisible values are never rounded.
int? parseMoney(String input, {bool toman = true}) {
  final s = normalizeDigits(input);
  if (s.isEmpty) return null;
  final neg = s.startsWith('-');
  final body = neg ? s.substring(1) : s;
  if (!RegExp(r'^\d+$').hasMatch(body)) return null;
  final v = int.tryParse(body);
  if (v == null) return null;
  final minor = toman ? v * 10 : v;
  return neg ? -minor : minor;
}

/// Parse a quantity into milli-units (up to 3 decimal places).
int? parseQty(String input) {
  final s = normalizeDigits(input).replaceAll('٫', '.');
  if (s.isEmpty) return null;
  final m = RegExp(r'^(-?)(\d+)(?:\.(\d{1,3}))?$').firstMatch(s);
  if (m == null) return null;
  final whole = int.parse(m.group(2)!);
  final frac = (m.group(3) ?? '').padRight(3, '0');
  final milli = whole * 1000 + (frac.isEmpty ? 0 : int.parse(frac));
  return m.group(1) == '-' ? -milli : milli;
}

String groupThousands(int v) {
  final neg = v < 0;
  var s = v.abs().toString();
  final out = StringBuffer();
  while (s.length > 3) {
    out.write(',${s.substring(s.length - 3)}');
    s = s.substring(0, s.length - 3);
  }
  return '${neg ? '-' : ''}$s$out';
}

String toFaDigits(String s) => s.split('').map((c) {
  final d = int.tryParse(c);
  return d == null ? (c == ',' ? '٬' : c) : _faDigits[d];
}).join();

/// Format minor units for display. Toman display divides by 10 only
/// when exact; otherwise the exact IRR value is shown with its unit
/// so nothing is silently rounded.
String formatMoney(int minor, {bool fa = true, bool toman = true}) {
  if (toman && minor % 10 == 0) {
    final s = groupThousands(minor ~/ 10);
    return fa ? '${toFaDigits(s)} تومان' : '$s Toman';
  }
  final s = groupThousands(minor);
  return fa ? '${toFaDigits(s)} ریال' : '$s IRR';
}

String formatQty(int milli, {bool fa = true}) {
  final neg = milli < 0;
  final a = milli.abs();
  final whole = a ~/ 1000;
  final frac = a % 1000;
  var s = groupThousands(whole);
  if (frac != 0) {
    var f = frac.toString().padLeft(3, '0');
    while (f.endsWith('0')) {
      f = f.substring(0, f.length - 1);
    }
    s = '$s.$f';
  }
  if (neg) s = '-$s';
  return fa ? toFaDigits(s) : s;
}

String formatInt(int v, {bool fa = true}) {
  final s = groupThousands(v);
  return fa ? toFaDigits(s) : s;
}

/// Checked multiplication for qty(milli) * unitPrice -> minor units,
/// rounded half-up, using BigInt intermediates.
int qtyTimesPrice(int qtyMilli, int unitPrice) {
  final prod = BigInt.from(qtyMilli) * BigInt.from(unitPrice);
  final neg = prod.isNegative;
  final a = prod.abs();
  var q = a ~/ BigInt.from(1000);
  final r = a % BigInt.from(1000);
  if (r * BigInt.two >= BigInt.from(1000)) q += BigInt.one;
  final v = q.toInt();
  return neg ? -v : v;
}

/// round(a * b / c) with BigInt intermediates, half-up. c > 0.
int mulDivRound(int a, int b, int c) {
  final prod = BigInt.from(a) * BigInt.from(b);
  final neg = prod.isNegative;
  final abs = prod.abs();
  final den = BigInt.from(c);
  var q = abs ~/ den;
  final r = abs % den;
  if (r * BigInt.two >= den) q += BigInt.one;
  final v = q.toInt();
  return neg ? -v : v;
}

// --- Jalali display (storage stays canonical Gregorian) ---

/// Gregorian -> Jalali conversion (standard arithmetic algorithm).
({int y, int m, int d}) gregorianToJalali(int gy, int gm, int gd) {
  final gDm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  var jy = gy <= 1600 ? 0 : 979;
  var y = gy <= 1600 ? gy - 621 : gy - 1600;
  final gy2 = gm > 2 ? y + 1 : y;
  var days =
      (365 * y) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) -
      80 +
      gd +
      gDm[gm - 1];
  jy += 33 * (days ~/ 12053);
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final jm = days < 186 ? 1 + days ~/ 31 : 7 + (days - 186) ~/ 30;
  final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
  return (y: jy, m: jm, d: jd);
}

String formatDate(String iso, {bool fa = true, bool jalali = true}) {
  if (iso.length < 10) return iso;
  final gy = int.tryParse(iso.substring(0, 4));
  final gm = int.tryParse(iso.substring(5, 7));
  final gd = int.tryParse(iso.substring(8, 10));
  if (gy == null || gm == null || gd == null) return iso;
  if (!jalali) {
    final s =
        '$gy-${gm.toString().padLeft(2, '0')}-${gd.toString().padLeft(2, '0')}';
    return fa ? toFaDigits(s) : s;
  }
  final j = gregorianToJalali(gy, gm, gd);
  final s =
      '${j.y}/${j.m.toString().padLeft(2, '0')}/${j.d.toString().padLeft(2, '0')}';
  return fa ? toFaDigits(s) : s;
}

String todayIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

bool isValidIsoDate(String s) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return false;
  final d = DateTime.tryParse(s);
  if (d == null) return false;
  return d.year.toString().padLeft(4, '0') == s.substring(0, 4) &&
      d.month.toString().padLeft(2, '0') == s.substring(5, 7) &&
      d.day.toString().padLeft(2, '0') == s.substring(8, 10);
}
