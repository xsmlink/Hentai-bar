import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

/// DAO 用例：幂等、顺序、进度往返、收藏/历史/kv。
void main() {
  configureDriftForTests();

  late ParkDatabase db;
  late ParkDao dao;

  setUp(() {
    db = ParkDatabase(NativeDatabase.memory());
    dao = ParkDao(db, clock: () => 1000);
  });

  tearDown(() => db.close());

  Future<int> seedWork({
    String remoteId = 'w1',
    String title = '深空拾荒者',
    String mediaKind = 'novel',
    List<String> tags = const <String>['科幻'],
    int? updatedAt,
  }) {
    return dao.upsertWork(WorkUpsert(
      sourceId: 'io.example.nas',
      remoteId: remoteId,
      title: title,
      mediaKind: mediaKind,
      author: '某作者',
      tags: tags,
      updatedAt: updatedAt,
    ));
  }

  test('upsertWork 幂等：同一 remote id 只一行，id 稳定，updated_at 刷新', () async {
    final int first = await seedWork(updatedAt: 100);
    final int second = await seedWork(updatedAt: 200);

    expect(second, first);
    expect(await db.countRows('works'), 1);

    final WorkRow work = (await dao.getWorkByRemote('io.example.nas', 'w1'))!;
    expect(work.title, '深空拾荒者');
    expect(work.updatedAt, 200, reason: '重复写入应刷新 updated_at');
    expect(decodeTags(work.tags), <String>['科幻']);
  });

  test('getWorkByRemote 命中与未命中', () async {
    await seedWork();
    expect(await dao.getWorkByRemote('io.example.nas', 'w1'), isNotNull);
    expect(await dao.getWorkByRemote('io.example.nas', 'w2'), isNull);
    expect(await dao.getWorkByRemote('other.source', 'w1'), isNull);
  });

  test('upsertChapters 幂等且按 index 升序返回', () async {
    final int workId = await seedWork();
    await dao.upsertChapters(workId, <ChapterUpsert>[
      ChapterUpsert(remoteId: 'c3', index: 3, title: '第三章', updatedAt: 10),
      ChapterUpsert(remoteId: 'c1', index: 1, title: '第一章', updatedAt: 10),
      ChapterUpsert(remoteId: 'c2', index: 2, title: '第二章', count: 12, updatedAt: 10),
    ]);
    // 再写一遍（含标题改动）：不新增行，id 不变。
    await dao.upsertChapters(workId, <ChapterUpsert>[
      ChapterUpsert(remoteId: 'c1', index: 1, title: '第一章·改', updatedAt: 20),
    ]);

    final List<ChapterRow> rows = await dao.listChapters(workId);
    expect(rows.map((ChapterRow c) => c.remoteId), <String>['c1', 'c2', 'c3']);
    expect(rows.first.title, '第一章·改');
    expect(rows[1].count, 12);
    expect(await db.countRows('chapters'), 3);
  });

  test('saveProgress 往返，数值不截断', () async {
    final int workId = await seedWork();
    await dao.saveProgress(
      workId: workId,
      chapterId: 42,
      chapterRemoteId: 'c1',
      charOffset: 987654,
      updatedAt: 500,
    );
    final ProgressRow novel = (await dao.getProgress(workId))!;
    expect(novel.charOffset, 987654);
    expect(novel.page, isNull);
    expect(novel.updatedAt, 500);

    // 换成漫画页进度：同一条主键，覆盖写。
    await dao.saveProgress(workId: workId, page: 7, updatedAt: 600);
    expect(await db.countRows('progress'), 1);
    final ProgressRow comic = (await dao.getProgress(workId))!;
    expect(comic.page, 7);
    expect(comic.charOffset, isNull);
  });

  test('saveProgress 要求三种进度量恰好给一个', () async {
    final int workId = await seedWork();
    expect(
      () => dao.saveProgress(workId: workId),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => dao.saveProgress(workId: workId, charOffset: 1, page: 2),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('favorite / unfavorite / listFavorites', () async {
    final int a = await seedWork(remoteId: 'a', title: 'A');
    final int b = await seedWork(remoteId: 'b', title: 'B');

    await dao.favorite(a, createdAt: 1);
    await dao.favorite(a, createdAt: 2); // 幂等
    await dao.favorite(b, createdAt: 3);

    expect(await db.countRows('favorites'), 2);
    final List<FavoriteEntry> list = await dao.listFavorites();
    expect(list.map((FavoriteEntry e) => e.work.title), <String>['B', 'A'],
        reason: 'created_at 倒序');

    await dao.unfavorite(a);
    expect(await dao.isFavorite(a), isFalse);
    expect(await db.countRows('favorites'), 1);
  });

  test('toggleFavorite 两次回到原状，返回切换后的状态', () async {
    final int id = await seedWork(remoteId: 'toggle', title: '开关');

    expect(await dao.toggleFavorite(id, groupId: 'g1', createdAt: 5), isTrue);
    expect(await dao.isFavorite(id), isTrue);
    expect(await db.countRows('favorites'), 1);
    final FavoriteEntry entry = (await dao.listFavorites()).single;
    expect(entry.favorite.groupId, 'g1');

    // 再切一次：取消收藏，行消失（不留下 createdAt 为空的空行）。
    expect(await dao.toggleFavorite(id), isFalse);
    expect(await dao.isFavorite(id), isFalse);
    expect(await db.countRows('favorites'), 0);
  });

  test('recordHistory 幂等且按 last_at 倒序', () async {
    final int a = await seedWork(remoteId: 'a', title: 'A');
    final int b = await seedWork(remoteId: 'b', title: 'B');

    await dao.recordHistory(a, at: 10);
    await dao.recordHistory(b, at: 20);
    await dao.recordHistory(a, at: 30);

    expect(await db.countRows('history'), 2);
    final List<HistoryEntry> list = await dao.listHistory();
    expect(list.map((HistoryEntry e) => e.work.title), <String>['A', 'B']);
    expect(list.first.history.lastAt, 30);

    await dao.clearHistory();
    expect(await db.countRows('history'), 0);
  });

  test('putKv / getKv 覆盖写与命名空间隔离', () async {
    await dao.putKv('host', 'io.example.nas', 'a.example.com', updatedAt: 1);
    expect(await dao.getKv('host', 'io.example.nas'), 'a.example.com');

    await dao.putKv('host', 'io.example.nas', 'b.example.com', updatedAt: 2);
    expect(await dao.getKv('host', 'io.example.nas'), 'b.example.com');
    expect(await db.countRows('kv'), 1);

    await dao.putKv('setting', 'io.example.nas', 'x', updatedAt: 3);
    expect(await dao.getKv('setting', 'io.example.nas'), 'x');
    expect(await dao.getKv('missing', 'io.example.nas'), isNull);
  });

  test('media_kind 非法值被 CHECK 拦下', () async {
    expect(
      () => dao.upsertWork(const WorkUpsert(
        sourceId: 's',
        remoteId: 'r',
        title: 't',
        mediaKind: 'audio',
      )),
      throwsA(isA<Exception>()),
    );
  });

  test('works_fts 行数 = works 行数（upsert 后同步索引）', () async {
    await seedWork(remoteId: 'a', title: 'A 书');
    await seedWork(remoteId: 'b', title: 'B 书');
    final List<QueryRow> rows =
        await db.customSelect('SELECT COUNT(*) AS c FROM works_fts').get();
    expect(rows.single.read<int>('c'), 2);
  });
}
