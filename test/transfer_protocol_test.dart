import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_drop/services/platform_storage_service.dart';
import 'package:omni_drop/services/trusted_transfer_protocol.dart';

void main() {
  late Directory temp;
  setUp(() async => temp = await Directory.systemTemp.createTemp('omnidrop_test'));
  tearDown(() async => temp.delete(recursive: true));

  Future<File> randomFile(String name, int size) async {
    final random = Random(size);
    final data = Uint8List(size);
    for (var i = 0; i < size; i++) {
      data[i] = random.nextInt(256);
    }
    final file = File('${temp.path}${Platform.pathSeparator}src_$name');
    await file.writeAsBytes(data);
    return file;
  }

  Future<Duration> transfer(List<File> files, Directory destination,
      {Future<int?> Function(Directory folder)? freeBytes,
      void Function(IncomingTransferOffer, int, int)? onInsufficientStorage}) async {
    final secret = List<int>.generate(32, (i) => i);
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final served = Completer<void>();
    server.listen((socket) async {
      final reader = TransferSocketReader(socket);
      try {
        final request = await reader.readJsonLine();
        await TrustedTransferProtocol.serve(
          socket: socket,
          reader: reader,
          request: request,
          secretFor: (_) async => secret,
          acceptOffer: (_) async => true,
          destination: () async => destination,
          freeBytes: freeBytes,
          onInsufficientStorage: onInsufficientStorage,
        );
        served.complete();
      } catch (error, stack) {
        served.completeError(error, stack);
      } finally {
        await reader.close();
        socket.destroy();
      }
    });
    final watch = Stopwatch()..start();
    final socket = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    try {
      await TrustedTransferProtocol.send(
        socket: socket,
        localDeviceId: 'a' * 32,
        localName: 'test',
        transferId: 'transfer-${files.length}-${DateTime.now().microsecondsSinceEpoch}',
        secret: secret,
        files: files,
      );
      await served.future;
    } finally {
      socket.destroy();
      await server.close();
    }
    return watch.elapsed;
  }

  test('files arrive byte-for-byte', () async {
    final files = [
      await randomFile('a.bin', 3 * 1024 * 1024 + 517),
      await randomFile('empty.txt', 0),
      await randomFile('small.txt', 11),
      await randomFile('exact.bin', 2 * 1024 * 1024),
    ];
    final destination = Directory('${temp.path}${Platform.pathSeparator}out');
    await transfer(files, destination);
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      final received = File('${destination.path}${Platform.pathSeparator}$name');
      expect(await received.readAsBytes(), await file.readAsBytes(), reason: name);
    }
  });

  test('throughput over loopback', () async {
    final file = await randomFile('big.bin', 96 * 1024 * 1024);
    final destination = Directory('${temp.path}${Platform.pathSeparator}big');
    final elapsed = await transfer([file], destination);
    // ignore: avoid_print
    print('96 MiB in ${elapsed.inMilliseconds} ms = '
        '${(96 / (elapsed.inMicroseconds / 1e6)).toStringAsFixed(0)} MB/s');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('refuses up front when the receiver lacks storage', () async {
    final file = await randomFile('too_big.bin', 3 * 1024 * 1024);
    final destination = Directory('${temp.path}${Platform.pathSeparator}full');
    int? warnedRequired;
    await expectLater(
      transfer([file], destination,
          freeBytes: (_) async => 10 * 1024 * 1024,
          onInsufficientStorage: (_, required, available) =>
              warnedRequired = required),
      throwsA(isA<InsufficientStorageException>()
          .having((e) => e.availableBytes, 'available', 10 * 1024 * 1024)
          .having((e) => e.requiredBytes, 'required',
              greaterThan(3 * 1024 * 1024))),
    );
    expect(warnedRequired, isNotNull);
    expect(await destination.exists(), isFalse, reason: 'nothing written');
  });

  test('accepts when storage is sufficient', () async {
    final file = await randomFile('fits.bin', 1024 * 1024 + 5);
    final destination = Directory('${temp.path}${Platform.pathSeparator}roomy');
    await transfer([file], destination,
        freeBytes: (_) async => 10 * 1024 * 1024 * 1024);
    final received = File(
        '${destination.path}${Platform.pathSeparator}${file.uri.pathSegments.last}');
    expect(await received.readAsBytes(), await file.readAsBytes());
  });

  test('reads real free space on this machine', () async {
    final free = await PlatformStorageService()
        .availableBytes(Directory('${temp.path}${Platform.pathSeparator}missing'));
    if (Platform.isWindows) expect(free, greaterThan(0));
  });
}
