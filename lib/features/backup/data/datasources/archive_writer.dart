part of 'backup_archive.dart';

/// The container a backup is written in: one ZIP file holding `manifest.json`
/// (the notes, collections and settings, exactly the JSON this app has always
/// written) next to an `audio/` folder with the voice clips those notes point
/// at.
///
/// Writing stores every entry uncompressed. The clips are AAC, which is already
/// compressed, and the manifest is a few kilobytes, so deflating would cost
/// time on the phone and save nothing worth the risk. Reading accepts stored
/// and deflated entries, so an archive that was opened and re-zipped by a file
/// manager on the way to the phone still restores.
///
/// Both directions stream: the writer copies one clip at a time into the
/// archive, and the reader copies one entry at a time out of it, so a backup of
/// a hundred clips never has to sit in memory at once.
class BackupArchiveWriter {
  BackupArchiveWriter._(this._handle);

  final RandomAccessFile _handle;
  final List<_ArchiveEntry> _written = <_ArchiveEntry>[];
  int _offset = 0;
  bool _closed = false;

  /// ZIP without ZIP64 cannot describe a file or an archive bigger than this.
  static const int _zip32Limit = 0xFFFFFFFF;
  static const int _maxEntries = 0xFFFE;

  static Future<BackupArchiveWriter> open(File file) async {
    final handle = await file.open(mode: FileMode.write);
    return BackupArchiveWriter._(handle);
  }

  /// Bytes written so far.
  int get length => _offset;

  int get entryCount => _written.length;

  Future<void> addBytes(String name, List<int> bytes) {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    return _add(name, data.length, Stream<List<int>>.value(data));
  }

  /// Copies [source] into the archive, a chunk at a time.
  Future<void> addFile(String name, File source) async {
    final size = await source.length();
    await _add(name, size, source.openRead());
  }

  Future<void> _add(String name, int size, Stream<List<int>> data) async {
    if (_closed) {
      throw const BackupArchiveException('This backup is already closed.');
    }
    if (name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'An archive entry needs a name');
    }
    if (_written.length >= _maxEntries) {
      throw const BackupArchiveException(
        'A backup can hold 65,534 files at most.',
      );
    }
    if (size > _zip32Limit) {
      throw const BackupArchiveException(
        'One file is bigger than a single backup can hold.',
      );
    }
    final nameBytes = utf8.encode(name);
    final start = _offset;
    if (start > _zip32Limit) {
      throw const BackupArchiveException(
        'This backup is bigger than a single file can hold.',
      );
    }
    await _write(_localHeader(nameBytes));
    final crc = _Crc32();
    var written = 0;
    await for (final chunk in data) {
      if (chunk.isEmpty) continue;
      crc.add(chunk);
      written += chunk.length;
      await _handle.writeFrom(chunk);
      _offset += chunk.length;
    }
    if (written != size) {
      throw BackupArchiveException(
        '$name changed while the backup was being written.',
      );
    }
    // The checksum and the sizes are only known once the bytes are on disk, so
    // they go into the header that is already written, and the position goes
    // back to the end of the archive.
    await _handle.setPosition(start + 14);
    await _handle.writeFrom(_u32(crc.value));
    await _handle.writeFrom(_u32(written));
    await _handle.writeFrom(_u32(written));
    await _handle.setPosition(_offset);
    _written.add(
      _ArchiveEntry(name: name, crc: crc.value, size: written, offset: start),
    );
  }

  /// Writes the central directory and closes the file.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final directoryStart = _offset;
    for (final entry in _written) {
      await _write(_centralHeader(entry, utf8.encode(entry.name)));
    }
    final directorySize = _offset - directoryStart;
    await _write(
      _endOfCentralDirectory(_written.length, directoryStart, directorySize),
    );
    await _handle.flush();
    await _handle.close();
  }

  Future<void> _write(List<int> bytes) async {
    await _handle.writeFrom(bytes);
    _offset += bytes.length;
  }

  List<int> _localHeader(List<int> name) {
    final (time, date) = _dosStamp(DateTime.now());
    return <int>[
      ..._u32(0x04034b50),
      ..._u16(20), // version needed to unpack
      ..._u16(0x0800), // the names are UTF-8
      ..._u16(0), // stored, no compression
      ..._u16(time),
      ..._u16(date),
      ..._u32(0), // crc, filled in once the entry is written
      ..._u32(0), // compressed size, same
      ..._u32(0), // size, same
      ..._u16(name.length),
      ..._u16(0), // no extra field
      ...name,
    ];
  }

  List<int> _centralHeader(_ArchiveEntry entry, List<int> name) {
    final (time, date) = _dosStamp(DateTime.now());
    return <int>[
      ..._u32(0x02014b50),
      ..._u16(20), // version made by
      ..._u16(20), // version needed
      ..._u16(0x0800),
      ..._u16(0),
      ..._u16(time),
      ..._u16(date),
      ..._u32(entry.crc),
      ..._u32(entry.size),
      ..._u32(entry.size),
      ..._u16(name.length),
      ..._u16(0), // extra
      ..._u16(0), // comment
      ..._u16(0), // first disk
      ..._u16(0), // internal attributes
      ..._u32(0), // external attributes
      ..._u32(entry.offset),
      ...name,
    ];
  }

  List<int> _endOfCentralDirectory(int count, int offset, int size) => <int>[
    ..._u32(0x06054b50),
    ..._u16(0), // this disk
    ..._u16(0), // disk with the directory
    ..._u16(count),
    ..._u16(count),
    ..._u32(size),
    ..._u32(offset),
    ..._u16(0), // no comment
  ];
}
