part of 'backup_archive.dart';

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
          throw const FormatException(
            'This backup ends before that clip does.',
          );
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
