import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/drift/park_data_repositories.dart';
import 'package:park_app/data/download/download_transport.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/models/reading_progress.dart';
import 'package:park_app/domain/models/source_entry.dart';
import 'package:park_protocol/park_protocol.dart';

import 'support.dart';

/// 四个 drift 仓库的往返（内存库）。
void main() {
  configureDriftForTests();

  late Directory temp;
  late ParkDataRepositories repos;

  setUp(() async {
    temp = await createTempDir('repos');
    repos = ParkDataRepositories.inMemory(
      downloadDir: Directory('${temp.path}/downloads'),
      transport: FakeDownloadTransport(),
      backupDir: Directory('${temp.path}/backup'),
      cacheDir: Directory('${temp.path}/cache'),
      clock: fixedClock,
    );
  });

  tearDown(() async {
    await repos.close();
    await deleteTempDir(temp);
  });

  Future<void> seedSource({
    String id = kSourceId,
    String name = '我的 NAS 库',
    String mediaKind = 'comic,novel',
    bool enabled = true,
  }) async {
    await repos.db.customStatement(
      'INSERT INTO sources (id, name, version, api_version, media_kind, enabled, installed_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[id, name, '1.2.0', 1, mediaKind, enabled ? 1 : 0, kFixedClockMs, kFixedClockMs],
    );
  }

  test('SourcesRepository：installed / find / setEnabled', () async {
    await seedSource(id: 'io.example.a', name: 'A 源');
    await seedSource(id: 'io.example.b', name: 'B 源', mediaKind: 'video', enabled: false);

    final List<SourceEntry> all = await repos.sources.installed();
    expect(all.map((SourceEntry s) => s.id), <String>['io.example.a', 'io.example.b']);
    expect(all.first.mediaKinds, <MediaKind>[MediaKind.comic, MediaKind.novel]);
    expect(all.last.enabled, isFalse);
    expect(all.last.declares(MediaKind.video), isTrue);
    expect(all.first.installedAt, DateTime.fromMillisecondsSinceEpoch(kFixedClockMs));

    final SourceEntry? found = await repos.sources.find('io.example.b');
    expect(found?.name, 'B 源');
    expect(await repos.sources.find('io.example.none'), isNull);

    await repos.sources.setEnabled('io.example.b', enabled: true);
    expect((await repos.sources.find('io.example.b'))?.enabled, isTrue);
  });

  test('ProgressRepository：record → history 往返（含 fraction 与章节）', () async {
    await repos.progress.record(progressOf());
    final List<ReadingProgress> history = await repos.progress.history();

    expect(history, hasLength(1));
    final ReadingProgress row = history.single;
    expect(row.sourceId, kSourceId);
    expect(row.work.id, 'w-mist-harbor');
    expect(row.work.title, '雾港');
    expect(row.chapterTitle, '第 3 章 潮汐线');
    expect(row.chapterIndex, 3);
    expect(row.fraction, closeTo(0.42, 1e-9));
    expect(row.percent, 42);
    expect(row.updatedAt, fixedDateTime());
  });

  test('ProgressRepository：同作品重复记录只保留一条，按时间倒序', () async {
    await repos.progress.record(progressOf(fraction: 0.1));
    await repos.progress.record(progressOf(
      chapterTitle: '第 5 章 暗流',
      chapterIndex: 5,
      fraction: 0.9,
      updatedAt: fixedDateTime(plusMs: 60000),
    ));
    await repos.progress.record(progressOf(
      work: comicWork(),
      chapterTitle: '第 2 话 静默区',
      chapterIndex: 2,
      fraction: 0.5,
      updatedAt: fixedDateTime(plusMs: 30000),
    ));

    final List<ReadingProgress> history = await repos.progress.history();
    expect(history, hasLength(2));
    expect(history.first.chapterTitle, '第 5 章 暗流');
    expect(history.first.fraction, closeTo(0.9, 1e-9));
    expect(history.last.work.id, 'w-deep-space');
  });

  test('ProgressRepository：clearHistory 清空', () async {
    await repos.progress.record(progressOf());
    await repos.progress.clearHistory();
    expect(await repos.progress.history(), isEmpty);
  });

  test('LibraryRepository：收藏往返、幂等、取消收藏', () async {
    await repos.progress.record(progressOf());
    const LibraryKey key = LibraryKey(sourceId: kSourceId, workId: 'w-mist-harbor');

    expect(await repos.library.find(key), isNotNull);
    expect((await repos.library.find(key))!.favorite, isFalse);

    await repos.library.setFavorite(key, favorite: true);
    await repos.library.setFavorite(key, favorite: true); // 幂等
    final List<LibraryEntry> favorites = await repos.library.favorites();
    expect(favorites, hasLength(1));
    expect(favorites.single.work.title, '雾港');
    expect(favorites.single.favorite, isTrue);
    // 最近阅读带的章节标签也一起回来了
    expect(favorites.single.progressLabel, '第 3 章 潮汐线');

    await repos.library.setFavorite(key, favorite: false);
    expect(await repos.library.favorites(), isEmpty);
    expect((await repos.library.find(key))!.favorite, isFalse);
  });

  test('LibraryRepository：recent 按最近阅读倒序并遵守 limit', () async {
    await repos.progress.record(progressOf(updatedAt: fixedDateTime(plusMs: 1000)));
    await repos.progress.record(progressOf(
      work: comicWork(),
      chapterTitle: '第 2 话',
      chapterIndex: 2,
      updatedAt: fixedDateTime(plusMs: 2000),
    ));

    final List<LibraryEntry> recent = await repos.library.recent();
    expect(recent.map((LibraryEntry e) => e.work.id),
        <String>['w-deep-space', 'w-mist-harbor']);
    expect(recent.first.lastReadAt, fixedDateTime(plusMs: 2000));

    expect(await repos.library.recent(limit: 1), hasLength(1));
  });

  test('LibraryRepository：不存在的作品不抛异常', () async {
    const LibraryKey missing = LibraryKey(sourceId: kSourceId, workId: 'nope');
    await repos.library.setFavorite(missing, favorite: true);
    expect(await repos.library.find(missing), isNull);
    expect(await repos.library.favorites(), isEmpty);
  });

  test('SettingsRepository：默认值 / 保存 / 读回', () async {
    expect(await repos.settings.load(), const AppSettings());

    const AppSettings changed = AppSettings(
      appearance: AppearanceMode.light,
      accent: AccentId.moss,
      fontSize: FontSizePreset.large,
      density: DensityLevel.compact,
      pageTurn: PageTurnMode.fade,
      cropMargins: false,
      readerLineHeight: 1.7,
      concurrency: 6,
      cacheLimitMb: 1024,
      wifiOnlyDownloads: false,
    );
    await repos.settings.save(changed);
    expect(await repos.settings.load(), changed);
  });

  test('SettingsRepository：坏 JSON 回落默认值', () async {
    await repos.db.customStatement(
      "INSERT INTO kv (ns, key, value, updated_at) VALUES ('setting', 'app.settings', 'not-json', 1)",
    );
    expect(await repos.settings.load(), const AppSettings());
  });

  test('SettingsRepository：clearCache 统计字节并清空目录', () async {
    final Directory cache = Directory('${temp.path}/cache/media');
    await cache.create(recursive: true);
    await File('${cache.path}/a.bin').writeAsBytes(List<int>.filled(1024, 1));
    await File('${cache.path}/b.bin').writeAsBytes(List<int>.filled(2048, 2));

    final int freed = await repos.settings.clearCache();
    expect(freed, 3072);
    expect(await Directory('${temp.path}/cache').exists(), isTrue);
    expect(await Directory('${temp.path}/cache').list().length, 0);
  });
}
