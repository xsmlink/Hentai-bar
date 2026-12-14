import 'dart:convert';

import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

/// 备份格式验收（`SPEC.md` 9.3 冻结格式、D10 不含凭证、V11 diff 为空）。
void main() {
  configureDriftForTests();

  late ParkDatabase db;
  late ParkDao dao;
  late BackupService backup;

  setUp(() {
    db = ParkDatabase(NativeDatabase.memory());
    dao = ParkDao(db, clock: () => 1786000000000);
    backup = BackupService(dao);
  });

  tearDown(() => db.close());

  Future<void> seedSource(String id) async {
    await db.customStatement(
      'INSERT INTO sources (id, name, version, api_version, media_kind, enabled, installed_at, updated_at) '
      "VALUES (?, ?, '1.2.0', 1, 'comic,novel', 1, 1786000000000, 1786000000000)",
      <Object?>[id, '源 $id'],
    );
  }

  Future<int> seedWork(String remoteId, {String title = '深空拾荒者'}) {
    return dao.upsertWork(WorkUpsert(
      sourceId: 'io.example.nas',
      remoteId: remoteId,
      title: title,
      mediaKind: 'novel',
      tags: const <String>['科幻'],
      updatedAt: 100,
    ));
  }

  test('导出 → 导入空库 → 再导出：两次 JSON 深度相等', () async {
    await seedSource('io.example.nas');
    final int a = await seedWork('w1', title: '深空拾荒者');
    final int b = await seedWork('w2', title: 'Dune Messiah');
    await dao.favorite(a, createdAt: 10);
    await dao.favorite(b, groupId: 'g1', createdAt: 20);
    await dao.saveProgress(
      workId: a,
      chapterRemoteId: 'c3',
      charOffset: 4096,
      updatedAt: 30,
    );
    await dao.putKv(kSettingsNamespace, 'theme', 'dark');
    await dao.putKv(kSettingsNamespace, 'fontSize', '18');

    final Map<String, Object?> first = await backup.exportBackup();
    final String firstJson = jsonEncode(first);

    final ParkDatabase empty = ParkDatabase(NativeDatabase.memory());
    addTearDown(empty.close);
    final BackupService target = BackupService(ParkDao(empty, clock: () => 1786000000000));

    final BackupImportResult result = await target.importBackup(firstJson);
    expect(result.sourcesWritten, 1);
    expect(result.favoritesAdded, 2);
    expect(result.progressUpdated, 1);
    expect(result.settingsAdded, 2);

    final Map<String, Object?> second = await target.exportBackup();
    expect(jsonEncode(second), firstJson, reason: '备份必须能被无损往返');
    expect(await empty.countRows('favorites'), 2);
    expect(await empty.countRows('progress'), 1);
  });

  test('收藏取并集：本地已有则保留本地 createdAt', () async {
    final int a = await seedWork('w1');
    await dao.favorite(a, createdAt: 999);

    final Map<String, Object?> b1 = await backup.exportBackup();
    // 手工构造一份「另一台设备」的备份：同一个作品 + 一个新作品。
    final Map<String, Object?> remote = <String, Object?>{
      'version': 1,
      'exportedAt': '2026-12-14T00:00:00.000Z',
      'sources': <Object?>[],
      'favorites': <Object?>[
        <String, Object?>{
          'sourceId': 'io.example.nas',
          'remoteId': 'w1',
          'title': '深空拾荒者',
          'mediaKind': 'novel',
          'createdAt': 1,
        },
        <String, Object?>{
          'sourceId': 'io.example.nas',
          'remoteId': 'w9',
          'title': '另一本',
          'mediaKind': 'novel',
          'createdAt': 2,
        },
      ],
      'progress': <Object?>[],
      'settings': <String, Object?>{},
    };

    final BackupImportResult r = await backup.importBackup(remote);
    expect(r.favoritesAdded, 1);
    expect(r.favoritesKept, 1);

    final List<FavoriteEntry> favorites = await dao.listFavorites();
    expect(favorites.map((FavoriteEntry e) => e.work.remoteId).toSet(),
        <String>{'w1', 'w9'});
    final FavoriteEntry local =
        favorites.firstWhere((FavoriteEntry e) => e.work.remoteId == 'w1');
    expect(local.favorite.createdAt, 999, reason: '并集里本地 createdAt 不被覆盖');

    // 导出的那一份（b1）也还是合法的 v1 备份。
    expect(b1['version'], 1);
  });

  test('旧 updatedAt 不覆盖新进度', () async {
    final int a = await seedWork('w1');
    await dao.saveProgress(workId: a, charOffset: 5000, updatedAt: 500);

    final Map<String, Object?> older = <String, Object?>{
      'version': 1,
      'exportedAt': '2026-12-14T00:00:00.000Z',
      'sources': <Object?>[],
      'favorites': <Object?>[],
      'progress': <Object?>[
        <String, Object?>{
          'sourceId': 'io.example.nas',
          'remoteId': 'w1',
          'title': '深空拾荒者',
          'mediaKind': 'novel',
          'charOffset': 12,
          'updatedAt': 400,
        },
      ],
      'settings': <String, Object?>{},
    };

    final BackupImportResult kept = await backup.importBackup(older);
    expect(kept.progressKept, 1);
    expect((await dao.getProgress(a))!.charOffset, 5000);

    // 换成更新的进度：应当覆盖。
    final Map<String, Object?> newer =
        Map<String, Object?>.from(older);
    newer['progress'] = <Object?>[
      <String, Object?>{
        'sourceId': 'io.example.nas',
        'remoteId': 'w1',
        'title': '深空拾荒者',
        'mediaKind': 'novel',
        'charOffset': 9000,
        'updatedAt': 600,
      },
    ];
    final BackupImportResult updated = await backup.importBackup(newer);
    expect(updated.progressUpdated, 1);
    expect((await dao.getProgress(a))!.charOffset, 9000);
  });

  test('导出的 JSON 里没有 cookie / token', () async {
    await seedSource('io.example.nas');
    final int a = await seedWork('w1');
    await dao.favorite(a);
    await dao.putKv(kSettingsNamespace, 'theme', 'dark');
    await dao.putKv(kSettingsNamespace, 'authToken', 'SECRET-TOKEN-VALUE');
    await dao.putKv(kSettingsNamespace, 'cookieJar', 'SECRET-COOKIE-VALUE');
    await dao.putKv(kSettingsNamespace, 'webdavPassword', 'SECRET-PASS');

    final String json = await backup.exportBackupJson();
    expect(json, isNot(contains('SECRET')));
    expect(json.toLowerCase(), isNot(contains('cookie')));
    expect(json.toLowerCase(), isNot(contains('token')));
    expect(json.toLowerCase(), isNot(contains('password')));
    // 正常设置仍在。
    expect(json, contains('dark'));
  });

  test('导入时丢弃凭证 key', () async {
    final String json = jsonEncode(<String, Object?>{
      'version': 1,
      'exportedAt': '2026-12-14T00:00:00.000Z',
      'sources': <Object?>[],
      'favorites': <Object?>[],
      'progress': <Object?>[],
      'settings': <String, Object?>{
        'theme': 'light',
        'sessionToken': 'leak',
      },
    });
    final BackupImportResult r = await backup.importBackup(json);
    expect(r.settingsAdded, 1);
    expect(await dao.getKv(kSettingsNamespace, 'sessionToken'), isNull);
    expect(await dao.getKv(kSettingsNamespace, 'theme'), 'light');
  });

  test('备份里只有 v1 才接受，别的版本抛 FormatException', () async {
    expect(
      () => backup.importBackup(<String, Object?>{'version': 2}),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => backup.importBackup('not json'),
      throwsA(isA<FormatException>()),
    );
  });

  test('导入空备份不报错', () async {
    final BackupImportResult r = await backup.importBackup(<String, Object?>{
      'version': 1,
      'exportedAt': '2026-12-14T00:00:00.000Z',
      'sources': <Object?>[],
      'favorites': <Object?>[],
      'progress': <Object?>[],
      'settings': <String, Object?>{},
    });
    expect(r.favoritesAdded, 0);
    expect(await db.countRows('works'), 0);
  });

  test('恢复的进度会挂回同源章节（chapterId 重新解析）', () async {
    final int a = await seedWork('w1');
    await dao.upsertChapters(a, <ChapterUpsert>[
      ChapterUpsert(remoteId: 'c7', index: 7, title: '第七章', updatedAt: 1),
    ]);

    final Map<String, Object?> json = <String, Object?>{
      'version': 1,
      'exportedAt': '2026-12-14T00:00:00.000Z',
      'sources': <Object?>[],
      'favorites': <Object?>[],
      'progress': <Object?>[
        <String, Object?>{
          'sourceId': 'io.example.nas',
          'remoteId': 'w1',
          'title': '深空拾荒者',
          'mediaKind': 'novel',
          'chapterRemoteId': 'c7',
          'page': 3,
          'updatedAt': 900,
        },
      ],
      'settings': <String, Object?>{},
    };
    await backup.importBackup(json);
    final ProgressRow p = (await dao.getProgress(a))!;
    expect(p.page, 3);
    final ChapterRow chapter =
        (await dao.listChapters(a)).firstWhere((ChapterRow c) => c.remoteId == 'c7');
    expect(p.chapterId, chapter.id);
  });
}
