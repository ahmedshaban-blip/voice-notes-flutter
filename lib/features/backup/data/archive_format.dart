part of 'backup_archive.dart';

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
