import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_drop/services/chunk_cipher.dart';

void main() {
  final random = Random(7);
  Uint8List bytes(int n) =>
      Uint8List.fromList(List<int>.generate(n, (_) => random.nextInt(256)));

  test('chunk cipher is wire compatible with package:cryptography AES-GCM',
      () async {
    final key = bytes(32);
    final cipher = await ChunkCipher.create(key);
    final reference = DartAesGcm.with256bits();
    for (final size in [0, 1, 15, 16, 17, 4096, 1024 * 1024, 1024 * 1024 - 3]) {
      final clear = bytes(size);
      final nonce = bytes(12);
      final aad = Uint8List.fromList('3:${size * 2}'.codeUnits);
      final sealed = await cipher.seal(clear, nonce, aad);
      final box = await reference.encrypt(clear,
          secretKey: SecretKey(key), nonce: nonce, aad: aad);
      expect(sealed, [...box.cipherText, ...box.mac.bytes], reason: 'size $size');
      expect(await cipher.open(sealed, nonce, aad), clear);
      if (size > 0) {
        final tampered = Uint8List.fromList(sealed)..[0] ^= 1;
        await expectLater(cipher.open(tampered, nonce, aad),
            throwsA(isA<SecretBoxAuthenticationError>()));
      }
      await expectLater(
          cipher.open(sealed, nonce, Uint8List.fromList('x'.codeUnits)),
          throwsA(isA<SecretBoxAuthenticationError>()));
    }
    cipher.dispose();
  });

  test('chunk cipher throughput', () async {
    final cipher = await ChunkCipher.create(bytes(32));
    final chunk = bytes(1024 * 1024);
    final nonce = bytes(12);
    final aad = Uint8List(4);
    final watch = Stopwatch()..start();
    for (var i = 0; i < 64; i++) {
      await cipher.open(await cipher.seal(chunk, nonce, aad), nonce, aad);
    }
    final mbps = 64 / (watch.elapsedMicroseconds / 1e6);
    // ignore: avoid_print
    print('${Platform.operatingSystem} seal+open: ${mbps.toStringAsFixed(0)} MB/s');
    cipher.dispose();
  });
}
