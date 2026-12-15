import 'dart:async';

import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/download_task.dart';
import '../../domain/models/failure_copy.dart';
import '../../domain/models/library_entry.dart';
import '../../domain/models/reading_progress.dart';
import '../../domain/repositories/downloads_repository.dart';
import '../../domain/repositories/library_repository.dart';
import '../../domain/repositories/progress_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import 'seed_data.dart';

/// 内存仓库的公共延迟：模拟一次 IO，让骨架屏 / 加载态在预览里真的出现。
const Duration kFakeLatency = Duration(milliseconds: 40);

Future<void> _wait(Duration latency) =>
    latency == Duration.zero ? Future<void>.value() : Future<void>.delayed(latency);

/// 内存书架仓库。
class FakeLibraryRepository implements LibraryRepository {
  FakeLibraryRepository({
    List<LibraryEntry>? entries,
    this.latency = kFakeLatency,
  }) : _entries = List<LibraryEntry>.of(entries ?? SeedData.library());

  final List<LibraryEntry> _entries;
  final Duration latency;

  @override
  Future<List<LibraryEntry>> favorites() async {
    await _wait(latency);
    return _entries.where((LibraryEntry e) => e.favorite).toList(growable: false);
  }

  @override
  Future<List<LibraryEntry>> recent({int limit = 20}) async {
    await _wait(latency);
    final List<LibraryEntry> read = _entries
        .where((LibraryEntry e) => e.lastReadAt != null)
        .toList();
    read.sort((LibraryEntry a, LibraryEntry b) =>
        b.lastReadAt!.compareTo(a.lastReadAt!));
    return read.take(limit).toList(growable: false);
  }

  @override
  Future<LibraryEntry?> find(LibraryKey key) async {
    await _wait(latency);
    for (final LibraryEntry entry in _entries) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  @override
  Future<void> remember(String sourceId, Work work) async {
    await _wait(latency);
    if (_entries.any((LibraryEntry e) => e.key == LibraryKey(sourceId: sourceId, workId: work.id))) {
      return;
    }
    _entries.add(LibraryEntry(sourceId: sourceId, work: work));
  }

  @override
  Future<List<String>> groups() async {
    await _wait(latency);
    final List<String> out = <String>[];
    for (final LibraryEntry entry in _entries) {
      final String? g = entry.groupId;
      if (g != null && g.isNotEmpty && !out.contains(g)) out.add(g);
    }
    return out;
  }

  @override
  Future<void> setGroup(LibraryKey key, String? groupId) async {
    await _wait(latency);
    final int index = _entries.indexWhere((LibraryEntry e) => e.key == key);
    if (index < 0) throw StateError('作品不在书架上：${key.workId}');
    _entries[index] = _entries[index].copyWith(
      groupId: groupId,
      clearGroup: groupId == null || groupId.isEmpty,
    );
  }

  @override
  Future<void> setFavorite(LibraryKey key, {required bool favorite}) async {
    await _wait(latency);
    final int index = _entries.indexWhere((LibraryEntry e) => e.key == key);
    if (index < 0) return;
    _entries[index] = _entries[index].copyWith(favorite: favorite);
  }
}

/// 内存历史仓库。
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({
    List<ReadingProgress>? entries,
    this.latency = kFakeLatency,
  }) : _entries = List<ReadingProgress>.of(entries ?? SeedData.history());

  final List<ReadingProgress> _entries;
  final Duration latency;

  @override
  Future<List<ReadingProgress>> history() async {
    await _wait(latency);
    final List<ReadingProgress> sorted = List<ReadingProgress>.of(_entries)
      ..sort((ReadingProgress a, ReadingProgress b) =>
          b.updatedAt.compareTo(a.updatedAt));
    return sorted;
  }

  @override
  Future<void> clearHistory() async {
    await _wait(latency);
    _entries.clear();
  }

  @override
  Future<void> record(ReadingProgress progress) async {
    await _wait(latency);
    final int index = _entries.indexWhere((ReadingProgress p) =>
        p.work.id == progress.work.id && p.sourceId == progress.sourceId);
    if (index < 0) {
      _entries.add(progress);
    } else {
      _entries[index] = progress;
    }
  }
}

/// 内存下载仓库（假状态机：暂停 / 重试只改状态，不真的传数据）。
class FakeDownloadsRepository implements DownloadsRepository {
  FakeDownloadsRepository({
    List<DownloadTask>? tasks,
    this.latency = kFakeLatency,
  }) : _tasks = List<DownloadTask>.of(tasks ?? _seedTasks());

  final List<DownloadTask> _tasks;
  final Duration latency;
  int _seq = 0;

  static List<DownloadTask> _seedTasks() => <DownloadTask>[
        DownloadTask(
          id: 'task-running',
          sourceId: SeedData.comicSource,
          work: SeedData.deepSpace,
          chapterLabel: '第 12 话 静默区',
          done: 6,
          total: 20,
          stage: DownloadStage.running,
          createdAt: SeedData.now.subtract(const Duration(minutes: 12)),
        ),
        DownloadTask(
          id: 'task-completed',
          sourceId: SeedData.novelSource,
          work: SeedData.mistHarbor,
          chapterLabel: '第 3 章 潮汐线',
          done: 24,
          total: 24,
          stage: DownloadStage.completed,
          createdAt: SeedData.now.subtract(const Duration(hours: 6)),
        ),
        DownloadTask(
          id: 'task-failed',
          sourceId: SeedData.videoSource,
          work: SeedData.mountainSea,
          chapterLabel: '第 3 集 礁石',
          done: 2,
          total: 16,
          stage: DownloadStage.failed,
          createdAt: SeedData.now.subtract(const Duration(days: 1)),
          failureHint: FailureCopy.downloadFailed,
        ),
      ];

  @override
  Future<List<DownloadTask>> load() async {
    await _wait(latency);
    return List<DownloadTask>.unmodifiable(_tasks);
  }

  @override
  Future<DownloadTask> enqueue(
    LibraryEntry entry, {
    required String chapterLabel,
    int totalUnits = 20,
    String? chapterId,
  }) async {
    await _wait(latency);
    _seq += 1;
    final DownloadTask task = DownloadTask(
      id: 'task-local-$_seq',
      sourceId: entry.sourceId,
      work: entry.work,
      chapterLabel: chapterLabel,
      done: 0,
      total: totalUnits,
      stage: DownloadStage.running,
      createdAt: SeedData.now,
    );
    _tasks.insert(0, task);
    return task;
  }

  @override
  Future<void> pause(String taskId) async => _patch(
        taskId,
        (DownloadTask t) => t.stage == DownloadStage.running
            ? t.copyWith(stage: DownloadStage.paused)
            : t,
      );

  @override
  Future<void> resume(String taskId) async => _patch(
        taskId,
        (DownloadTask t) => t.stage == DownloadStage.paused
            ? t.copyWith(stage: DownloadStage.running)
            : t,
      );

  @override
  Future<void> retry(String taskId) async => _patch(
        taskId,
        (DownloadTask t) => t.stage == DownloadStage.failed
            ? t.copyWith(stage: DownloadStage.running, clearFailure: true)
            : t,
      );

  @override
  Future<void> clearCompleted() async {
    await _wait(latency);
    _tasks.removeWhere((DownloadTask t) => t.stage == DownloadStage.completed);
  }

  @override
  Future<void> clearFailed() async {
    await _wait(latency);
    _tasks.removeWhere((DownloadTask t) => t.stage == DownloadStage.failed);
  }

  Future<void> _patch(
    String taskId,
    DownloadTask Function(DownloadTask task) update,
  ) async {
    await _wait(latency);
    final int index = _tasks.indexWhere((DownloadTask t) => t.id == taskId);
    if (index < 0) return;
    _tasks[index] = update(_tasks[index]);
  }
}

/// 内存设置仓库：记住最后一次保存的值，供设置页断言「改了之后确实落库」。
class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository({
    AppSettings? initial,
    DateTime? backupAt,
    this.latency = kFakeLatency,
    this.cacheBytes = 42 * 1024 * 1024,
  })  : _settings = initial ?? const AppSettings(),
        _lastBackupAt = backupAt;

  AppSettings _settings;
  DateTime? _lastBackupAt;
  final Duration latency;

  /// 每次清理缓存释放的字节数（预览用固定值）。
  int cacheBytes;

  /// 已保存次数，测试用来断言持久化真的发生。
  int saveCount = 0;

  /// 当前保存的值（测试断言用）。
  AppSettings get settings => _settings;

  @override
  Future<AppSettings> load() async {
    await _wait(latency);
    return _settings;
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _wait(latency);
    _settings = settings;
    saveCount += 1;
  }

  @override
  String? get backupPath => null;

  @override
  Future<DateTime?> lastBackupAt() async {
    await _wait(latency);
    return _lastBackupAt;
  }

  @override
  Future<DateTime> createBackup() async {
    await _wait(latency);
    _lastBackupAt = SeedData.now;
    return SeedData.now;
  }

  @override
  Future<AppSettings> restoreBackupFromFile(String path) async {
    await _wait(latency);
    restoredFiles.add(path);
    return _settings;
  }

  /// 测试断言：从文件恢复被调用过哪些路径。
  final List<String> restoredFiles = <String>[];

  @override
  Future<AppSettings> restoreBackup() async {
    await _wait(latency);
    return _settings;
  }

  @override
  Future<int> clearCache() async {
    await _wait(latency);
    final int freed = cacheBytes;
    cacheBytes = 0;
    return freed;
  }
}
