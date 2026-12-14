/// CBZ 导出：文件名用 `park_media.cbzFileName`（8.1 第 8 条），打包用自写的
/// stored zip（`cbz_writer.dart`）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:park_media/park_media.dart' show cbzFileName;

import 'cbz_writer.dart';

/// CBZ 导出器。无状态，可随手 new（`const`）。
class CbzExporter {
  const CbzExporter({this.pageExtension = 'jpg'});

  /// 页文件的扩展名。假传输给的是 JPEG 起头的字节，所以默认 `jpg`。
  final String pageExtension;

  /// 导出文件名：`<作品名> - <章节名>.cbz`（清洗/截断都由 `park_media` 负责）。
  String fileNameFor({
    required String workTitle,
    required String chapterTitle,
  }) =>
      cbzFileName(workTitle, chapterTitle);

  /// 用内存里的页字节打包（小章节 / 测试用，避免碰文件系统）。
  Uint8List build({
    required String workTitle,
    required String chapterTitle,
    required List<List<int>> pages,
    DateTime? modified,
  }) {
    return buildStoredZip(
      <CbzZipEntry>[
        for (int i = 0; i < pages.length; i++)
          CbzZipEntry(_pageName(i, pages.length), pages[i]),
      ],
      modified: modified,
    );
  }

  /// 从临时页文件打包并写到 [outputDir]，返回写好的文件。
  ///
  /// 页顺序按传入顺序（调用方负责按单元序号排好）；目录不存在会自动建。
  Future<File> export({
    required String workTitle,
    required String chapterTitle,
    required List<File> pages,
    required Directory outputDir,
    DateTime? modified,
  }) async {
    final List<CbzZipEntry> entries = <CbzZipEntry>[];
    for (int i = 0; i < pages.length; i++) {
      entries.add(CbzZipEntry(_pageName(i, pages.length), await pages[i].readAsBytes()));
    }
    final Uint8List zip = buildStoredZip(entries, modified: modified);
    await outputDir.create(recursive: true);
    final File file = File('${outputDir.path}/${fileNameFor(workTitle: workTitle, chapterTitle: chapterTitle)}');
    await file.writeAsBytes(zip, flush: true);
    return file;
  }

  /// `001.jpg`；页数上万时自动加宽，保证字典序 = 页序。
  String _pageName(int index, int total) {
    final int digits = total > 999 ? '$total'.length : 3;
    final String number = '${index + 1}'.padLeft(digits, '0');
    return '$number.$pageExtension';
  }
}
