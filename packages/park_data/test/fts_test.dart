import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:park_media/park_media.dart' show ftsQuery;
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

/// FTS5 中文验收（`SPEC.md` 16 章「FTS5 中文」）：写入侧 bigram、查询侧 `ftsQuery`。
void main() {
  configureDriftForTests();

  late ParkDatabase db;
  late ParkDao dao;

  setUp(() {
    db = ParkDatabase(NativeDatabase.memory());
    dao = ParkDao(db, clock: () => 1000);
  });

  tearDown(() => db.close());

  Future<int> seed({
    String remoteId = 'w1',
    required String title,
    String? author,
    List<String> tags = const <String>[],
  }) {
    return dao.upsertWork(WorkUpsert(
      sourceId: 'io.example.nas',
      remoteId: remoteId,
      title: title,
      mediaKind: 'novel',
      author: author,
      tags: tags,
    ));
  }

  test('中文：深空拾荒者 用 深空 / 拾荒 都能命中', () async {
    final int id = await seed(title: '深空拾荒者');

    expect((await dao.searchWorks('深空')).map((WorkRow w) => w.id), <int>[id]);
    expect((await dao.searchWorks('拾荒')).map((WorkRow w) => w.id), <int>[id]);
    // 中间二字（bigram `空拾`）同样命中——这是 bigram 的预期行为。
    expect((await dao.searchWorks('空拾')).map((WorkRow w) => w.id), <int>[id]);
  });

  test('中文：单字走前缀查询也能命中', () async {
    await seed(title: '深空拾荒者');
    expect(await dao.searchWorks('深'), isNotEmpty);
  });

  test('英文标题命中，且大小写不敏感', () async {
    final int id = await seed(title: 'Dune Messiah');
    expect((await dao.searchWorks('dune')).map((WorkRow w) => w.id), <int>[id]);
    expect((await dao.searchWorks('MESSIAH')).map((WorkRow w) => w.id), <int>[id]);
  });

  test('作者与标签也进索引', () async {
    final int id =
        await seed(title: '无名之书', author: '刘慈欣', tags: <String>['硬科幻', '短篇']);
    expect((await dao.searchWorks('慈欣')).map((WorkRow w) => w.id), <int>[id]);
    expect((await dao.searchWorks('硬科幻')).map((WorkRow w) => w.id), <int>[id]);
    expect((await dao.searchWorks('短篇')).map((WorkRow w) => w.id), <int>[id]);
  });

  test('改标题后旧词不再命中（reindex 覆盖而不是叠加）', () async {
    await seed(title: '深空拾荒者');
    await seed(title: '深海拾贝'); // 同一 remoteId → 覆盖

    expect(await dao.searchWorks('深海'), isNotEmpty);
    expect(await dao.searchWorks('深空'), isEmpty,
        reason: '旧标题的 bigram 必须被清掉');
    expect(await dao.searchWorks('拾荒'), isEmpty);
  });

  test('空查询与纯标点不查库，返回空列表', () async {
    await seed(title: '深空拾荒者');
    expect(await dao.searchWorks(''), isEmpty);
    expect(await dao.searchWorks('   '), isEmpty);
    expect(await dao.searchWorks('!!!，。'), isEmpty);
  });

  test('reindexAll 全量重建后仍可检索', () async {
    await seed(remoteId: 'a', title: '深空拾荒者');
    await seed(remoteId: 'b', title: 'Dune Messiah');

    expect(await dao.reindexAll(), 2);
    expect(await dao.searchWorks('拾荒'), hasLength(1));
    expect(await dao.searchWorks('dune'), hasLength(1));
  });

  test('多次 upsert 不产生重复命中', () async {
    await seed(title: '深空拾荒者');
    await seed(title: '深空拾荒者');
    await seed(title: '深空拾荒者');
    expect(await dao.searchWorks('深空'), hasLength(1));
  });

  test('ftsQuery 与 bigrams 切分一致（抽查拼接结果）', () async {
    expect(ftsQuery('深空拾荒'), '"深空" AND "空拾" AND "拾荒"');
    expect(indexText('深空拾荒者'), '深空 空拾 拾荒 荒者');
  });
}
