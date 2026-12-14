import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

void main() {
  configureDriftForTests();

  test('建库后 9.1 的表齐全', () async {
    final ParkDatabase db = ParkDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final List<QueryRow> rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type IN ('table')")
        .get();
    final Set<String> names =
        rows.map((QueryRow r) => r.read<String>('name')).toSet();

    for (final String table in <String>[
      'sources',
      'works',
      'work_alias',
      'chapters',
      'progress',
      'favorites',
      'downloads',
      'history',
      'kv',
      'works_fts',
    ]) {
      expect(names, contains(table), reason: '缺少表 $table');
    }
  });

  test('PRAGMA user_version == 1', () async {
    final ParkDatabase db = ParkDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await db.readUserVersion(), 1);
    expect(db.schemaVersion, 1);
  });

  test('works 列名是 snake_case 且 UK(source_id, remote_id) 生效', () async {
    final ParkDatabase db = ParkDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final List<QueryRow> cols = await db.customSelect('PRAGMA table_info(works)').get();
    final Set<String> names =
        cols.map((QueryRow r) => r.read<String>('name')).toSet();
    expect(
      names,
      containsAll(<String>[
        'id',
        'source_id',
        'remote_id',
        'title',
        'author',
        'cover',
        'summary',
        'media_kind',
        'extra',
        'updated_at',
      ]),
    );

    await db.customStatement(
      "INSERT INTO works (source_id, remote_id, title, media_kind, updated_at) "
      "VALUES ('io.example.nas', 'w1', '深空拾荒者', 'novel', 1)",
    );
    await expectLater(
      db.customStatement(
        "INSERT INTO works (source_id, remote_id, title, media_kind, updated_at) "
        "VALUES ('io.example.nas', 'w1', '重复', 'novel', 2)",
      ),
      throwsA(isA<Object>()),
    );
  });

  test('media_kind 只接受 comic/novel/video', () async {
    final ParkDatabase db = ParkDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await expectLater(
      db.customStatement(
        "INSERT INTO works (source_id, remote_id, title, media_kind, updated_at) "
        "VALUES ('s', 'r', 't', 'audio', 1)",
      ),
      throwsA(isA<Object>()),
    );
  });

  test('works_fts 是 FTS5 虚表且索引写法可用', () async {
    final ParkDatabase db = ParkDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final QueryRow row = await db
        .customSelect("SELECT sql FROM sqlite_master WHERE name = 'works_fts'")
        .getSingle();
    final String sql = row.read<String>('sql');
    expect(sql, contains('fts5'));
    expect(sql, contains("content=''"));

    await db.customStatement(
      "INSERT INTO works (id, source_id, remote_id, title, media_kind, updated_at) "
      "VALUES (7, 's', 'r', '深空拾荒者', 'novel', 1)",
    );
    await db.customStatement(
      'INSERT INTO works_fts (rowid, title, author, tags) VALUES (7, ?, ?, ?)',
      <Object?>['深空 空拾 拾荒 荒者', '', ''],
    );
    final List<QueryRow> hits = await db
        .customSelect(
          'SELECT rowid FROM works_fts WHERE works_fts MATCH ?',
          variables: <Variable<Object>>[Variable<String>('"深空"')],
        )
        .get();
    expect(hits.map((QueryRow r) => r.read<int>('rowid')), <int>[7]);
  });
}
