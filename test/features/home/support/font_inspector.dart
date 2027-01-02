import 'dart:convert';
import 'dart:typed_data';

class ParsedFontMetadata {
  const ParsedFontMetadata({
    required this.legacyFamily,
    required this.typographicFamily,
    required this.weightClass,
    required this.isStatic,
  });

  final String? legacyFamily;
  final String? typographicFamily;
  final int weightClass;
  final bool isStatic;
}

/// Reads the TTF table directory, OS/2 weight, and name-table families.
ParsedFontMetadata inspectTtf(Uint8List bytes) {
  final view = ByteData.sublistView(bytes);
  final numTables = view.getUint16(4);
  final tables = <String, (int, int)>{};
  for (var i = 0; i < numTables; i++) {
    final recordOffset = 12 + i * 16;
    final tag = String.fromCharCodes(
      bytes.sublist(recordOffset, recordOffset + 4),
    );
    final offset = view.getUint32(recordOffset + 8);
    final length = view.getUint32(recordOffset + 12);
    tables[tag] = (offset, length);
  }

  final os2 = tables['OS/2'];
  if (os2 == null) {
    throw StateError('Missing OS/2 table');
  }
  final weightClass = view.getUint16(os2.$1 + 4);

  final name = tables['name'];
  if (name == null) {
    throw StateError('Missing name table');
  }
  final nameStart = name.$1;
  final count = view.getUint16(nameStart + 2);
  final stringOffset = nameStart + view.getUint16(nameStart + 4);
  final names = <int, String>{};
  final preferredPlatform = <int, int>{};
  for (var i = 0; i < count; i++) {
    final record = nameStart + 6 + i * 12;
    final platformId = view.getUint16(record);
    final nameId = view.getUint16(record + 6);
    if (nameId != 1 && nameId != 16) continue;
    final length = view.getUint16(record + 8);
    final offset = view.getUint16(record + 10);
    final start = stringOffset + offset;
    final raw = bytes.sublist(start, start + length);
    final String decoded;
    if (platformId == 0 || platformId == 3) {
      final codeUnits = <int>[];
      for (var j = 0; j + 1 < raw.length; j += 2) {
        codeUnits.add((raw[j] << 8) | raw[j + 1]);
      }
      decoded = String.fromCharCodes(codeUnits);
    } else {
      decoded = latin1.decode(raw);
    }
    final priority = (platformId == 3 || platformId == 0) ? 2 : 1;
    if ((preferredPlatform[nameId] ?? 0) <= priority) {
      names[nameId] = decoded;
      preferredPlatform[nameId] = priority;
    }
  }

  return ParsedFontMetadata(
    legacyFamily: names[1],
    typographicFamily: names[16],
    weightClass: weightClass,
    isStatic: !tables.containsKey('fvar'),
  );
}
