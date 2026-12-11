import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/core/app_version.dart';

/// The splash and the settings sheet print the version from a constant. This
/// keeps that constant honest: it must be the version in pubspec.yaml, which
/// is what the APK is stamped with and what the release is tagged.
void main() {
  test('the app version matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final line = pubspec
        .split('\n')
        .firstWhere((l) => l.trimLeft().startsWith('version:'));
    final declared = line.split(':')[1].trim().split('+').first;
    expect(appVersion, declared);
  });
}
