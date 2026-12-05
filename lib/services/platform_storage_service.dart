import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const _nativeChannel = MethodChannel('com.omnidrop/direct_radio');

class PlatformStorageService {
  Future<Directory> defaultDownloadFolder() async {
    if (Platform.isAndroid || Platform.isWindows) {
      try {
        final path = await _nativeChannel.invokeMethod<String>('getDefaultDownloadFolder');
        if (path != null && path.isNotEmpty) return Directory(path);
      } on MissingPluginException {
        // Use the platform-safe app folder if the native bridge is unavailable.
      } on PlatformException {
        // Fall through to a writable application folder.
      }
    }
    final downloads = await getDownloadsDirectory();
    final folder = Directory('${(downloads ?? await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}OmniDrop');
    await folder.create(recursive: true);
    return folder;
  }

  Future<String> publishReceivedFile(File source, String fileName) async {
    if (!Platform.isAndroid) return source.path;
    return await _nativeChannel.invokeMethod<String>('publishReceivedFile', {
          'sourcePath': source.path,
          'fileName': fileName,
        }) ?? source.path;
  }

  /// Free bytes available to this app on the volume holding [directory], or
  /// null if the platform cannot tell.
  Future<int?> availableBytes(Directory directory) async {
    // Query the nearest folder that exists; the destination may not yet.
    var probe = directory.absolute;
    while (!await probe.exists()) {
      final parent = probe.parent;
      if (parent.path == probe.path) return null;
      probe = parent;
    }
    try {
      if (Platform.isAndroid) {
        return await _nativeChannel
            .invokeMethod<int>('getFreeBytes', {'path': probe.path});
      }
      if (Platform.isWindows) return _windowsFreeBytes(probe.path);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
    return null;
  }

  static int? _windowsFreeBytes(String path) {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final getFreeSpace = kernel32.lookupFunction<
        Int32 Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>),
        int Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>,
            Pointer<Uint64>)>('GetDiskFreeSpaceExW');
    final nativePath = path.toNativeUtf16();
    final available = calloc<Uint64>();
    try {
      return getFreeSpace(nativePath, available, nullptr, nullptr) == 0
          ? null
          : available.value;
    } finally {
      calloc.free(nativePath);
      calloc.free(available);
    }
  }

  Future<bool> publishedFileExists(String path) async {
    if (!Platform.isAndroid || !path.startsWith('content://')) {
      return File(path).exists();
    }
    return await _nativeChannel.invokeMethod<bool>('publishedFileExists', {'uri': path}) ?? false;
  }
}
