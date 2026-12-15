import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:park_protocol/park_protocol.dart';

import '../domain/models/app_settings.dart';
import '../domain/models/content_session.dart';
import '../domain/models/library_entry.dart';
import '../domain/models/search_result.dart';
import '../domain/models/subscription.dart';
import '../domain/repositories/library_repository.dart';
import '../domain/repositories/watch_list_repository.dart';
import '../media/image/image_saver.dart';
import '../ui/pages/reader_router.dart';
import 'providers.dart';
import '../ui/pages/profile_detail_page.dart';
import '../ui/pages/search_page.dart';
import '../ui/pages/settings_page.dart';
import '../ui/pages/image_gallery_page.dart';
import '../runtime/source_probe.dart';
import '../ui/pages/sources_page.dart';
import '../ui/pages/video_detail_page.dart';
import '../ui/pages/work_detail_page.dart';
import '../ui/shell/park_shell.dart';
import '../ui/tokens/tokens.dart';

/// 命名路由表。参数用路径段（`/settings/<slug>`）或 [RouteSettings.arguments]。
abstract final class ParkRoutes {
  static const String shelf = '/shelf';
  static const String history = '/history';
  static const String downloads = '/downloads';
  static const String settings = '/settings';
  static const String discovery = '/discovery';
  static const String search = '/search';
  static const String sources = '/sources';

  /// `/gallery/<src>/<work>/<chapter>`：看图模式（横向逐张）。
  static String gallery(String sourceId, String workId, String chapterId) =>
      '/gallery/${Uri.encodeComponent(sourceId)}/${Uri.encodeComponent(workId)}/${Uri.encodeComponent(chapterId)}';

  static ({String sourceId, String workId, String chapterId})? parseGallery(String path) {
    final List<String> parts = Uri.parse(path).pathSegments;
    if (parts.length != 4 || parts[0] != 'gallery') return null;
    return (sourceId: parts[1], workId: parts[2], chapterId: parts[3]);
  }

  /// `/work/<sourceId>/<workId>`：详情页（sourceId 与 workId 都是 [Uri.encodeComponent] 过的）。
  static String work(String sourceId, String workId) =>
      '/work/${Uri.encodeComponent(sourceId)}/${Uri.encodeComponent(workId)}';

  /// `/read/<sourceId>/<workId>/<chapterId>`：阅读器。
  static String read(String sourceId, String workId, String chapterId) =>
      '/read/${Uri.encodeComponent(sourceId)}/${Uri.encodeComponent(workId)}/${Uri.encodeComponent(chapterId)}';

  static ({String sourceId, String workId})? parseWork(String path) {
    final List<String> parts = Uri.parse(path).pathSegments;
    if (parts.length != 3 || parts[0] != 'work') return null;
    return (sourceId: parts[1], workId: parts[2]);
  }

  static ({String sourceId, String workId, String chapterId})? parseRead(String path) {
    final List<String> parts = Uri.parse(path).pathSegments;
    if (parts.length != 4 || parts[0] != 'read') return null;
    return (sourceId: parts[1], workId: parts[2], chapterId: parts[3]);
  }

  /// `/profile/<slug>`：我的页里的二级页（短视频/收藏与下载/隐私…）。
  static const String profile = '/profile';
  static String profileDetail(String slug) => '$profile/$slug';

  /// `/settings/appearance` 这类深链；[section] 取 `SettingsSection.slug`。
  static String settingsSection(SettingsSection section) =>
      '$settings/${section.slug}';
}

/// 路由生成器：把命名路由解析成「哪个 Tab + 哪个设置分组」。
///
/// 页面切换统一 220 ms `easeOutCubic` 淡入 + 轻微上移（`SPEC.md` 11.1）。
abstract final class ParkRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    final String name = routeSettings.name ?? ParkRoutes.shelf;
    final Uri uri = Uri.parse(name);
    final String path = uri.path;

    if (path.startsWith(ParkRoutes.profile)) {
      final String slug = path.substring(ParkRoutes.profile.length).replaceFirst('/', '');
      return _parkPage(
        ProfileDetailPage(slug: slug.isEmpty ? 'privacy' : slug),
        routeSettings,
      );
    }

    // 搜索是整页（HentaiPark 里从发现页搜索框进入），不占底部 Tab。
    if (path == ParkRoutes.search) {
      return _parkPage(
        Consumer(builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final AppSettings settings =
              ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
          return SearchPage(
            repository: ref.watch(searchRepositoryProvider),
            initialHistory: settings.searchHistory,
            onHistoryChanged: (List<String> history) {
              ref.read(settingsProvider.notifier).apply(
                    (AppSettings s) => s.copyWith(searchHistory: history),
                  );
            },
            onOpenHit: (SearchHit hit) {
              Navigator.of(context).pushNamed(ParkRoutes.work(hit.sourceId, hit.work.id));
            },
          );
        }),
        routeSettings,
      );
    }

    if (path == ParkRoutes.sources) {
      return _parkPage(
        Consumer(builder: (BuildContext context, WidgetRef ref, Widget? _) {
          return SourcesPage(
            repository: ref.watch(catalogRepositoryProvider),
            diagnostics: ref.watch(sourceDiagnosticsProvider),
            probe: SourceProbe(ref.watch(contentSessionProvider)),
            indexUrl: ref.watch(catalogIndexUrlProvider),
            onSetIndex: (String url) async {
              await ref.read(settingsProvider.notifier).apply(
                    (AppSettings s) => s.copyWith(catalogIndexUrl: url),
                  );
              ref.read(catalogIndexUrlProvider.notifier).state = url;
            },
          );
        }),
        routeSettings,
      );
    }

    final ({String sourceId, String workId, String chapterId})? gallery = ParkRoutes.parseGallery(path);
    if (gallery != null) {
      return _parkPage(
        Consumer(builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final ContentSession session = ref.watch(contentSessionProvider);
          return FutureBuilder<ChapterContent>(
            future: session.loadChapter(gallery.sourceId, gallery.chapterId),
            builder: (BuildContext context, AsyncSnapshot<ChapterContent> snapshot) {
              if (!snapshot.hasData) {
                return const Scaffold(body: Center(child: CircularProgressIndicator()));
              }
              final ChapterPayload payload = snapshot.data!.payload;
              final List<ComicPage> pages = payload is ComicPayload ? payload.pages : const <ComicPage>[];
              return ImageGalleryPage(
                title: snapshot.data!.chapter.title,
                pages: pages,
                onBack: () => Navigator.of(context).pop(),
                onSave: (int index) async {
                  final ComicPage page = pages[index];
                  try {
                    final String path = await ImageSaver().save(
                      url: page.url,
                      headers: page.headers?.map((String k, Object? v) => MapEntry<String, String>(k, '${v ?? ''}')),
                      fileName: '${gallery.sourceId}_${gallery.workId}_${gallery.chapterId}_${index + 1}.jpg',
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text('已保存：$path')));
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(content: Text('保存失败，检查网络或图片地址')));
                  }
                },
              );
            },
          );
        }),
        routeSettings,
      );
    }

    // 内容栈：详情 / 阅读器是全屏页，不在底部导航内。
    final ({String sourceId, String workId})? work = ParkRoutes.parseWork(path);
    if (work != null) {
      return _parkPage(
        Consumer(builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final ContentSession session = ref.watch(contentSessionProvider);
          final WatchListRepository watchList = ref.watch(watchListRepositoryProvider);
          final List<Subscription> subs =
              ref.watch(subscriptionsProvider).valueOrNull ?? const <Subscription>[];
          final String subKey = '${work.sourceId}/${work.workId}';
          final bool subscribed = subs.any((Subscription x) => x.key == subKey);
          final List<LibraryEntry> favorites =
              ref.watch(favoritesProvider).valueOrNull ?? const <LibraryEntry>[];
          final bool favorited = favorites.any((LibraryEntry e) =>
              e.sourceId == work.sourceId && e.work.id == work.workId);
          return FutureBuilder<WorkDetail>(
            future: session.loadDetail(work.sourceId, work.workId),
            builder: (BuildContext context, AsyncSnapshot<WorkDetail> snapshot) {
              // 视频是一等媒体：详情页换成选集式，而不是漫画的章节列表。
              if (snapshot.hasData && snapshot.data!.work.mediaKind == MediaKind.video) {
                return VideoDetailPage(
                  session: session,
                  sourceId: work.sourceId,
                  workId: work.workId,
                  watchList: watchList,
                  onBack: () => Navigator.of(context).pop(),
                );
              }
              return WorkDetailPage(
                session: session,
                sourceId: work.sourceId,
                workId: work.workId,
                favorite: favorited,
                onToggleFavorite: (bool next) async {
                  final WorkDetail d =
                      await session.loadDetail(work.sourceId, work.workId);
                  final LibraryRepository lib = ref.read(libraryRepositoryProvider);
                  // 打开详情即落库：收藏/订阅都要有作品行可挂
                  await lib.remember(work.sourceId, d.work);
                  await lib.setFavorite(
                    LibraryKey(sourceId: work.sourceId, workId: work.workId),
                    favorite: next,
                  );
                  ref.invalidate(favoritesProvider);
                  ref.invalidate(recentProvider);
                },
                subscribed: subscribed,
                onDownloadChapter: (WorkDetail d, Chapter c) async {
                  final int pages = await ref
                      .read(downloadsProvider.notifier)
                      .downloadChapter(work.sourceId, d.work, c);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text(pages == 0
                          ? '这一章没有可下载的图片（小说/视频暂不支持）'
                          : '已加入下载：${c.title}（$pages 页）'),
                    ));
                },
                onToggleSubscribe: (bool next) async {
                  final SubscriptionsController c =
                      ref.read(subscriptionsProvider.notifier);
                  if (next) {
                    final WorkDetail d = await session.loadDetail(work.sourceId, work.workId);
                    await c.follow(work.sourceId, d.work, chapterCount: d.chapters.length);
                  } else {
                    await c.unfollow(subKey);
                  }
                },
                onBack: () => Navigator.of(context).pop(),
                onOpenReader: (WorkDetail detail, Chapter chapter) {
                  Navigator.of(context).pushNamed(
                    ParkRoutes.read(detail.sourceId, detail.work.id, chapter.id),
                  );
                },
                onOpenGallery: (Chapter chapter) {
                  Navigator.of(context).pushNamed(
                    ParkRoutes.gallery(work.sourceId, work.workId, chapter.id),
                  );
                },
              );
            },
          );
        }),
        routeSettings,
      );
    }
    final ({String sourceId, String workId, String chapterId})? read = ParkRoutes.parseRead(path);
    if (read != null) {
      return _parkPage(
        Consumer(builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final ContentSession session = ref.watch(contentSessionProvider);
          final Future<WorkDetail> detail = session.loadDetail(read.sourceId, read.workId);
          return FutureBuilder<WorkDetail>(
            future: detail,
            builder: (BuildContext context, AsyncSnapshot<WorkDetail> snapshot) {
              if (!snapshot.hasData) {
                return const Scaffold(body: Center(child: CircularProgressIndicator()));
              }
              final Chapter chapter = snapshot.data!.chapters.firstWhere(
                (Chapter c) => c.id == read.chapterId,
                orElse: () => snapshot.data!.chapters.first,
              );
              final WatchListRepository watchList = ref.watch(watchListRepositoryProvider);
              return ReaderRouter(
                session: session,
                sourceId: read.sourceId,
                workId: read.workId,
                chapter: chapter,
                onBack: () => Navigator.of(context).pop(),
                // 视频按秒落库（SPEC 8.3）：退出后续播从这里来。
                onProgress: (Chapter c, int position) {
                  // 无痕模式：不落任何阅读进度/历史
                  if (ref.read(settingsProvider).valueOrNull?.incognito ?? false) return;
                  if (snapshot.data!.work.mediaKind == MediaKind.video) {
                    watchList.recordProgress(
                      sourceId: read.sourceId,
                      workId: read.workId,
                      chapterId: c.id,
                      chapterTitle: c.title,
                      chapterIndex: c.index,
                      positionSec: position,
                      durationSec: c.count,
                    );
                  }
                },
                onChapterChanged: (Chapter next) {
                  Navigator.of(context).pushReplacementNamed(
                    ParkRoutes.read(read.sourceId, read.workId, next.id),
                  );
                },
              );
            },
          );
        }),
        routeSettings,
      );
    }

    ParkTab tab = ParkTab.discovery;
    SettingsSection? section;

    if (path == ParkRoutes.shelf) {
      tab = ParkTab.shelf;
    } else if (path == ParkRoutes.downloads) {
      tab = ParkTab.downloads;
    } else if (path.startsWith(ParkRoutes.settings)) {
      tab = ParkTab.settings;
      if (uri.pathSegments.length > 1) {
        section = SettingsSection.bySlug(uri.pathSegments[1]);
      }
    }

    // 显式参数优先于路径段（便于测试与代码内跳转）。
    final Object? arguments = routeSettings.arguments;
    if (arguments is ParkRouteArguments) {
      tab = arguments.tab ?? tab;
      section = arguments.settingsSection ?? section;
    } else if (arguments is SettingsSection) {
      section = arguments;
    }

    return _parkPage(
      ParkShell(initialTab: tab, initialSettingsSection: section),
      routeSettings,
    );
  }

  static Route<dynamic> _parkPage(Widget child, RouteSettings settings) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: ParkMotion.page,
      reverseTransitionDuration: ParkMotion.page,
      pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) =>
          child,
      transitionsBuilder: (BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget page) {
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: ParkMotion.pageCurve,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, ParkMotion.pageSlideFraction),
              end: Offset.zero,
            ).animate(curved),
            child: page,
          ),
        );
      },
    );
  }
}

/// 命名路由的类型化参数（`Navigator.pushNamed(context, name, arguments: …)`）。
class ParkRouteArguments {
  const ParkRouteArguments({this.tab, this.settingsSection});

  final ParkTab? tab;
  final SettingsSection? settingsSection;
}
