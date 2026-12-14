/// 仓库注入（Composition Root）。
///
/// 默认是内存假仓库（首装即用、测试稳定）；`main.dart` 要切到 drift 落盘时，
/// 用 `ProviderScope(overrides: [...])` 把 [libraryRepositoryProvider] 等覆盖成
/// `ParkDataRepositories` 里的真实现——UI 与用例层不感知存储方式。
///
/// 依赖方向：UI → (本文件) → Domain → 实现（`lib/data/**`）。
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog/http_catalog_repository.dart';
import '../data/fake/fake_discovery_repository.dart';
import '../data/fake/fake_watch_list_repository.dart';
import '../data/fake/fake_repositories.dart';
import '../data/fake/fake_subscriptions_repository.dart';
import '../data/fake/fake_search_repository.dart';
import '../domain/repositories/catalog_repository.dart';
import '../domain/repositories/discovery_repository.dart';
import '../domain/repositories/watch_list_repository.dart';
import '../domain/repositories/search_repository.dart';
import '../domain/repositories/downloads_repository.dart';
import '../domain/repositories/library_repository.dart';
import '../domain/repositories/progress_repository.dart';
import '../domain/repositories/settings_repository.dart';
import '../domain/models/source_entry.dart';
import '../domain/repositories/sources_repository.dart';
import '../domain/repositories/subscriptions_repository.dart';
import 'package:park_protocol/park_protocol.dart' show MediaKind;


final Provider<LibraryRepository> libraryRepositoryProvider =
    Provider<LibraryRepository>((Ref ref) => FakeLibraryRepository());
final Provider<ProgressRepository> progressRepositoryProvider =
    Provider<ProgressRepository>((Ref ref) => FakeProgressRepository());
final Provider<DownloadsRepository> downloadsRepositoryProvider =
    Provider<DownloadsRepository>((Ref ref) => FakeDownloadsRepository());
final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>((Ref ref) => FakeSettingsRepository());
final Provider<SourcesRepository> sourcesRepositoryProvider =
    Provider<SourcesRepository>((Ref ref) => _FakeSources());
final Provider<bool> persistentStorageProvider =
    Provider<bool>((Ref ref) => false);

class _FakeSources implements SourcesRepository {
  @override
  Future<List<SourceEntry>> installed() async => const <SourceEntry>[
        SourceEntry(id: 'src-demo-comic', name: '演示漫画源', version: '1.0.0', apiVersion: 1, mediaKinds: <MediaKind>[MediaKind.comic]),
        SourceEntry(id: 'src-demo-novel', name: '演示小说源', version: '1.0.0', apiVersion: 1, mediaKinds: <MediaKind>[MediaKind.novel]),
        SourceEntry(id: 'src-demo-video', name: '演示视频源', version: '1.0.0', apiVersion: 1, mediaKinds: <MediaKind>[MediaKind.video]),
      ];
  @override
  Future<SourceEntry?> find(String sourceId) async =>
      (await installed()).where((SourceEntry s) => s.id == sourceId).firstOrNull;
  @override
  Future<void> setEnabled(String sourceId, {required bool enabled}) async {}
}

final Provider<DiscoveryRepository> discoveryRepositoryProvider =
    Provider<DiscoveryRepository>((Ref ref) => FakeDiscoveryRepository());

final Provider<SearchRepository> searchRepositoryProvider =
    Provider<SearchRepository>((Ref ref) => FakeSearchRepository());

/// 观看列表（视频一等媒体：稍后观看 / 历史 / 续播）。
final Provider<WatchListRepository> watchListRepositoryProvider =
    Provider<WatchListRepository>((Ref ref) => FakeWatchListRepository());

/// 源目录：用户的 Venera 索引（49 个漫画源）；网络不可达时用打包快照。
/// 脚本目录在应用私有目录下（main.dart 已创建 support 目录）。
final Provider<CatalogRepository> catalogRepositoryProvider =
    Provider<CatalogRepository>((Ref ref) {
  final String? scriptsDir = ref.watch(scriptsDirProvider);
  return HttpCatalogRepository(
    indexUrl: ref.watch(catalogIndexUrlProvider),
    scriptsDir: Directory(scriptsDir ?? '${Directory.systemTemp.path}/park-sources'),
  );
});

/// 源脚本落盘目录；由 main.dart 用 path_provider 覆盖。
final Provider<String?> scriptsDirProvider = Provider<String?>((Ref ref) => null);

/// 源索引地址（用户的 Venera index.json）。壳里不写死任何地址——由 main.dart 用
/// `--dart-define` 注入，以后在设置里换索引也只改这一个 provider。
///
/// 默认空串 = 不联网，直接用打包的离线快照（测试与首装都走这条路），
/// 不要用「未覆盖就抛异常」的哨兵：任何没覆盖它的测试/预览一进源页就崩。
final Provider<String> catalogIndexUrlProvider = Provider<String>((Ref ref) => '');

/// 订阅（追更）仓库；drift 版在 main.dart 覆盖。
final Provider<SubscriptionsRepository> subscriptionsRepositoryProvider =
    Provider<SubscriptionsRepository>((Ref ref) => FakeSubscriptionsRepository());
