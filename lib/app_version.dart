/// Keep in sync with `version:` in pubspec.yaml (test/app_version_test.dart
/// fails the build if they drift). Release tags use `v<version>+<build>`.
const String appVersion = '0.2.1';
const int appBuild = 3;
const String appVersionLabel = '$appVersion (build $appBuild)';
