import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../app_version.dart';

const String _releasesApi =
    'https://api.github.com/repos/Pongki69/OmniDrop/releases/latest';
const String releasesPage = 'https://github.com/Pongki69/OmniDrop/releases';

class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.notes,
    required this.downloadUrl,
    required this.assetName,
    required this.assetSize,
  });

  final String version;
  final int build;
  final String notes;
  final Uri downloadUrl;
  final String assetName;
  final int assetSize;

  String get label => '$version (build $build)';
}

/// Checks GitHub Releases for a newer OmniDrop and installs it in place.
class UpdateService {
  static const _channel = MethodChannel('com.omnidrop/direct_radio');

  static bool get isSupported => Platform.isAndroid || Platform.isWindows;

  /// Returns the newer release for this platform, or null when up to date.
  Future<AppRelease?> checkForUpdate() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(_releasesApi));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'OmniDrop-Updater');
      final response = await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode == 404) return null; // No releases yet.
      if (response.statusCode != 200) {
        throw HttpException('GitHub returned ${response.statusCode}.');
      }
      final body = jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>;
      final parsed = parseTag(body['tag_name'] as String? ?? '');
      if (parsed == null || !isNewer(parsed.$1, parsed.$2)) return null;
      final assets = (body['assets'] as List? ?? const []).cast<Map<String, dynamic>>();
      // Windows prefers the installer; the portable zip is a fallback.
      final wanted = Platform.isAndroid
          ? const ['.apk']
          : const ['-setup.exe', '-windows.zip'];
      Map<String, dynamic>? asset;
      for (final suffix in wanted) {
        asset ??= assets.where((item) => (item['name'] as String? ?? '')
            .toLowerCase()
            .endsWith(suffix)).firstOrNull;
      }
      if (asset == null) return null;
      return AppRelease(
        version: parsed.$1,
        build: parsed.$2,
        notes: (body['body'] as String? ?? '').trim(),
        downloadUrl: Uri.parse(asset['browser_download_url'] as String),
        assetName: asset['name'] as String,
        assetSize: asset['size'] as int? ?? 0,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Parses `v1.2.3+4`, `1.2.3+4` or `v1.2.3` into (version, build).
  static (String, int)? parseTag(String tag) {
    final match = RegExp(r'^v?(\d+\.\d+\.\d+)(?:\+(\d+))?$').firstMatch(tag.trim());
    if (match == null) return null;
    return (match.group(1)!, int.tryParse(match.group(2) ?? '') ?? 0);
  }

  static bool isNewer(String version, int build,
      {String current = appVersion, int currentBuild = appBuild}) {
    final a = version.split('.').map(int.parse).toList();
    final b = current.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    return build > currentBuild;
  }

  /// Downloads the release asset, reporting progress from 0 to 1.
  Future<File> download(AppRelease release,
      {void Function(double progress)? onProgress}) async {
    final folder = Directory(
        '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}updates');
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    final target = File('${folder.path}${Platform.pathSeparator}${release.assetName}');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(release.downloadUrl);
      request.headers.set(HttpHeaders.userAgentHeader, 'OmniDrop-Updater');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('Download failed (${response.statusCode}).');
      }
      final total = response.contentLength > 0 ? response.contentLength : release.assetSize;
      final sink = target.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call((received / total).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.close();
      }
      if (release.assetSize > 0 && received != release.assetSize) {
        throw const HttpException('The update download was incomplete.');
      }
      return target;
    } finally {
      client.close(force: true);
    }
  }

  /// Hands the download to the platform. On Windows the app exits so the
  /// updater script can replace its files and relaunch it.
  /// Returns false on Android when the user must first allow installs.
  Future<bool> install(File file) async {
    if (Platform.isAndroid) {
      final status = await _channel.invokeMethod<String>('installUpdate', {'path': file.path});
      return status != 'permission';
    }
    if (Platform.isWindows) {
      await _installWindows(file);
      return true;
    }
    throw UnsupportedError('In-app updates are not available on this platform.');
  }

  Future<void> _installWindows(File download) async {
    if (download.path.toLowerCase().endsWith('.exe')) {
      // The installer closes OmniDrop, updates it in place and relaunches it.
      await Process.start(
          download.path,
          ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS'],
          mode: ProcessStartMode.detached);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      exit(0);
    }
    await _installWindowsZip(download);
  }

  Future<void> _installWindowsZip(File zip) async {
    final installDir = File(Platform.resolvedExecutable).parent.path;
    final exe = Platform.resolvedExecutable;
    final staging = '${zip.parent.path}\\staged';
    final script = File('${zip.parent.path}\\apply_update.cmd');
    // Waits for this process to exit, swaps in the new files, then relaunches.
    await script.writeAsString([
      '@echo off',
      'setlocal',
      'powershell -NoProfile -ExecutionPolicy Bypass -Command '
          '"Expand-Archive -LiteralPath \'${zip.path}\' -DestinationPath \'$staging\' -Force"',
      'if errorlevel 1 goto launch',
      ':wait',
      'tasklist /FI "PID eq $pid" 2>nul | find "$pid" >nul',
      'if not errorlevel 1 (timeout /t 1 /nobreak >nul & goto wait)',
      'robocopy "$staging" "$installDir" /E /R:5 /W:1 /NFL /NDL /NJH /NJS >nul',
      ':launch',
      'start "" "$exe"',
      'endlocal',
    ].join('\r\n'));
    await Process.start('cmd.exe', ['/c', script.path],
        mode: ProcessStartMode.detached, runInShell: false);
    // Give the script a moment to start before the app exits.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    exit(0);
  }
}
