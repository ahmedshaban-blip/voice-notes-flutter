import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
    if (_closed) throw const BackupArchiveException('This backup is already closed.');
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
      throw BackupArchiveException('$name changed while the backup was being written.');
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
    await _write(_endOfCentralDirectory(_written.length, directoryStart, directorySize));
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

/// Reads a backup archive. Every entry is read on demand, so only the one
/// being unpacked is in memory.
class BackupArchive {
  BackupArchive._(this._handle, this._entries);

  final RandomAccessFile _handle;
  final Map<String, _ArchiveEntry> _entries;

  static Future<BackupArchive> open(File file) async {
    final handle = await file.open();
    try {
      return BackupArchive._(handle, await _readDirectory(handle));
    } catch (error) {
      await handle.close();
      rethrow;
    }
  }

  /// Whether the first bytes of a file are a ZIP header, which is how a backup
  /// is told apart from the JSON file the earlier builds wrote.
  static bool looksLikeZip(List<int> head) =>
      head.length >= 4 &&
      head[0] == 0x50 && // P
      head[1] == 0x4B && // K
      (head[2] == 3 || head[2] == 5 || head[2] == 7) &&
      (head[3] == 4 || head[3] == 6 || head[3] == 8);

  List<String> get names => List<String>.unmodifiable(_entries.keys);

  bool has(String name) => _entries.containsKey(name);

  int sizeOf(String name) => _entries[name]?.size ?? 0;

  Future<List<int>> readBytes(String name) async {
    final entry = _entries[name];
    if (entry == null) throw FormatException('$name is not in this backup.');
    final offset = await _dataOffset(entry);
    final raw = await _readAt(offset, entry.compressed);
    return switch (entry.method) {
      0 => raw,
      8 => ZLibCodec(raw: true).decode(raw),
      _ => throw FormatException(
          'This backup is compressed in a way the app cannot read (method ${entry.method}).',
        ),
    };
  }

  /// Writes one entry to [target]. A stored entry, which is how this app writes
  /// them, is copied in chunks straight from the archive to the file.
  Future<void> extractTo(String name, File target) async {
    final entry = _entries[name];
    if (entry == null) throw FormatException('$name is not in this backup.');
    final offset = await _dataOffset(entry);
    if (entry.method != 0) {
      await target.writeAsBytes(await readBytes(name), flush: true);
      return;
    }
    await _handle.setPosition(offset);
    final out = await target.open(mode: FileMode.write);
    try {
      var left = entry.compressed;
      while (left > 0) {
        final chunk = await _handle.read(left < 1 << 16 ? left : 1 << 16);
        if (chunk.isEmpty) {
          throw const FormatException('This backup ends before that clip does.');
        }
        await out.writeFrom(chunk);
        left -= chunk.length;
      }
      await out.flush();
    } finally {
      await out.close();
    }
  }

  Future<void> close() => _handle.close();

  Future<int> _dataOffset(_ArchiveEntry entry) async {
    await _handle.setPosition(entry.offset);
    final header = await _handle.read(30);
    if (header.length < 30 || _readU32(header, 0) != 0x04034b50) {
      throw const FormatException('This backup file is damaged.');
    }
    return entry.offset + 30 + _readU16(header, 26) + _readU16(header, 28);
  }

  Future<List<int>> _readAt(int offset, int length) async {
    await _handle.setPosition(offset);
    final out = <int>[];
    var left = length;
    while (left > 0) {
      final chunk = await _handle.read(left < 1 << 16 ? left : 1 << 16);
      if (chunk.isEmpty) {
        throw const FormatException('This backup file ends early.');
      }
      out.addAll(chunk);
      left -= chunk.length;
    }
    return out;
  }

  static Future<Map<String, _ArchiveEntry>> _readDirectory(
    RandomAccessFile handle,
  ) async {
    final length = await handle.length();
    if (length < 22) throw const FormatException('Not a notes backup');
    final tailSize = length < 0xFFFF + 22 ? length : 0xFFFF + 22;
    await handle.setPosition(length - tailSize);
    final tail = await handle.read(tailSize);
    var end = -1;
    for (var at = tail.length - 22; at >= 0; at--) {
      if (_readU32(tail, at) == 0x06054b50) {
        end = at;
        break;
      }
    }
    if (end < 0) throw const FormatException('Not a notes backup');
    final count = _readU16(tail, end + 10);
    final size = _readU32(tail, end + 12);
    final offset = _readU32(tail, end + 16);
    if (offset + size > length) {
      throw const FormatException('This backup file is damaged.');
    }
    await handle.setPosition(offset);
    final directory = await handle.read(size);
    final entries = <String, _ArchiveEntry>{};
    var at = 0;
    for (var i = 0; i < count; i++) {
      if (at + 46 > directory.length || _readU32(directory, at) != 0x02014b50) {
        throw const FormatException('This backup file is damaged.');
      }
      final method = _readU16(directory, at + 10);
      final crc = _readU32(directory, at + 16);
      final compressed = _readU32(directory, at + 20);
      final plain = _readU32(directory, at + 24);
      final nameLength = _readU16(directory, at + 28);
      final extraLength = _readU16(directory, at + 30);
      final commentLength = _readU16(directory, at + 32);
      final localOffset = _readU32(directory, at + 42);
      final nameStart = at + 46;
      if (nameStart + nameLength > directory.length) {
        throw const FormatException('This backup file is damaged.');
      }
      final name = utf8.decode(
        directory.sublist(nameStart, nameStart + nameLength),
        allowMalformed: true,
      );
      at = nameStart + nameLength + extraLength + commentLength;
      if (name.endsWith('/')) continue; // a folder, not a file
      entries[name] = _ArchiveEntry(
        name: name,
        crc: crc,
        size: plain,
        offset: localOffset,
        method: method,
        compressed: compressed,
      );
    }
    return entries;
  }
}

/// A backup could not be written or read, with a line that can be shown as is.
class BackupArchiveException implements Exception {
  const BackupArchiveException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _ArchiveEntry {
  const _ArchiveEntry({
    required this.name,
    required this.crc,
    required this.size,
    required this.offset,
    this.method = 0,
    int? compressed,
  }) : compressed = compressed ?? size;

  final String name;
  final int crc;
  final int size;
  final int offset;

  /// 0 is stored, 8 is deflate.
  final int method;
  final int compressed;
}

class _Crc32 {
  static final Uint32List _table = _buildTable();

  int _value = 0xFFFFFFFF;

  void add(List<int> bytes) {
    var crc = _value;
    for (final byte in bytes) {
      crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8);
    }
    _value = crc;
  }

  int get value => (_value ^ 0xFFFFFFFF) & 0xFFFFFFFF;

  static Uint32List _buildTable() {
    final table = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var value = i;
      for (var bit = 0; bit < 8; bit++) {
        value = (value & 1) == 1 ? 0xEDB88320 ^ (value >> 1) : value >> 1;
      }
      table[i] = value;
    }
    return table;
  }
}

(int, int) _dosStamp(DateTime date) {
  final time = (date.hour << 11) | (date.minute << 5) | (date.second ~/ 2);
  final day = ((date.year - 1980) << 9) | (date.month << 5) | date.day;
  return (time & 0xFFFF, day & 0xFFFF);
}

List<int> _u16(int value) => <int>[value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32(int value) => <int>[
      value & 0xFF,
      (value >> 8) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 24) & 0xFF,
    ];

int _readU16(List<int> bytes, int at) => bytes[at] | (bytes[at + 1] << 8);

int _readU32(List<int> bytes, int at) =>
    bytes[at] |
    (bytes[at + 1] << 8) |
    (bytes[at + 2] << 16) |
    (bytes[at + 3] << 24);
