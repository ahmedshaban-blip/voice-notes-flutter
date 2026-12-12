import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The dependency rules, checked as a test so they cannot rot back.
///
/// Each rule here is one the migration had to repair by hand; a failing test is
/// cheaper than finding the import again in six months.
void main() {
  final libFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  List<String> importsOf(File file) => file
      .readAsLinesSync()
      .where((line) => line.startsWith('import ') || line.startsWith('export '))
      .toList();

  /// The feature a path belongs to, or null when it is not under features/.
  String? featureOf(String path) {
    final match = RegExp(r'lib/features/([^/]+)/').firstMatch(path);
    return match?.group(1);
  }

  test('domain imports neither Flutter nor another layer', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      final path = file.path.replaceAll(r'\', '/');
      if (!RegExp(r'lib/features/[^/]+/domain/').hasMatch(path)) continue;
      for (final line in importsOf(file)) {
        final forbidden = line.contains('package:flutter/') ||
            line.contains('package:material_ui/') ||
            line.contains('package:cupertino_ui/') ||
            line.contains('package:flutter_bloc/') ||
            line.contains('/data/') ||
            line.contains('/presentation/') ||
            line.contains('generated/app_localizations');
        if (forbidden) offenders.add('$path -> $line');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  /// Cross-feature imports, as a ratchet. The count went 58 -> 59 when the
  /// notes list's visible-notes rule moved into a use case: it needs the
  /// collection view type, which still lives in the collections feature. The
  /// proper contract lands in Phase 5 with the cubit split.
  ///
  /// The audit found 58 import sites where one feature reaches into another's
  /// domain or presentation: notes owns collections, recordings and settings
  /// today, and backup packs notes and recordings. Phase 3 replaces them with
  /// contracts and moves the composition into the app layer. The number may
  /// only go down; a new one fails this test.
  const crossFeatureCeiling = 59;

  test('no new feature imports another feature', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      final path = file.path.replaceAll(r'\', '/');
      final owner = featureOf(path);
      if (owner == null) continue;
      for (final line in importsOf(file)) {
        final target = RegExp(r'features/([^/]+)/').firstMatch(line)?.group(1);
        if (target == null || target == owner) continue;
        offenders.add('$path ($owner) -> $target');
      }
    }
    expect(
      offenders.length,
      lessThanOrEqualTo(crossFeatureCeiling),
      reason: offenders.join('\n'),
    );
  });

  test('core and theme import no feature', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      final path = file.path.replaceAll(r'\', '/');
      final inCore = path.startsWith('lib/core/') || path.startsWith('lib/theme/');
      if (!inCore) continue;
      for (final line in importsOf(file)) {
        if (line.contains('/features/')) offenders.add('$path -> $line');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('no colour is written outside the palette', () {
    final offenders = <String>[];
    for (final file in libFiles) {
      final path = file.path.replaceAll(r'\', '/');
      if (path.startsWith('lib/theme/')) continue;
      final source = file.readAsStringSync();
      if (RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)').hasMatch(source)) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
