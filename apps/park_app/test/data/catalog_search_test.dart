import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/data/catalog/catalog_search_repository.dart';
import 'package:park_app/domain/models/catalog_source.dart';
import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/domain/models/search_result.dart';
import 'package:park_app/domain/repositories/catalog_repository.dart';

class _Catalog implements CatalogRepository {
  _Catalog(this.sources);
  final List<CatalogSource> sources;
  @override
  Future<List<CatalogSource>> all() async => sources;
  @override
  Future<void> install(String key) async {}
  @override
  Future<void> uninstall(String key) async {}
  @override
  Future<String?> scriptOf(String key) async => null;
  @override
  Future<void> setEnabled(String key, {required bool enabled}) async {}
}

/// 假会话：按 sourceId 返回结果，或抛出错误。
class _Session implements ContentSession {
  _Session({this.failing = const <String>{}});
  final Set<String> failing;
  final List<String> calls = <String>[];

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async => const <Work>[];

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async {
    calls.add('$sourceId:$query:$page');
    if (failing.contains(sourceId)) throw StateError('boom');
    return <Work>[
      Work(id: '$sourceId-1', title: '$sourceId 的作品', tags: const <String>[], mediaKind: MediaKind.comic),
    ];
  }

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async => throw UnimplementedError();
  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async => throw UnimplementedError();
}

CatalogSource _src(String key, {bool installed = true}) => CatalogSource(
      key: key,
      name: '源$key',
      scriptUrl: 'https://example.invalid/$key.js',
      version: '1.0.0',
      installed: installed,
    );

void main() {
  test('只搜已安装的源；结果按源分组', () async {
    final _Session session = _Session();
    final CatalogSearchRepository repo = CatalogSearchRepository(
      catalog: _Catalog(<CatalogSource>[_src('a'), _src('b'), _src('c', installed: false)]),
      session: session,
    );
    final SearchResponse res = await repo.search(query: '猫');
    expect(res.groups.map((SourceSearchResult g) => g.sourceId), <String>['a', 'b']);
    expect(res.groups.every((SourceSearchResult g) => g.hits.length == 1), isTrue);
    expect(session.calls, containsAll(<String>['a:猫:1', 'b:猫:1']));
    expect(session.calls.any((String c) => c.startsWith('c:')), isFalse);
  });

  test('单个源失败只让它自己失败，其它源照常', () async {
    final CatalogSearchRepository repo = CatalogSearchRepository(
      catalog: _Catalog(<CatalogSource>[_src('a'), _src('b')]),
      session: _Session(failing: <String>{'b'}),
    );
    final SearchResponse res = await repo.search(query: 'x');
    final SourceSearchResult b =
        res.groups.firstWhere((SourceSearchResult g) => g.sourceId == 'b');
    expect(b.status, SourceSearchStatus.failed);
    final SourceSearchResult a =
        res.groups.firstWhere((SourceSearchResult g) => g.sourceId == 'a');
    expect(a.status, SourceSearchStatus.done);
    expect(a.hits.single.work.title, contains('a 的作品'));
  });

  test('筛选 sourceId 与 mediaKind 生效', () async {
    final CatalogSearchRepository repo = CatalogSearchRepository(
      catalog: _Catalog(<CatalogSource>[_src('a'), _src('b')]),
      session: _Session(),
    );
    final SearchResponse onlyA =
        await repo.search(query: 'q', filters: const SearchFilters(sourceId: 'a'));
    expect(onlyA.groups.length, 1);

    final SearchResponse onlyNovel = await repo.search(
      query: 'q',
      filters: const SearchFilters(mediaKind: MediaKind.novel),
    );
    expect(onlyNovel.groups.every((SourceSearchResult g) => g.hits.isEmpty), isTrue);
  });

  test('没有装源时返回空结果（页面走空态）', () async {
    final CatalogSearchRepository repo = CatalogSearchRepository(
      catalog: _Catalog(<CatalogSource>[_src('a', installed: false)]),
      session: _Session(),
    );
    final SearchResponse res = await repo.search(query: 'q');
    expect(res.groups, isEmpty);
    expect(await repo.sources(), isEmpty);
  });

  test('重试单个源：成功给 done，未安装给失败提示', () async {
    final CatalogSearchRepository repo = CatalogSearchRepository(
      catalog: _Catalog(<CatalogSource>[_src('a')]),
      session: _Session(),
    );
    final SourceSearchResult ok =
        await repo.retrySource(sourceId: 'a', query: 'q');
    expect(ok.status, SourceSearchStatus.done);
    final SourceSearchResult missing =
        await repo.retrySource(sourceId: 'zzz', query: 'q');
    expect(missing.status, SourceSearchStatus.failed);
    expect(missing.hint, contains('没安装'));
  });
}
