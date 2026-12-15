import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/park_app.dart';
import 'app/providers.dart';
import 'data/catalog/http_catalog_repository.dart';
import 'data/download/chapter_url_resolver.dart';
import 'data/download/http_range_transport.dart';
import 'data/download/lazy_transport.dart';
import 'data/fake/demo_content_session.dart';
import 'runtime/routing_content_session.dart';
import 'runtime/webview_source_engine.dart';
import 'data/drift/drift_subscriptions_repository.dart';
import 'data/drift/park_data_repositories.dart';
import 'domain/models/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 启动即打开真库：目录来自平台（应用私有目录，不依赖外部存储权限）。
  // 打不开（极少数损坏）时退回内存库，App 仍可用，只是本次不持久化。
  final LazyDownloadTransport transport = LazyDownloadTransport();
  final ParkDataRepositories? data = await _openRepositories(transport);
  // 源索引地址来自用户设置（App 不再自带源）；被 --dart-define 预置时以设置优先。
  String indexUrl = const String.fromEnvironment('PARK_CATALOG_INDEX', defaultValue: '');
  if (data != null) {
    try {
      final AppSettings settings = await data.settings.load();
      if (settings.catalogIndexUrl.trim().isNotEmpty) {
        indexUrl = settings.catalogIndexUrl.trim();
      }
    } catch (_) {
      // 读设置失败就用 dart-define / 空
    }
  }

  // 真实下载传输 + 内容会话：两者共用同一个会话实例（同一套源运行时）。
  RoutingContentSession? session;
  if (data != null && _scriptsDir != null) {
    final HttpCatalogRepository catalog = HttpCatalogRepository(
      indexUrl: indexUrl,
      scriptsDir: Directory(_scriptsDir!),
    );
    session = RoutingContentSession(
      demoSession: DemoContentSession(),
      catalog: catalog,
      engineFactory: () => WebViewSourceEngine(),
    );
    final ChapterUrlResolver resolver = ChapterUrlResolver(session);
    transport.delegate = HttpRangeTransport(resolver: resolver.resolve);
  }

  runApp(
    ProviderScope(
      overrides: <Override>[
        if (session != null) contentSessionProvider.overrideWithValue(session),
        if (data != null) ...<Override>[
          libraryRepositoryProvider.overrideWithValue(data.library),
          progressRepositoryProvider.overrideWithValue(data.progress),
          downloadsRepositoryProvider.overrideWithValue(data.downloads),
          settingsRepositoryProvider.overrideWithValue(data.settings),
          sourcesRepositoryProvider.overrideWithValue(data.sources),
          subscriptionsRepositoryProvider
              .overrideWithValue(DriftSubscriptionsRepository(data.db)),
          persistentStorageProvider.overrideWithValue(true),
        ],
        // 源脚本目录即使回退内存库也要有（否则装源写到临时目录，重启即丢）
        if (_scriptsDir != null) scriptsDirProvider.overrideWithValue(_scriptsDir!),
        // 源索引地址：默认空（App 不再自带源，仓库里也不放域名）。
        // 用户在「源与插件」里填，或构建时 --dart-define=PARK_CATALOG_INDEX=... 预置。
        catalogIndexUrlProvider.overrideWith((Ref ref) => indexUrl),
      ],
      child: const ParkApp(),
    ),
  );
}

/// 源脚本落盘目录（Venera 源安装到这里）；在打开真库时确定。
String? _scriptsDir;

Future<ParkDataRepositories?> _openRepositories(LazyDownloadTransport transport) async {
  try {
    final Directory support = await getApplicationSupportDirectory();
    final Directory downloads = Directory('${support.path}/downloads');
    final Directory backups = Directory('${support.path}/backups');
    final Directory cache = Directory('${support.path}/cache');
    final Directory sources = Directory('${support.path}/sources');
    for (final Directory d in <Directory>[downloads, backups, cache, sources]) {
      if (!d.existsSync()) d.createSync(recursive: true);
    }
    _scriptsDir = sources.path;
    return await ParkDataRepositories.openWithFile(
      dbPath: '${support.path}/park.db',
      downloadDir: downloads,
      backupDir: backups,
      cacheDir: cache,
      // 先在库里占位；读到索引地址后由 main 注入真实 HTTP 传输（见下）。
      transport: transport,
    );
  } catch (error, stack) {
    debugPrint('[park] 打开数据库失败，退回内存库：$error\n$stack');
    return null;
  }
}
