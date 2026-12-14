import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/download/cbz_exporter.dart';
import 'package:park_app/data/download/cbz_writer.dart' show crc32;
import 'package:park_media/park_media.dart' show cbzFileName;

import 'support.dart';

/// CBZ 结构验收：stored zip、页序命名、能被 `unzip -l` 正常读出。
void main() {
  configureDriftForTests();

  const CbzExporter exporter = CbzExporter();

  late Directory temp;

  setUp(() async {
    temp = await createTempDir('cbz');
  });

  tearDown(() async {
    await deleteTempDir(temp);
  });

  /// 手写解析中央目录：不引第三方 zip 库，顺带验证结构真的对。
  List<({String name, int method, int crc, int size})> readZipEntries(
    Uint8List bytes,
  ) {
    final ByteData data = ByteData.sublistView(bytes);
    final int eocd = bytes.length - 22;
    expect(data.getUint32(eocd, Endian.little), 0x06054b50, reason: 'EOCD 缺失');
    final int count = data.getUint16(eocd + 10, Endian.little);
    int offset = data.getUint32(eocd + 16, Endian.little);

    final List<({String name, int method, int crc, int size})> entries =
        <({String name, int method, int crc, int size})>[];
    for (int i = 0; i < count; i++) {
      expect(data.getUint32(offset, Endian.little), 0x02014b50,
          reason: '第 $i 个中央目录项签名不对');
      final int method = data.getUint16(offset + 10, Endian.little);
      final int crc = data.getUint32(offset + 16, Endian.little);
      final int size = data.getUint32(offset + 24, Endian.little);
      final int nameLen = data.getUint16(offset + 28, Endian.little);
      final int extraLen = data.getUint16(offset + 30, Endian.little);
      final int commentLen = data.getUint16(offset + 32, Endian.little);
      final String name =
          String.fromCharCodes(bytes.sublist(offset + 46, offset + 46 + nameLen));
      entries.add((name: name, method: method, crc: crc, size: size));
      offset += 46 + nameLen + extraLen + commentLen;
    }
    return entries;
  }

  test('文件名走 park_media.cbzFileName', () {
    expect(
      exporter.fileNameFor(workTitle: '深空拾荒者', chapterTitle: '第 1 话 启程'),
      cbzFileName('深空拾荒者', '第 1 话 启程'),
    );
    // 非法字符被清洗掉，不会穿越目录。
    final String name =
        exporter.fileNameFor(workTitle: 'a/b:c', chapterTitle: 'd\\e');
    expect(name, isNot(contains('/')));
    expect(name, endsWith('.cbz'));
  });

  test('stored zip：条目数、页序、不压缩', () {
    final List<List<int>> pages = <List<int>>[
      List<int>.filled(100, 0xAA),
      List<int>.filled(200, 0xBB),
      List<int>.filled(300, 0xCC),
    ];
    final Uint8List zip = exporter.build(
      workTitle: '深空拾荒者',
      chapterTitle: '第 1 话',
      pages: pages,
      modified: DateTime(2026, 12, 14, 11, 36, 55),
    );

    final List<({String name, int method, int crc, int size})> entries =
        readZipEntries(zip);
    expect(entries.map((({String name, int method, int crc, int size}) e) => e.name),
        <String>['001.jpg', '002.jpg', '003.jpg']);
    for (final ({String name, int method, int crc, int size}) entry in entries) {
      expect(entry.method, 0, reason: 'CBZ 用 stored，不压缩');
    }
    expect(entries.map((({String name, int method, int crc, int size}) e) => e.size),
        <int>[100, 200, 300]);
    // CRC 必须与内容一致（否则解压器会报错）。
    expect(entries[0].crc, crc32(pages[0]));
  });

  test('导出后 unzip -l 能读出条目，内容逐字节一致', () async {
    final Directory pagesDir = Directory('${temp.path}/pages');
    await pagesDir.create(recursive: true);
    final List<File> pages = <File>[];
    for (int i = 0; i < 3; i++) {
      final File page = File('${pagesDir.path}/${i + 1}.part');
      await page.writeAsBytes(<int>[0xFF, 0xD8, 0xFF, 0xE0, i, i, i, i]);
      pages.add(page);
    }

    final Directory out = Directory('${temp.path}/out');
    final File cbz = await exporter.export(
      workTitle: '深空拾荒者',
      chapterTitle: '第 1 话 启程',
      pages: pages,
      outputDir: out,
      modified: DateTime(2026, 12, 14, 11, 36, 55),
    );

    expect(cbz.existsSync(), isTrue);
    expect(cbz.path, endsWith('深空拾荒者 - 第 1 话 启程.cbz'));
    expect(readZipEntries(await cbz.readAsBytes()), hasLength(3));

    // 用系统 unzip 验证（装了才跑；没装就只靠上面的结构断言）。
    final ProcessResult? listed = await _runUnzip(<String>['-l', cbz.path]);
    if (listed != null) {
      expect(listed.exitCode, 0, reason: 'unzip -l 失败：${listed.stderr}');
      final String stdout = '${listed.stdout}';
      expect(stdout, contains('001.jpg'));
      expect(stdout, contains('003.jpg'));
      expect(stdout, contains('3 files'));

      final ProcessResult content = (await _runUnzip(
        <String>['-p', cbz.path, '002.jpg'],
        binary: true,
      ))!;
      expect(content.exitCode, 0);
      expect(content.stdout as List<int>, <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 1, 1, 1]);
    }
  });
}

/// 跑一次 `unzip`；命令不存在返回 `null`（CI 里没装就跳过这一步）。
///
/// [binary] 为真时按字节读 stdout（`unzip -p` 吐的是图片数据，按 UTF-8 解会炸）。
Future<ProcessResult?> _runUnzip(
  List<String> args, {
  bool binary = false,
}) async {
  try {
    return await Process.run('unzip', args, stdoutEncoding: binary ? null : systemEncoding);
  } on ProcessException {
    return null;
  }
}
