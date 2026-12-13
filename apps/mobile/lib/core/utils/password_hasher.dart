import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

/// A stored password: PBKDF2-HMAC-SHA256 output plus its parameters.
@immutable
class PasswordHash {
  const new({required this.hash, required this.salt, required this.iterations});

  /// Hex-encoded derived key (32 bytes).
  final String hash;

  /// Hex-encoded random salt (16 bytes).
  final String salt;
  final int iterations;
}

/// Salted, slow password hashing for local accounts.
///
/// PBKDF2 is built on `package:crypto`'s HMAC so no native crypto library is
/// needed. Work runs in a background isolate so the UI does not freeze.
class PasswordHasher {
  const new({this.iterations = defaultIterations, this.useIsolate = true});

  /// About a quarter of a second on a mid-range phone (see DECISIONS.md).
  static const defaultIterations = 100000;

  final int iterations;

  /// Tests switch this off: isolates need real async, widget tests fake it.
  final bool useIsolate;

  Future<PasswordHash> hash(String password) async {
    final salt = _randomBytes(16);
    final key = await _derive(password, salt, iterations);
    return PasswordHash(
      hash: _hex(key),
      salt: _hex(salt),
      iterations: iterations,
    );
  }

  /// Re-derives with the stored salt and iteration count, then compares in
  /// constant time.
  Future<bool> verify(String password, PasswordHash stored) async {
    final key = await _derive(password, _unhex(stored.salt), stored.iterations);
    return constantTimeEquals(key, _unhex(stored.hash));
  }

  Future<Uint8List> _derive(String password, List<int> salt, int rounds) {
    if (!useIsolate) {
      return Future.syncValue(pbkdf2Sha256(password, salt, rounds, 32));
    }
    return Isolate.run(() => pbkdf2Sha256(password, salt, rounds, 32));
  }
}

/// PBKDF2 (RFC 8018 §5.2) with HMAC-SHA256 as the PRF.
@visibleForTesting
Uint8List pbkdf2Sha256(
  String password,
  List<int> salt,
  int iterations,
  int keyLength,
) {
  if (iterations < 1) throw ArgumentError.value(iterations, 'iterations');
  final mac = Hmac(sha256, utf8.encode(password));
  const hLen = 32;
  final blocks = (keyLength + hLen - 1) ~/ hLen;
  final out = Uint8List(blocks * hLen);
  for (var i = 1; i <= blocks; i++) {
    // U1 = PRF(P, S || INT_32_BE(i))
    final first = Uint8List(salt.length + 4)
      ..setAll(0, salt)
      ..[salt.length] = (i >> 24) & 0xff
      ..[salt.length + 1] = (i >> 16) & 0xff
      ..[salt.length + 2] = (i >> 8) & 0xff
      ..[salt.length + 3] = i & 0xff;
    var u = mac.convert(first).bytes;
    final t = Uint8List.fromList(u);
    for (var j = 1; j < iterations; j++) {
      u = mac.convert(u).bytes;
      for (var k = 0; k < hLen; k++) {
        t[k] ^= u[k];
      }
    }
    out.setAll((i - 1) * hLen, t);
  }
  return Uint8List.sublistView(out, 0, keyLength);
}

/// Compares every byte so timing does not reveal where they differ.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

final _random = Random.secure();

Uint8List _randomBytes(int n) =>
    Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List _unhex(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);
