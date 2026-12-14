import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/park_app.dart';
import 'app/repository_providers.dart';
import 'data/download/download_transport.dart';
import 'data/drift/drift_subscriptions_repository.dart';
import 'data/drift/park_data_repositories.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 启动即打开真库：目录来自平台（应用私有目录，不依赖外部存储权限）。
  // 打不开（极少数损坏）时退回内存库，App 仍可用，只是本次不持久化。
  final ParkDataRepositories? data = await _openRepositories();

  runApp(
    ProviderScope(
      overrides: <Override>[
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
        // 用户的源索引地址用 --dart-define=PARK_CATALOG_INDEX=... 注入（构建参数，不进源码）。
        // 没注入时为空字符串 → 仓库直接用打包的离线快照，壳代码里不出现任何域名（SPEC 18.2）。
        catalogIndexUrlProvider.overrideWithValue(
          const String.fromEnvironment('PARK_CATALOG_INDEX', defaultValue: ''),
        ),
      ],
      child: const ParkApp(),
    ),
  );
}

/// 源脚本落盘目录（Venera 源安装到这里）；在打开真库时确定。
String? _scriptsDir;

Future<ParkDataRepositories?> _openRepositories() async {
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
      // 演示阶段用本地假传输；接真实网络时换成 Dio/HttpClient 实现。
      transport: FakeDownloadTransport(),
    );
  } catch (error, stack) {
    debugPrint('[park] 打开数据库失败，退回内存库：$error\n$stack');
    return null;
  }
}
