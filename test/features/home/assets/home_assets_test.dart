import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/font_inspector.dart';
import '../support/sha256.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SHA-256 test helper matches a known digest', () {
    expect(
      sha256Hex(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  group('Home mascot assets', () {
    const mascots = {
      'assets/images/home/rank_mascot.png': (
        672,
        654,
        392937,
        '3e4b957185b8332e9210182e04e1e30275f6a415c6f6eacc445f6013f24eee09',
      ),
      'assets/images/home/team_value_mascot.png': (
        655,
        644,
        345220,
        '287b95e2eb0df54cd2f14c77e30d35bdcbc85e21fe63606b9ace20b237f82bae',
      ),
      'assets/images/home/bank_mascot.png': (
        501,
        600,
        341078,
        '2fecf52f95a9289eedfb9dacc1b6ba477609f4e04069e4b270906f0abf3998be',
      ),
    };

    for (final entry in mascots.entries) {
      test('${entry.key} is the exact PNG asset', () async {
        final (width, height, expectedLength, expectedSha256) = entry.value;
        final data = await rootBundle.load(entry.key);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );

        expect(bytes.length, expectedLength);
        expect(sha256Hex(bytes), expectedSha256);
        // PNG signature.
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        expect(String.fromCharCodes(bytes.sublist(12, 16)), 'IHDR');
        final header = ByteData.sublistView(bytes, 16, 24);
        expect(header.getUint32(0), width);
        expect(header.getUint32(4), height);
        // 8-bit RGBA, non-interlaced.
        expect(bytes[24], 8);
        expect(bytes[25], 6);
        expect(bytes[28], 0);
      });
    }
  });

  group('Bundled font configuration', () {
    const expectedFonts = [
      (
        family: 'PlusJakartaSans',
        weight: 400,
        asset: 'assets/fonts/plus_jakarta_sans/PlusJakartaSans-Regular.ttf',
      ),
      (
        family: 'PlusJakartaSans',
        weight: 500,
        asset: 'assets/fonts/plus_jakarta_sans/PlusJakartaSans-Medium.ttf',
      ),
      (
        family: 'PlusJakartaSans',
        weight: 600,
        asset: 'assets/fonts/plus_jakarta_sans/PlusJakartaSans-SemiBold.ttf',
      ),
      (
        family: 'PlusJakartaSans',
        weight: 700,
        asset: 'assets/fonts/plus_jakarta_sans/PlusJakartaSans-Bold.ttf',
      ),
      (
        family: 'BarlowCondensed',
        weight: 600,
        asset: 'assets/fonts/barlow_condensed/BarlowCondensed-SemiBold.ttf',
      ),
      (
        family: 'BarlowCondensed',
        weight: 700,
        asset: 'assets/fonts/barlow_condensed/BarlowCondensed-Bold.ttf',
      ),
      (
        family: 'BarlowCondensed',
        weight: 800,
        asset: 'assets/fonts/barlow_condensed/BarlowCondensed-ExtraBold.ttf',
      ),
      (
        family: 'Cairo',
        weight: 500,
        asset: 'assets/fonts/cairo/Cairo-Medium.ttf',
      ),
      (
        family: 'Cairo',
        weight: 600,
        asset: 'assets/fonts/cairo/Cairo-SemiBold.ttf',
      ),
      (
        family: 'Cairo',
        weight: 700,
        asset: 'assets/fonts/cairo/Cairo-Bold.ttf',
      ),
    ];

    test('pubspec declares the exact expected family/file/weight mapping', () {
      expect(_parsePubspecFonts('pubspec.yaml'), expectedFonts);
    });

    for (final font in expectedFonts) {
      test('${font.asset} matches declared metadata and loads', () async {
        final file = File(font.asset);
        expect(file.existsSync(), isTrue, reason: font.asset);
        final rawBytes = await file.readAsBytes();
        final bytes = Uint8List.fromList(rawBytes);
        expect(bytes.length, greaterThan(1000), reason: font.asset);

        final metadata = inspectTtf(bytes);
        expect(metadata.isStatic, isTrue, reason: '${font.asset} has fvar');
        expect(metadata.weightClass, font.weight, reason: font.asset);

        final declaredFamily = _normalize(font.family);
        final fileName = font.asset.split('/').last.split('.').first;
        final style = _normalize(fileName.split('-').last);
        final acceptableFamilies = {declaredFamily, '$declaredFamily$style'};

        expect(metadata.legacyFamily, isNotNull, reason: font.asset);
        expect(
          acceptableFamilies,
          contains(_normalize(metadata.legacyFamily!)),
          reason: '${font.asset} legacy family name',
        );
        if (metadata.typographicFamily != null) {
          expect(
            _normalize(metadata.typographicFamily!),
            declaredFamily,
            reason: '${font.asset} typographic family name',
          );
        }

        final loader = FontLoader(font.family);
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
        await expectLater(loader.load(), completes);
      });
    }

    test(
      'every OFL notice has the exact copyright and complete license body',
      () {
        const licenses = {
          'assets/fonts/plus_jakarta_sans/OFL.txt':
              'Copyright 2020 The Plus Jakarta Sans Project Authors '
              '(https://github.com/tokotype/PlusJakartaSans)',
          'assets/fonts/barlow_condensed/OFL.txt':
              'Copyright 2017 The Barlow Project Authors '
              '(https://github.com/jpt/barlow)',
          'assets/fonts/cairo/OFL.txt':
              'Copyright 2009 The Cairo Project Authors '
              '(https://github.com/Gue3bara/Cairo)',
        };
        const expectedBodySha256 =
            'e564f06d018e7b95bc3594c96a17f1d41865af4038c375e7aa974dd69df38602';

        for (final entry in licenses.entries) {
          final file = File(entry.key);
          expect(file.existsSync(), isTrue, reason: entry.key);
          final normalized = file
              .readAsStringSync()
              .replaceAll('\r\n', '\n')
              .replaceAll('\r', '\n');
          final lines = normalized.split('\n');
          expect(lines.length, greaterThan(90), reason: entry.key);
          expect(lines.first, entry.value, reason: entry.key);
          expect(lines[1], '', reason: entry.key);

          final body = lines.skip(2).join('\n');
          expect(
            body,
            startsWith(
              'This Font Software is licensed under the SIL Open Font '
              'License, Version 1.1.',
            ),
            reason: entry.key,
          );
          expect(
            body,
            contains('SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007'),
            reason: entry.key,
          );
          expect(
            body,
            endsWith('OTHER DEALINGS IN THE FONT SOFTWARE.\n'),
            reason: entry.key,
          );
          final bodyBytes = utf8.encode(body);
          expect(bodyBytes.length, 4302, reason: entry.key);
          expect(sha256Hex(bodyBytes), expectedBodySha256, reason: entry.key);
        }
      },
    );
  });
}

String _normalize(String value) {
  return value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
}

List<({String family, int weight, String asset})> _parsePubspecFonts(
  String path,
) {
  final entries = <({String family, int weight, String asset})>[];
  var inFonts = false;
  String? family;
  String? asset;
  for (final line in File(path).readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed == 'fonts:') {
      inFonts = true;
      continue;
    }
    if (!inFonts) continue;
    if (trimmed.isEmpty) continue;
    final indent = line.length - line.trimLeft().length;
    if (indent == 0) break;

    if (trimmed.startsWith('- family:')) {
      family = trimmed.substring('- family:'.length).trim();
      asset = null;
    } else if (trimmed.startsWith('- asset:')) {
      asset = trimmed.substring('- asset:'.length).trim();
    } else if (trimmed.startsWith('weight:')) {
      final weight = int.parse(trimmed.substring('weight:'.length).trim());
      if (family == null || asset == null) {
        throw StateError('Font entry missing family or asset');
      }
      entries.add((family: family, weight: weight, asset: asset));
      asset = null;
    }
  }
  return entries;
}
