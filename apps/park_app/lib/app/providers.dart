/// 应用装配层（Composition Root + 用例状态）。
///
/// 依赖方向：UI → (本文件) → Domain → 实现（`lib/data/fake`）。
/// 这里只做三件事：把仓库注入进来、把异步状态暴露给 UI、把「用户动作」
/// 翻译成若干仓库调用。UI 不直接 import `lib/data/**`。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:park_protocol/park_protocol.dart';

import '../data/fake/demo_content_session.dart';
import '../domain/models/content_session.dart';
import '../domain/models/subscription.dart';
import '../runtime/routing_content_session.dart';
import '../runtime/source_diagnostics.dart';
import '../runtime/webview_source_engine.dart';
export 'repository_providers.dart';
import '../data/catalog/catalog_discovery_repository.dart';
import '../data/catalog/catalog_search_repository.dart';
import '../domain/models/catalog_source.dart';
import '../domain/repositories/discovery_repository.dart';
import '../domain/repositories/search_repository.dart';
import '../domain/repositories/subscriptions_repository.dart';
import 'repository_providers.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/download_task.dart';
import '../domain/models/library_entry.dart';
import '../domain/models/reading_progress.dart';
import '../domain/models/view_options.dart';
import '../domain/repositories/downloads_repository.dart';

// ---------------------------------------------------------------- 内容会话
/// 各源运行时诊断（访问过的域 / 日志 / 最近错误）；源管理页订阅它。
final Provider<SourceDiagnostics> sourceDiagnosticsProvider =
    Provider<SourceDiagnostics>((Ref ref) => SourceDiagnostics());

/// 详情 / 章节内容的来源：演示作品走内置库，**已安装的真实源**走 WebView 运行时。
final Provider<ContentSession> contentSessionProvider =
    Provider<ContentSession>((Ref ref) {
  return RoutingContentSession(
    demoSession: DemoContentSession(),
    catalog: ref.watch(catalogRepositoryProvider),
    engineFactory: () => WebViewSourceEngine(diagnostics: ref.read(sourceDiagnosticsProvider)),
  );
});

/// 发现页：把已安装源的 feed 聚合成站点货架（没装源就是空态，无演示数据）。
final Provider<DiscoveryRepository> discoveryRepositoryProvider =
    Provider<DiscoveryRepository>((Ref ref) => CatalogDiscoveryRepository(
          catalog: ref.watch(catalogRepositoryProvider),
          session: ref.watch(contentSessionProvider),
          library: ref.watch(libraryRepositoryProvider),
        ));

/// 聚合搜索：搜**已安装的真实源**（没有装源时页面走空态）。
final Provider<SearchRepository> searchRepositoryProvider =
    Provider<SearchRepository>((Ref ref) => CatalogSearchRepository(
          catalog: ref.watch(catalogRepositoryProvider),
          session: ref.watch(contentSessionProvider),
        ));

// ---------------------------------------------------------------- 订阅（追更）
/// 订阅列表。检查更新后 invalidate 它。
final AsyncNotifierProvider<SubscriptionsController, List<Subscription>>
    subscriptionsProvider =
    AsyncNotifierProvider<SubscriptionsController, List<Subscription>>(
  SubscriptionsController.new,
);

class SubscriptionsController extends AsyncNotifier<List<Subscription>> {
  @override
  Future<List<Subscription>> build() =>
      ref.watch(subscriptionsRepositoryProvider).list();

  Future<void> follow(String sourceId, Work work, {int chapterCount = 0, String? latestTitle}) async {
    final SubscriptionsRepository repo = ref.read(subscriptionsRepositoryProvider);
    await repo.follow(Subscription(
      sourceId: sourceId,
      work: work,
      chapterCount: chapterCount,
      latestTitle: latestTitle ?? work.latest,
      checkedAt: DateTime.now(),
    ));
    ref.invalidateSelf();
    state = await AsyncValue.guard(repo.list);
  }

  Future<void> unfollow(String key) async {
    final SubscriptionsRepository repo = ref.read(subscriptionsRepositoryProvider);
    await repo.unfollow(key);
    state = await AsyncValue.guard(repo.list);
  }

  /// 逐个用内容会话拉详情，对比章节数，标记「有新章」。
  /// 单个源失败不影响其它订阅（失败只跳过这一条）。
  Future<int> checkUpdates() async {
    final ContentSession session = ref.read(contentSessionProvider);
    final SubscriptionsRepository repo = ref.read(subscriptionsRepositoryProvider);
    final List<Subscription> subs = state.valueOrNull ?? await repo.list();
    int updated = 0;
    for (final Subscription s in subs) {
      try {
        final WorkDetail detail = await session.loadDetail(s.sourceId, s.work.id);
        final int count = detail.chapters.length;
        await repo.updateCheck(
          s.key,
          chapterCount: count,
          latestTitle: detail.chapters.isEmpty ? null : detail.chapters.last.title,
        );
        if (count > s.chapterCount) updated += 1;
      } catch (_) {
        // 单源失败跳过；诊断里已有记录
      }
    }
    state = await AsyncValue.guard(repo.list);
    return updated;
  }
}

// ---------------------------------------------------------------- 书架
final FutureProvider<List<LibraryEntry>> favoritesProvider =
    FutureProvider<List<LibraryEntry>>(
  (Ref ref) => ref.watch(libraryRepositoryProvider).favorites(),
);

final FutureProvider<List<LibraryEntry>> recentProvider =
    FutureProvider<List<LibraryEntry>>(
  (Ref ref) => ref.watch(libraryRepositoryProvider).recent(),
);

/// 收藏分组（去重列表）。
final FutureProvider<List<String>> groupsProvider =
    FutureProvider<List<String>>((Ref ref) => ref.watch(libraryRepositoryProvider).groups());

/// 当前选中的分组过滤（null = 全部）。
final StateProvider<String?> shelfGroupFilterProvider =
    StateProvider<String?>((Ref ref) => null);

/// 收藏页排序：最近阅读 / 标题。默认最近。
enum ShelfSort { recent, title }

final StateProvider<ShelfSort> shelfSortProvider =
    StateProvider<ShelfSort>((Ref ref) => ShelfSort.recent);

/// 收藏页的「全部域」筛选（null = 全部媒体类型）。
final StateProvider<MediaKind?> shelfMediaKindProvider =
    StateProvider<MediaKind?>((Ref ref) => null);

/// 收藏页的「全部站点」筛选（null = 全部源）。
final StateProvider<String?> shelfSourceFilterProvider =
    StateProvider<String?>((Ref ref) => null);

/// 已安装的源（收藏页「全部站点」选择用；取不到时给空列表，不抛）。
final FutureProvider<List<CatalogSource>> installedSourcesProvider =
    FutureProvider<List<CatalogSource>>((Ref ref) async {
  try {
    final List<CatalogSource> all = await ref.watch(catalogRepositoryProvider).all();
    return all.where((CatalogSource s) => s.installed).toList(growable: false);
  } catch (_) {
    return const <CatalogSource>[];
  }
});

/// 把一条收藏移入分组（null = 默认分组）。
Future<void> moveToGroup(WidgetRef ref, LibraryEntry entry, String? groupId) async {
  await ref.read(libraryRepositoryProvider).setGroup(entry.key, groupId);
  ref.invalidate(favoritesProvider);
  ref.invalidate(groupsProvider);
}

final StateProvider<ShelfLayout> shelfLayoutProvider =
    StateProvider<ShelfLayout>((Ref ref) => ShelfLayout.grid);

/// 切换收藏。失败时抛出，由 UI 转成人话。
Future<void> toggleFavorite(WidgetRef ref, LibraryEntry entry) async {
  await ref
      .read(libraryRepositoryProvider)
      .setFavorite(entry.key, favorite: !entry.favorite);
  ref.invalidate(favoritesProvider);
  ref.invalidate(recentProvider);
}

// ---------------------------------------------------------------- 历史
final AsyncNotifierProvider<HistoryController, List<ReadingProgress>>
    historyProvider =
    AsyncNotifierProvider<HistoryController, List<ReadingProgress>>(
  HistoryController.new,
);

class HistoryController extends AsyncNotifier<List<ReadingProgress>> {
  @override
  Future<List<ReadingProgress>> build() =>
      ref.watch(progressRepositoryProvider).history();

  Future<void> reload() async {
    state = const AsyncValue<List<ReadingProgress>>.loading();
    state = await AsyncValue.guard(
      () => ref.read(progressRepositoryProvider).history(),
    );
  }

  /// 清空历史（二次确认由 UI 负责）。
  Future<void> clear() async {
    await ref.read(progressRepositoryProvider).clearHistory();
    state = const AsyncValue<List<ReadingProgress>>.data(
      <ReadingProgress>[],
    );
  }
}

// ---------------------------------------------------------------- 下载
final AsyncNotifierProvider<DownloadsController, List<DownloadTask>>
    downloadsProvider =
    AsyncNotifierProvider<DownloadsController, List<DownloadTask>>(
  DownloadsController.new,
);

class DownloadsController extends AsyncNotifier<List<DownloadTask>> {
  @override
  Future<List<DownloadTask>> build() =>
      ref.watch(downloadsRepositoryProvider).load();

  Future<void> _reload() async {
    state = await AsyncValue.guard(
      () => ref.read(downloadsRepositoryProvider).load(),
    );
  }

  /// 下载某一章：先解析这一章的页数，再入队（真实传输按章反查每页 URL）。
  /// 返回页数；非漫画章节（小说/视频）返回 0，调用方据此给提示。
  Future<int> downloadChapter(String sourceId, Work work, Chapter chapter) async {
    final ChapterContent content =
        await ref.read(contentSessionProvider).loadChapter(sourceId, chapter.id);
    final int pages = switch (content.payload) {
      ComicPayload(:final List<ComicPage> pages) => pages.length,
      _ => 0,
    };
    if (pages == 0) return 0;
    await ref.read(downloadsRepositoryProvider).enqueue(
          LibraryEntry(sourceId: sourceId, work: work),
          chapterLabel: chapter.title,
          totalUnits: pages,
          chapterId: chapter.id,
        );
    await _reload();
    return pages;
  }

  /// 从最近阅读里取第一部作品，发起一次下载（P3 用假仓库驱动状态）。
  Future<void> startFromRecent() async {
    final DownloadsRepository repo = ref.read(downloadsRepositoryProvider);
    final List<LibraryEntry> recent =
        await ref.read(libraryRepositoryProvider).recent(limit: 1);
    if (recent.isEmpty) return;
    final LibraryEntry entry = recent.first;
    await repo.enqueue(
      entry,
      chapterLabel: entry.progressLabel ?? entry.work.latest ?? '第 1 话',
    );
    await _reload();
  }

  Future<void> pause(String taskId) async {
    await ref.read(downloadsRepositoryProvider).pause(taskId);
    await _reload();
  }

  Future<void> resume(String taskId) async {
    await ref.read(downloadsRepositoryProvider).resume(taskId);
    await _reload();
  }

  Future<void> retry(String taskId) async {
    await ref.read(downloadsRepositoryProvider).retry(taskId);
    await _reload();
  }

  Future<void> clearCompleted() async {
    await ref.read(downloadsRepositoryProvider).clearCompleted();
    await _reload();
  }

  Future<void> clearFailed() async {
    await ref.read(downloadsRepositoryProvider).clearFailed();
    await _reload();
  }
}

// ---------------------------------------------------------------- 设置
final AsyncNotifierProvider<SettingsController, AppSettings> settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() => ref.watch(settingsRepositoryProvider).load();

  /// 当前值（首帧加载完成前用默认值，避免主题闪烁）。
  AppSettings get current =>
      state.valueOrNull ?? const AppSettings();

  /// 改一项设置：先本地生效（即时反馈），再落库；落库失败回滚。
  ///
  /// 名字避开 `AsyncNotifier.update`（Riverpod 自带的同名方法）。
  Future<void> apply(
    AppSettings Function(AppSettings current) transform,
  ) async {
    final AppSettings previous = current;
    final AppSettings next = transform(previous);
    if (next == previous) return;
    state = AsyncValue<AppSettings>.data(next);
    try {
      await ref.read(settingsRepositoryProvider).save(next);
    } catch (_) {
      state = AsyncValue<AppSettings>.data(previous);
      rethrow;
    }
  }

  Future<DateTime?> lastBackupAt() =>
      ref.read(settingsRepositoryProvider).lastBackupAt();

  Future<DateTime> createBackup() =>
      ref.read(settingsRepositoryProvider).createBackup();

  Future<AppSettings> restoreBackup() async {
    final AppSettings restored =
        await ref.read(settingsRepositoryProvider).restoreBackup();
    state = AsyncValue<AppSettings>.data(restored);
    return restored;
  }

  Future<int> clearCache() => ref.read(settingsRepositoryProvider).clearCache();
}

/// 上次备份时间（设置页展示用），可在备份/恢复后 invalidate。
final FutureProvider<DateTime?> lastBackupAtProvider =
    FutureProvider<DateTime?>(
  (Ref ref) => ref.watch(settingsRepositoryProvider).lastBackupAt(),
);
