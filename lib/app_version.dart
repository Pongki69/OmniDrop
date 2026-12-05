/// Keep in sync with `version:` in pubspec.yaml (test/app_version_test.dart
/// fails the build if they drift). Release tags use `v<version>+<build>`.
const String appVersion = '0.2.2';
const int appBuild = 4;
const String appVersionLabel = '$appVersion (build $appBuild)';
