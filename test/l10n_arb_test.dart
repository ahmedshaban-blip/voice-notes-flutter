import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The two languages are written by hand, one file each. These checks keep
/// them from drifting apart: a key that only one of them has is a screen with
/// a blank line in it, and a placeholder that only one of them has is a crash
/// the moment that screen is opened in that language.
void main() {
  final en = jsonDecode(
    File('lib/core/localization/app_en.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final ar = jsonDecode(
    File('lib/core/localization/app_ar.arb').readAsStringSync(),
  ) as Map<String, dynamic>;

  List<String> messages(Map<String, dynamic> file) =>
      file.keys.where((String key) => !key.startsWith('@')).toList()..sort();

  Set<String> placeholders(String message) =>
      RegExp(r'\{(\w+)\s*[,}]')
          .allMatches(message)
          .map((Match match) => match.group(1)!)
          .toSet();

  test('both languages carry the same keys', () {
    expect(messages(ar), messages(en));
    expect(messages(en).length, greaterThan(150));
  });

  test('no message is empty', () {
    for (final key in messages(en)) {
      expect((en[key] as String).trim(), isNotEmpty, reason: 'en $key');
      expect((ar[key] as String).trim(), isNotEmpty, reason: 'ar $key');
    }
  });

  test('a message and its translation use the same placeholders', () {
    for (final key in messages(en)) {
      expect(
        placeholders(ar[key] as String),
        placeholders(en[key] as String),
        reason: key,
      );
    }
  });

  test('every placeholder is declared in the template', () {
    for (final key in messages(en)) {
      final declared = <String>{
        if (en['@$key'] is Map)
          ...(((en['@$key'] as Map)['placeholders'] as Map?)?.keys
                  .cast<String>() ??
              const <String>[]),
      };
      expect(placeholders(en[key] as String), declared, reason: key);
    }
  });

  test('the Arabic file says it is Arabic and the English one English', () {
    expect(en['@@locale'], 'en');
    expect(ar['@@locale'], 'ar');
  });

  test('the generated class carries every key', () {
    final generated = File(
      'lib/core/localization/generated/app_localizations.dart',
    ).readAsStringSync();
    for (final key in messages(en)) {
      expect(generated.contains(key), isTrue, reason: key);
    }
  });
}
