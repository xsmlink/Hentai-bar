import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:srcli/srcli.dart';
import 'package:test/test.dart';

/// 极简 zip 读取器：只为在测试里证明 `pack` 出的结构可被第三方解析。
class ZipRead {
  ZipRead(this.entries, this.centralCount);

  final Map<String, Uint8List> entries;
  final int centralCount;
}

ZipRead readZip(Uint8List bytes) {
  final ByteData data = ByteData.sublistView(bytes);
  int eocd = -1;
  for (int i = bytes.length - 22; i >= 0; i--) {
    if (data.getUint32(i, Endian.little) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw StateError('找不到 EOCD');
  final int count = data.getUint16(eocd + 10, Endian.little);
  int offset = data.getUint32(eocd + 16, Endian.little);
  final Map<String, Uint8List> entries = <String, Uint8List>{};
  for (int i = 0; i < count; i++) {
    if (data.getUint32(offset, Endian.little) != 0x02014b50) {
      throw StateError('中央目录项签名错误');
    }
    final int method = data.getUint16(offset + 10, Endian.little);
    final int crc = data.getUint32(offset + 16, Endian.little);
    final int size = data.getUint32(offset + 24, Endian.little);
    final int nameLen = data.getUint16(offset + 28, Endian.little);
    final int extraLen = data.getUint16(offset + 30, Endian.little);
    final int commentLen = data.getUint16(offset + 32, Endian.little);
    final int localOffset = data.getUint32(offset + 42, Endian.little);
    final String name = utf8.decode(
      bytes.sublist(offset + 46, offset + 46 + nameLen),
    );
    if (method != 0) throw StateError('$name 不是 stored 模式');
    final int localNameLen = data.getUint16(localOffset + 26, Endian.little);
    final int localExtraLen = data.getUint16(localOffset + 28, Endian.little);
    final int start = localOffset + 30 + localNameLen + localExtraLen;
    final Uint8List content = bytes.sublist(start, start + size);
    if (crc32(content) != crc) throw StateError('$name CRC 不匹配');
    entries[name] = content;
    offset += 46 + nameLen + extraLen + commentLen;
  }
  return ZipRead(entries, count);
}

void main() {
  group('zip', () {
    test('stored zip 结构正确、CRC 对得上、可读回原文', () {
      final List<int> payload = utf8.encode('{"hello":"世界"}');
      final Uint8List bytes = buildZip(<ZipEntry>[
        ZipEntry('source.json', payload),
        ZipEntry('assets/.gitkeep', const <int>[]),
        ZipEntry('assets/', const <int>[], isDirectory: true),
      ], modified: DateTime.utc(2026, 12, 14, 10, 0, 0));

      final ZipRead read = readZip(bytes);
      expect(read.centralCount, 3);
      expect(read.entries.keys,
          containsAll(<String>['source.json', 'assets/.gitkeep']));
      expect(utf8.decode(read.entries['source.json']!), '{"hello":"世界"}');
      // 本地文件头签名
      expect(
          ByteData.sublistView(bytes).getUint32(0, Endian.little), 0x04034b50);
    });

    test('CRC32 与已知值一致（"123456789" → 0xCBF43926）', () {
      expect(crc32(utf8.encode('123456789')), 0xCBF43926);
    });
  });

  group('sha256', () {
    test('空串与 abc 的标准摘要', () {
      expect(
        Sha256.hexDigestString(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        Sha256.hexDigestString('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('跨块长度（1000 字节）与 Python hashlib 对齐', () {
      final List<int> data = List<int>.generate(1000, (int i) => i % 251);
      expect(
        Sha256.hexDigest(data),
        // sha256(bytes(range(1000) % 251))
        '4e4c294b331f7a2099a379bec34b9f9fc03dc46ab465d998f4d683da53487e6d',
      );
    });
  });

  group('pack', () {
    test('打出 <name>-<version>.zip，并输出 8 字段索引条目', () {
      final Directory root = Directory.systemTemp.createTempSync('srcli-pack-');
      final String dir = joinPath(root.path, 'com.demo.test');
      Directory(joinPath(dir, 'assets')).createSync(recursive: true);
      File(joinPath(dir, 'source.json')).writeAsStringSync(
        jsonEncode(<String, Object?>{
          'id': 'com.demo.test',
          'name': 'com.demo.test',
          'version': '1.2.0',
          'apiVersion': 1,
          'mediaKind': <String>['comic', 'novel'],
          'entry': 'main.js',
          'hosts': <String>['api.invalid'],
          'capabilities': <String, Object?>{
            'feed': true,
            'search': true,
            'detail': true,
            'chapter': true,
          },
        }),
      );
      File(joinPath(dir, 'main.js')).writeAsStringSync(buildMainJs());
      File(joinPath(dir, 'README.md')).writeAsStringSync('# demo\n');
      File(joinPath(dir, 'assets/shot.png'))
          .writeAsBytesSync(<int>[1, 2, 3, 4]);

      final String outDir = joinPath(root.path, 'dist');
      final PackOutcome outcome = runPack(
        PackOptions(pluginDir: dir, outDir: outDir),
        out: StringBuffer(),
        err: StringBuffer(),
      );

      expect(outcome.exitCode, 0);
      expect(outcome.zipPath, endsWith('com.demo.test-1.2.0.zip'));

      final Uint8List bytes = File(outcome.zipPath!).readAsBytesSync();
      final ZipRead read = readZip(bytes);
      expect(read.entries.keys, <String>[
        'source.json',
        'main.js',
        'README.md',
        'assets/shot.png',
      ]);
      expect(read.entries['assets/shot.png'], <int>[1, 2, 3, 4]);

      final Map<String, Object?> entry = outcome.indexEntry!;
      expect(entry.keys, <String>[
        'id',
        'name',
        'version',
        'apiVersion',
        'mediaKind',
        'url',
        'sha256',
        'size',
      ]);
      expect(entry['mediaKind'], <String>['comic', 'novel']);
      expect(entry['size'], bytes.length);
      expect(entry['sha256'], Sha256.hexDigest(bytes));
      expect(entry['url'], contains('com.demo.test-1.2.0.zip'));
    });

    test('没有 assets/ 目录也能打包（不因缺目录崩）', () {
      final Directory root = Directory.systemTemp.createTempSync('srcli-pack-');
      final String dir = joinPath(root.path, 'com.demo.test');
      Directory(dir).createSync(recursive: true);
      File(joinPath(dir, 'source.json'))
          .writeAsStringSync(buildSourceJson('com.demo.test'));
      File(joinPath(dir, 'main.js')).writeAsStringSync(buildMainJs());

      final PackOutcome outcome = runPack(
        PackOptions(pluginDir: dir, outDir: root.path),
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(outcome.exitCode, 0);
      final ZipRead read = readZip(File(outcome.zipPath!).readAsBytesSync());
      expect(read.entries.keys, <String>['source.json', 'main.js']);
    });

    test('lint 有 error 时拒绝打包', () {
      final Directory root = Directory.systemTemp.createTempSync('srcli-pack-');
      final String dir = joinPath(root.path, 'com.demo.test');
      Directory(dir).createSync(recursive: true);
      File(joinPath(dir, 'source.json'))
          .writeAsStringSync(buildSourceJson('com.demo.test'));
      File(joinPath(dir, 'main.js'))
          .writeAsStringSync('${buildMainJs()}\neval("1");\n');
      final PackOutcome outcome = runPack(
        PackOptions(pluginDir: dir, outDir: root.path),
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(outcome.exitCode, 1);
      expect(outcome.zipPath, isNull);
    });
  });
}
