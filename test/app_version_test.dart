import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_drop/app_version.dart';
import 'package:omni_drop/services/update_service.dart';

void main() {
  test('app_version.dart matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((line) => line.startsWith('version:'));
    expect(line.trim(), 'version: $appVersion+$appBuild');
  });

  test('release tags compare correctly', () {
    expect(UpdateService.parseTag('v1.2.3+4'), ('1.2.3', 4));
    expect(UpdateService.parseTag('1.2.3'), ('1.2.3', 0));
    expect(UpdateService.parseTag('latest'), isNull);
    expect(UpdateService.isNewer('0.2.0', 3, current: '0.2.0', currentBuild: 2), isTrue);
    expect(UpdateService.isNewer('0.2.0', 2, current: '0.2.0', currentBuild: 2), isFalse);
    expect(UpdateService.isNewer('0.10.0', 1, current: '0.9.9', currentBuild: 50), isTrue);
    expect(UpdateService.isNewer('0.1.9', 99, current: '0.2.0', currentBuild: 2), isFalse);
  });
}
