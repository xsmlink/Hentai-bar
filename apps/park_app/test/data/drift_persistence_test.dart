import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/drift/park_data_repositories.dart';
import 'package:park_app/data/download/download_transport.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/models/reading_progress.dart';

import 'support.dart';

/// 磁盘库：重建后进度 / 收藏仍在 + 坏库回退（P3-c 验收项）。
void main() {
  configureDriftForTests();

  late Directory temp;
  late String dbPath;

  setUp(() async {
    temp = await createTempDir('persist');
    dbPath = '${temp.path}/park.sqlite';
  });

  tearDown(() async {
    await deleteTempDir(temp);
  });

  Future<ParkDataRepositories> open({
    void Function(String message)? log,
  }) {
    return ParkDataRepositories.openWithFile(
      dbPath: dbPath,
      downloadDir: Directory('${temp.path}/downloads'),
      transport: FakeDownloadTransport(),
      backupDir: Directory('${temp.path}/backup'),
      cacheDir: Directory('${temp.path}/cache'),
      clock: fixedClock,
      log: log,
    );
  }

  test('重建 db（关掉再打开）后进度与收藏仍在', () async {
    final ParkDataRepositories first = await open();
    await first.progress.record(progressOf());
    await first.library.setFavorite(
      const LibraryKey(sourceId: kSourceId, workId: 'w-mist-harbor'),
      favorite: true,
    );
    const AppSettings changed = AppSettings(
      accent: AccentId.amber,
      fontSize: FontSizePreset.large,
    );
    await first.settings.save(changed);
    await first.close();

    expect(File(dbPath).existsSync(), isTrue, reason: '库文件应落盘');

    final ParkDataRepositories second = await open();
    addTearDown(second.close);

    final List<ReadingProgress> history = await second.progress.history();
    expect(history, hasLength(1));
    expect(history.single.chapterTitle, '第 3 章 潮汐线');
    expect(history.single.fraction, closeTo(0.42, 1e-9));

    final List<LibraryEntry> favorites = await second.library.favorites();
    expect(favorites.map((LibraryEntry e) => e.work.id), <String>['w-mist-harbor']);
    expect(favorites.single.favorite, isTrue);

    expect(await second.settings.load(), changed);
  });

  test('库文件损坏：改名取证 + 新库可写（回退）', () async {
    await File(dbPath).parent.create(recursive: true);
    await File(dbPath).writeAsString('这不是一个 sqlite 数据库，只是一段文本。');

    final List<String> logs = <String>[];
    final ParkDataRepositories repos = await open(log: logs.add);
    addTearDown(repos.close);

    expect(logs, isNotEmpty, reason: '回退要留日志');
    expect(await repos.sources.installed(), isEmpty);

    // 新库是完整的：能写能读。
    await repos.progress.record(progressOf());
    expect(await repos.progress.history(), hasLength(1));
    expect(await repos.db.readUserVersion(), 1);

    final List<File> broken = temp
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.contains('.broken-'))
        .toList();
    expect(broken, hasLength(1), reason: '坏库应被改名保留而不是删掉');
    expect(await broken.single.readAsString(), contains('这不是一个'));
  });

  test('打开两次同一路径不会重复回退', () async {
    final ParkDataRepositories first = await open();
    await first.progress.record(progressOf());
    await first.close();

    final List<String> logs = <String>[];
    final ParkDataRepositories second = await open(log: logs.add);
    addTearDown(second.close);

    expect(logs, isEmpty, reason: '正常库不该触发回退');
    expect(await second.progress.history(), hasLength(1));
  });
}
