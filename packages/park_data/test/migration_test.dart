import 'dart:io';

import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

/// 9.3「迁移只做加法」+ R6「迁移丢进度」的守卫：
/// 用同一个文件库先建 v1、写数据，再用 `schemaVersionOverride: 2` 打开触发一次
/// v1→v2 空升级，断言 `favorites` / `progress` 行数与内容都没变、FTS 仍可查。
void main() {
  configureDriftForTests();

  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('park_data_mig_');
    path = '${dir.path}/park.sqlite';
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<ParkDatabase> open({int? version, ParkUpgradeHook? hook}) async {
    final ParkDatabase db = ParkDatabase(
      NativeDatabase(File(path)),
      schemaVersionOverride: version,
      upgradeHook: hook,
    );
    // 触发打开（drift 是懒打开的）。
    await db.readUserVersion();
    return db;
  }

  test('v1 → v2 空迁移：进度与收藏行数不变，user_version 变 2', () async {
    final ParkDatabase v1 = await open();
    expect(await v1.readUserVersion(), 1);

    await v1.customStatement(
      "INSERT INTO works (id, source_id, remote_id, title, media_kind, updated_at) "
      "VALUES (1, 'io.example.nas', 'w1', '深空拾荒者', 'novel', 100)",
    );
    await v1.customStatement(
      "INSERT INTO progress (work_id, chapter_id, char_offset, updated_at) "
      'VALUES (1, 11, 210, 100)',
    );
    await v1.customStatement(
      'INSERT INTO favorites (work_id, created_at) VALUES (1, 100)',
    );
    expect(await v1.countRows('progress'), 1);
    expect(await v1.countRows('favorites'), 1);
    await v1.close();

    var hookRan = false;
    final ParkDatabase v2 = await open(
      version: 2,
      hook: (ParkDatabase db, int from, int to) async {
        hookRan = true;
        expect(from, 1);
        expect(to, 2);
      },
    );
    addTearDown(v2.close);

    expect(await v2.readUserVersion(), 2);
    expect(hookRan, isTrue, reason: 'onUpgrade 应该被调用');
    expect(await v2.countRows('progress'), 1);
    expect(await v2.countRows('favorites'), 1);
    expect(await v2.countRows('works'), 1);

    final QueryRow p = await v2
        .customSelect('SELECT char_offset FROM progress WHERE work_id = 1')
        .getSingle();
    expect(p.read<int>('char_offset'), 210);

    // FTS 表在升级后仍然存在且可写可查。
    await v2.customStatement(
      "INSERT INTO works_fts (rowid, title, author, tags) VALUES (1, '深空 空拾 拾荒 荒者', '', '')",
    );
    expect(await v2.countRows('works_fts'), 1);
  });

  test('重复打开同一版本不触发升级', () async {
    final ParkDatabase first = await open();
    await first.customStatement(
      'INSERT INTO favorites (work_id, created_at) VALUES (5, 1)',
    );
    await first.close();

    var hookRan = false;
    final ParkDatabase second = await open(
      hook: (ParkDatabase db, int from, int to) async => hookRan = true,
    );
    addTearDown(second.close);
    expect(hookRan, isFalse);
    expect(await second.countRows('favorites'), 1);
  });
}
