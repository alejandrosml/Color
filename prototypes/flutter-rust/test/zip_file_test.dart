// SPDX-License-Identifier: MIT
// The ZIP file of « Tout exporter » : read back by the parts of its format,
// and by the `unzip` of the system where there is one.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:edupaint_flutter_study/zip_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('color-zip-'));
  tearDown(() => folder.deleteSync(recursive: true));

  test('a name is fit for every system', () {
    expect(fileStem('Ma maison'), 'Ma maison');
    expect(fileStem(' a/b\\c:d*e?f"g<h>i|j\n'), 'a b c d e f g h i j');
    expect(fileStem('..'), 'Dessin');
    expect(fileStem('Fin.'), 'Fin');
    expect(fileStem('é' * 200).runes.length, 80);
  });

  test('the sum is that of the format', () {
    // The check value of CRC-32.
    expect(ZipFile.crc32(ascii.encode('123456789')), 0xcbf43926);
    expect(ZipFile.crc32(Uint8List(0)), 0);
  });

  test('every file is there, whole, under a name of its own', () async {
    final path = '${folder.path}/tout.zip';
    final zip = await ZipFile.create(
      path,
      moment: DateTime(2026, 12, 22, 9, 7),
    );
    final big = Uint8List.fromList(List.generate(70000, (i) => i * 31 & 255));
    await zip.add('Images', 'L’été : fusée', '.png', big);
    await zip.add('Images', 'l’été   fusée', '.png', ascii.encode('deux'));
    await zip.add('Projets Color', 'L’été : fusée', '.edupaint', Uint8List(0));
    expect(zip.count, 3);
    await zip.close();
    final bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    final end = bytes.length - 22;
    expect(data.getUint32(end, Endian.little), 0x06054b50);
    expect(data.getUint16(end + 10, Endian.little), 3);
    var at = data.getUint32(end + 16, Endian.little);
    final files = <String, Uint8List>{};
    for (var i = 0; i < 3; i++) {
      expect(data.getUint32(at, Endian.little), 0x02014b50);
      final size = data.getUint32(at + 24, Endian.little);
      final named = data.getUint16(at + 28, Endian.little);
      final from = data.getUint32(at + 42, Endian.little);
      final name = utf8.decode(bytes.sublist(at + 46, at + 46 + named));
      final start = from + 30 + data.getUint16(from + 26, Endian.little);
      files[name] = bytes.sublist(start, start + size);
      expect(
        data.getUint32(at + 16, Endian.little),
        ZipFile.crc32(files[name]!),
      );
      at += 46 + named;
    }
    expect(at, end);
    expect(files.keys, [
      'Images/L’été fusée.png',
      'Images/l’été fusée 2.png',
      'Projets Color/L’été fusée.edupaint',
    ]);
    expect(files.values.first, big);
    if (!Platform.isWindows && File('/usr/bin/unzip').existsSync()) {
      // The one of the Mac says the names in an encoding of its own.
      final said = Process.runSync(
        '/usr/bin/unzip',
        ['-t', path],
        stdoutEncoding: latin1,
        stderrEncoding: latin1,
      );
      expect(said.exitCode, 0, reason: '${said.stdout}${said.stderr}');
    }
  });
}
