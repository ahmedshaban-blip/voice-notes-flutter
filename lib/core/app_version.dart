/// The one place the app reads its own version from.
///
/// It is a constant because the app has no plugin for reading the package
/// metadata, and `test/app_version_test.dart` fails the build if it ever drifts
/// from `version:` in pubspec.yaml.
const String appVersion = '2.4.0';
