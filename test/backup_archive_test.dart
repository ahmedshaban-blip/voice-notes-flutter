import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_archive.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';
import 'package:voicenotesflutter/core/utils/bytes.dart';

/// The archive is written by hand, byte by byte. These tests read back what it
/// wrote, and feed it the damaged and compressed shapes it has to survive.
void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('vn-archive');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('a written archive reads back every entry', () async {
    final file = File('${root.path}/a.zip');
    final writer = await BackupArchiveWriter.open(file);
    await writer.addBytes('manifest.json', utf8.encode('{"notes":[]}'));
    final clip = File('${root.path}/clip.m4a')
      ..writeAsBytesSync(<int>[1, 2, 3, 4, 5]);
    await writer.addFile('audio/clip.m4a', clip);
    expect(writer.entryCount, 2);
    expect(writer.length, greaterThan(0));
    await writer.close();

    final archive = await BackupArchive.open(file);
    try {
      expect(
        archive.names,
        containsAll(<String>['manifest.json', 'audio/clip.m4a']),
      );
      expect(archive.has('audio/clip.m4a'), isTrue);
      expect(archive.has('nope'), isFalse);
      expect(archive.sizeOf('audio/clip.m4a'), 5);
      expect(
        utf8.decode(await archive.readBytes('manifest.json')),
        '{"notes":[]}',
      );
      expect(await archive.readBytes('audio/clip.m4a'), <int>[1, 2, 3, 4, 5]);

      final out = File('${root.path}/out.m4a');
      await archive.extractTo('audio/clip.m4a', out);
      expect(out.readAsBytesSync(), <int>[1, 2, 3, 4, 5]);
    } finally {
      await archive.close();
    }
  });

  test('an entry that is not in the archive is a FormatException', () async {
    final file = File('${root.path}/b.zip');
    final writer = await BackupArchiveWriter.open(file);
    await writer.addBytes('one', <int>[1]);
    await writer.close();
    final archive = await BackupArchive.open(file);
    try {
      await expectLater(archive.readBytes('two'), throwsFormatException);
      await expectLater(
        archive.extractTo('two', File('${root.path}/x')),
        throwsFormatException,
      );
    } finally {
      await archive.close();
    }
  });

  test('a nameless entry and a closed writer are refused', () async {
    final file = File('${root.path}/c.zip');
    final writer = await BackupArchiveWriter.open(file);
    expect(() => writer.addBytes('', <int>[1]), throwsArgumentError);
    await writer.close();
    expect(
      () => writer.addBytes('late', <int>[1]),
      throwsA(isA<BackupArchiveException>()),
    );
  });

  test('closing twice is harmless', () async {
    final file = File('${root.path}/d.zip');
    final writer = await BackupArchiveWriter.open(file);
    await writer.addBytes('one', <int>[1]);
    await writer.close();
    await writer.close();
    final archive = await BackupArchive.open(file);
    expect(archive.names, <String>['one']);
    await archive.close();
  });

  test('looksLikeZip only accepts a zip header', () {
    expect(BackupArchive.looksLikeZip(<int>[0x50, 0x4B, 3, 4]), isTrue);
    expect(BackupArchive.looksLikeZip(<int>[0x50, 0x4B, 5, 6]), isTrue);
    expect(BackupArchive.looksLikeZip(<int>[0x50, 0x4B]), isFalse);
    expect(BackupArchive.looksLikeZip(utf8.encode('{"notes":[]}')), isFalse);
    expect(BackupArchive.looksLikeZip(<int>[]), isFalse);
  });

  test('something that is not a zip is not a backup', () async {
    final file = File('${root.path}/e.zip')
      ..writeAsStringSync('hello there, not a zip');
    await expectLater(BackupArchive.open(file), throwsFormatException);
  });

  test('a zip with a broken local header is refused when read', () async {
    final file = File('${root.path}/f.zip');
    final writer = await BackupArchiveWriter.open(file);
    await writer.addBytes('one', utf8.encode('payload'));
    await writer.close();
    // Damage the local file header signature of the only entry.
    final bytes = file.readAsBytesSync();
    bytes[0] = 0;
    file.writeAsBytesSync(bytes);
    final archive = await BackupArchive.open(file);
    try {
      await expectLater(archive.readBytes('one'), throwsFormatException);
    } finally {
      await archive.close();
    }
  });

  test('a deflated entry still reads', () async {
    // A file manager that opens and re-zips a backup writes deflated entries.
    final source = File('${root.path}/g.zip');
    final writer = await BackupArchiveWriter.open(source);
    await writer.addBytes('one', utf8.encode('hello'));
    await writer.close();

    // A zip stores raw deflate, which is what a deflated entry holds.
    final deflated = ZLibCodec(raw: true).encode(utf8.encode('hello'));
    final rebuilt = _zipWithDeflatedEntry('one', deflated, 5);
    final file = File('${root.path}/h.zip')..writeAsBytesSync(rebuilt);
    final archive = await BackupArchive.open(file);
    try {
      expect(utf8.decode(await archive.readBytes('one')), 'hello');
      expect(archive.sizeOf('one'), 5);
    } finally {
      await archive.close();
    }
  });

  group('describeBytes', () {
    test('reads like a person would say it', () {
      expect(describeBytes(0), '0 B');
      expect(describeBytes(1023), '1023 B');
      expect(describeBytes(1024), '1 KB');
      expect(describeBytes(1024 * 1024), '1.0 MB');
      expect(describeBytes(1024 * 1024 * 1024), '1.00 GB');
    });
  });

  group('decodeBackup', () {
    test('reads the web version array of notes', () {
      final notes = decodeBackup(
        '[{"id":"n1","title":"t","body":"b","pin":1}]',
      );
      expect(notes.notes.single.id, 'n1');
      expect(notes.notes.single.pinned, isTrue);
    });

    test('reads a version 1 object', () {
      final notes = decodeBackup('{"notes":[{"id":"n1"}]}');
      expect(notes.notes.single.id, 'n1');
    });

    test('reads a version 2 document', () {
      final notes = decodeBackup(
        '{"version":2,"notes":[{"id":"n1","collectionId":"c1"}],'
        '"collections":[{"id":"c1","name":"a"}],"settings":{"localeId":"en-US"}}',
      );
      expect(notes.collections.single.name, 'a');
      expect(notes.notes.single.collectionId, 'c1');
      expect(notes.settings.localeId, 'en-US');
    });

    test('refuses anything else', () {
      expect(() => decodeBackup('{"other":1}'), throwsFormatException);
      expect(() => decodeBackup('nonsense'), throwsFormatException);
    });

    test('decodeNotesBackup keeps only the notes', () {
      final notes = decodeNotesBackup('[{"id":"n1"},{"nope":1}]');
      expect(notes.length, 2);
      expect(notes.first.id, 'n1');
    });
  });
}

/// A minimal zip holding one deflated entry, built here so the reader meets a
/// shape this app never writes itself.
List<int> _zipWithDeflatedEntry(String name, List<int> deflated, int plain) {
  final nameBytes = utf8.encode(name);
  final local = <int>[
    ..._u32(0x04034b50),
    ..._u16(20), // version needed
    ..._u16(0x0800), // utf-8 names
    ..._u16(8), // deflate
    ..._u16(0), // time
    ..._u16(0), // date
    ..._u32(0), // crc, which this reader does not check
    ..._u32(deflated.length),
    ..._u32(plain),
    ..._u16(nameBytes.length),
    ..._u16(0), // extra
    ...nameBytes,
    ...deflated,
  ];
  final central = <int>[
    ..._u32(0x02014b50),
    ..._u16(20), // version made by
    ..._u16(20), // version needed
    ..._u16(0x0800),
    ..._u16(8),
    ..._u16(0), // time
    ..._u16(0), // date
    ..._u32(0), // crc
    ..._u32(deflated.length),
    ..._u32(plain),
    ..._u16(nameBytes.length),
    ..._u16(0), // extra
    ..._u16(0), // comment
    ..._u16(0), // disk
    ..._u16(0), // internal attributes
    ..._u32(0), // external attributes
    ..._u32(0), // offset of the local header
    ...nameBytes,
  ];
  final end = <int>[
    ..._u32(0x06054b50),
    ..._u16(0), // this disk
    ..._u16(0), // disk with the directory
    ..._u16(1), // entries on this disk
    ..._u16(1), // entries in total
    ..._u32(central.length),
    ..._u32(local.length),
    ..._u16(0), // no comment
  ];
  return <int>[...local, ...central, ...end];
}

List<int> _u16(int value) => <int>[value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32(int value) => <int>[
  value & 0xFF,
  (value >> 8) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 24) & 0xFF,
];
