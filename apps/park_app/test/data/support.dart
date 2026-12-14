/// `test/data/**` 共用的测试支撑：固定时钟、临时目录、协议实体夹具。
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;

import 'package:park_app/domain/models/reading_progress.dart';
import 'package:park_protocol/park_protocol.dart';

/// 资源层测试会在同一进程里开多个库（空库 + 源库做备份往返），
/// drift 的「同一执行器上多个实例」提醒对这里没意义，关掉免得淹没有用输出。
void configureDriftForTests() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
}

/// 固定时钟（毫秒）。所有 `updated_at` / `exportedAt` 都取它，断言才能稳定。
const int kFixedClockMs = 1786000000000;

int fixedClock() => kFixedClockMs;

DateTime fixedDateTime({int plusMs = 0}) =>
    DateTime.fromMillisecondsSinceEpoch(kFixedClockMs + plusMs);

/// 一个测试源 id。
const String kSourceId = 'io.example.nas';

/// 一部漫画作品。
Work comicWork({String id = 'w-deep-space', String title = '深空拾荒者'}) => Work(
      id: id,
      title: title,
      tags: const <String>['硬科幻', '生存'],
      mediaKind: MediaKind.comic,
      author: '某作者',
      cover: 'https://example.invalid/cover.jpg',
      summary: '废土上的拾荒者。',
      latest: '第 12 话 静默区',
    );

/// 一部小说作品。
Work novelWork({String id = 'w-mist-harbor', String title = '雾港'}) => Work(
      id: id,
      title: title,
      tags: const <String>['推理'],
      mediaKind: MediaKind.novel,
      author: '另一位作者',
    );

/// 一条阅读进度（小说，章内 42%）。
ReadingProgress progressOf({
  Work? work,
  String chapterTitle = '第 3 章 潮汐线',
  int chapterIndex = 3,
  double fraction = 0.42,
  DateTime? updatedAt,
}) {
  return ReadingProgress(
    sourceId: kSourceId,
    work: work ?? novelWork(),
    chapterTitle: chapterTitle,
    chapterIndex: chapterIndex,
    fraction: fraction,
    updatedAt: updatedAt ?? fixedDateTime(),
  );
}

/// 建一个临时目录，测试结束自动删。
Future<Directory> createTempDir(String prefix) async {
  final Directory dir = await Directory.systemTemp.createTemp('park_data_$prefix');
  return dir;
}

/// 递归删目录（不存在就跳过）。
Future<void> deleteTempDir(Directory dir) async {
  if (await dir.exists()) await dir.delete(recursive: true);
}
