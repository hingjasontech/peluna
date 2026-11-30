import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// PBKDF2-HMAC-SHA256 work factor.
///
/// High enough that guessing a PIN offline is slow, low enough that unlocking
/// stays responsive on a phone.
const int credentialIterations = 120000;

const String _scheme = 'pbkdf2-sha256';
const int _saltLength = 16;
const int _keyLength = 32;
const int _maxIterations = 2000000;

/// Turns a PIN or password into a salted PBKDF2 hash for storage.
abstract class CredentialHasher {
  Future<String> hash(String credential);

  Future<bool> verify(String credential, String encoded);
}

/// The real hasher. The expensive derivation runs on a background isolate so
/// the unlock screen keeps animating.
class Pbkdf2CredentialHasher implements CredentialHasher {
  const Pbkdf2CredentialHasher();

  @override
  Future<String> hash(String credential) => compute(_hashJob, credential);

  @override
  Future<bool> verify(String credential, String encoded) async {
    final parsed = _ParsedSecret.tryParse(encoded);
    if (parsed == null) return false;

    final actual = await compute(_deriveJob, <Object>[
      credential,
      parsed.salt,
      parsed.iterations,
      parsed.hash.length,
    ]);

    return _constantTimeEquals(actual, parsed.hash);
  }
}

String _hashJob(String credential) {
  final salt = Uint8List.fromList(
    List<int>.generate(_saltLength, (_) => Random.secure().nextInt(256)),
  );
  final hash = _derive(
    credential: credential,
    salt: salt,
    iterations: credentialIterations,
    length: _keyLength,
  );

  return '$_scheme\$$credentialIterations\$${base64Encode(salt)}\$${base64Encode(hash)}';
}

Uint8List _deriveJob(List<Object> job) {
  return _derive(
    credential: job[0] as String,
    salt: job[1] as Uint8List,
    iterations: job[2] as int,
    length: job[3] as int,
  );
}

Uint8List _derive({
  required String credential,
  required Uint8List salt,
  required int iterations,
  required int length,
}) {
  const digestLength = 32;
  final hmac = Hmac(sha256, utf8.encode(credential));
  final blocks = (length / digestLength).ceil();
  final output = Uint8List(blocks * digestLength);

  for (var block = 1; block <= blocks; block++) {
    final blockIndex = Uint8List(4)..buffer.asByteData().setUint32(0, block);
    var u = Uint8List.fromList(
      hmac.convert(<int>[...salt, ...blockIndex]).bytes,
    );
    final accumulator = Uint8List.fromList(u);

    for (var round = 1; round < iterations; round++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var index = 0; index < accumulator.length; index++) {
        accumulator[index] ^= u[index];
      }
    }

    output.setRange(
      (block - 1) * digestLength,
      block * digestLength,
      accumulator,
    );
  }

  return Uint8List.sublistView(output, 0, length);
}

bool _constantTimeEquals(List<int> first, List<int> second) {
  if (first.length != second.length) return false;

  var difference = 0;
  for (var index = 0; index < first.length; index++) {
    difference |= first[index] ^ second[index];
  }
  return difference == 0;
}

class _ParsedSecret {
  const _ParsedSecret({
    required this.iterations,
    required this.salt,
    required this.hash,
  });

  final int iterations;
  final Uint8List salt;
  final Uint8List hash;

  static _ParsedSecret? tryParse(String encoded) {
    final parts = encoded.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) return null;

    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations <= 0 || iterations > _maxIterations) {
      return null;
    }

    try {
      final salt = base64Decode(parts[2]);
      final hash = base64Decode(parts[3]);
      if (salt.isEmpty || hash.isEmpty) return null;
      return _ParsedSecret(iterations: iterations, salt: salt, hash: hash);
    } on FormatException {
      return null;
    }
  }
}
