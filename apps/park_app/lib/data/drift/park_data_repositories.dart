/// 装配入口：一次给齐四个 drift 仓库 + 下载仓库（Composition Root 只需要这一行）。
///
/// 依赖方向保持单向：`lib/app`（装配）→ 本文件 → `park_data` / `domain`。
/// 所有外部输入（db 路径、备份/缓存/下载目录、传输层、时钟）都由构造注入，
/// 所以测试可以直接换内存库与临时目录，不碰真实路径。
library;

import 'dart:io';

import 'package:park_data/park_data.dart';

import '../../domain/repositories/downloads_repository.dart';
import '../../domain/repositories/library_repository.dart';
import '../../domain/repositories/progress_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/sources_repository.dart';
import '../download/download_transport.dart';
import 'drift_downloads_repository.dart';
import 'drift_library_repository.dart';
import 'drift_progress_repository.dart';
import 'drift_settings_repository.dart';
import 'drift_sources_repository.dart';
import 'park_database_file.dart';

class ParkDataRepositories {
  ParkDataRepositories({
    required this.db,
    required Directory downloadDir,
    required DownloadTransport transport,
    Directory? backupDir,
    Directory? cacheDir,
    int Function()? clock,
  })  : sources = DriftSourcesRepository(db, clock: clock),
        library = DriftLibraryRepository(db, clock: clock),
        progress = DriftProgressRepository(db, clock: clock),
        settings = DriftSettingsRepository(
          db,
          backupDir: backupDir,
          cacheDir: cacheDir,
          clock: clock,
        ),
        downloads = DriftDownloadsRepository(
          db,
          transport: transport,
          outputDir: downloadDir,
          clock: clock,
        );

  final ParkDatabase db;
  final SourcesRepository sources;
  final LibraryRepository library;
  final ProgressRepository progress;
  final SettingsRepository settings;
  final DownloadsRepository downloads;

  /// 打开（或创建）磁盘库并装配。
  static Future<ParkDataRepositories> openWithFile({
    required String dbPath,
    required Directory downloadDir,
    required DownloadTransport transport,
    Directory? backupDir,
    Directory? cacheDir,
    int Function()? clock,
    void Function(String message)? log,
  }) async {
    final ParkDatabase db = await openParkDatabaseFile(dbPath, log: log);
    return ParkDataRepositories(
      db: db,
      downloadDir: downloadDir,
      transport: transport,
      backupDir: backupDir,
      cacheDir: cacheDir,
      clock: clock,
    );
  }

  /// 内存库（测试 / 预览）。
  static ParkDataRepositories inMemory({
    required Directory downloadDir,
    required DownloadTransport transport,
    Directory? backupDir,
    Directory? cacheDir,
    int Function()? clock,
  }) {
    return ParkDataRepositories(
      db: openInMemoryParkDatabase(),
      downloadDir: downloadDir,
      transport: transport,
      backupDir: backupDir,
      cacheDir: cacheDir,
      clock: clock,
    );
  }

  Future<void> close() => db.close();
}
