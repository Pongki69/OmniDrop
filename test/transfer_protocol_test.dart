import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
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

  Future<Duration> transfer(List<File> files, Directory destination) async {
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
}
