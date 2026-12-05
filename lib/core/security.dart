import 'dart:convert';
import 'dart:math';

import 'package:hashlib/hashlib.dart';

/// Password / recovery-key verifiers: Argon2id via the maintained
/// `hashlib` package (no hand-rolled cryptography). Parameters mirror
/// the desktop edition: 16 MiB memory, 2 passes, 1 lane. The encoded
/// PHC string carries its own salt and parameters; plaintext secrets
/// are never stored or logged.
const _profile = Argon2Security('helium', m: 16 * 1024, p: 1, t: 2);

final _rng = Random.secure();

List<int> _randomBytes(int n) => List.generate(n, (_) => _rng.nextInt(256));

String hashSecret(String secret) {
  final digest = argon2id(
    utf8.encode(secret),
    _randomBytes(16),
    hashLength: 32,
    security: _profile,
  );
  return digest.encoded();
}

bool verifySecret(String secret, String verifier) {
  if (verifier.isEmpty) return false;
  try {
    return argon2Verify(verifier, utf8.encode(secret));
  } catch (_) {
    return false;
  }
}

/// 160-bit recovery key, grouped for transcription. Shown once;
/// only its Argon2id verifier is stored.
String generateRecoveryKey() {
  final bytes = _randomBytes(20);
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  final b = StringBuffer();
  var bits = 0;
  var acc = 0;
  for (final byte in bytes) {
    acc = (acc << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      b.write(alphabet[(acc >> bits) & 31]);
    }
  }
  final raw = b.toString();
  final groups = <String>[];
  for (var i = 0; i < raw.length; i += 4) {
    groups.add(raw.substring(i, i + 4 > raw.length ? raw.length : i + 4));
  }
  return groups.join('-');
}

String normalizeRecoveryKey(String input) =>
    input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
