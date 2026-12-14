/// 下载队列：状态机 + 落库 + 断点续传 + 完成后导出 CBZ。
///
/// 状态取值落在 `park_data.downloads.state`（9.1 没有 CHECK，宿主自己定义）：
/// `queued` → `running` → `done` / `failed`，`paused` 可在 `queued`/`running` 之间进出。
/// 进程被杀（16 章 Doze）后，[recover] 把 `running` 清回 `queued`，
/// 已下字节与页文件留在临时目录里，[pump] 从断点接着下。
///
/// 表里只有 `bytes`（已下字节）而没有 done/total 两个计数，所以：
/// - **total** 取 `chapters.count`（该章条目数 = 页数，9.1 原生语义）；
/// - **done** 由临时目录里已完整的单元文件数得到（每个单元 `unitSizeBytes` 字节）。
/// 这样原有列都被如实使用，不需要额外表。
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:park_data/park_data.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/download_task.dart';
import '../../domain/models/failure_copy.dart';
import '../drift/work_mapping.dart';
import 'cbz_exporter.dart';
import 'download_transport.dart';

/// `downloads.state` 的取值。
abstract final class DownloadStates {
  static const String queued = 'queued';
  static const String running = 'running';
  static const String paused = 'paused';
  static const String done = 'done';
  static const String failed = 'failed';
}

/// 一个单元最多试几次（含首次），超了就整条任务记失败、等用户重试。
const int kMaxUnitAttempts = 3;

/// 临时页目录名（放在下载输出目录下，卸载 App 时不残留到公共目录）。
const String kPendingDirName = '.pending';

class DownloadQueue {
  DownloadQueue({
    required ParkDatabase db,
    required this.transport,
    required Directory outputDir,
    int Function()? clock,
    this.exporter = const CbzExporter(),
    Directory? tempDir,
    this.maxUnitAttempts = kMaxUnitAttempts,
  })  : _db = db,
        _dao = ParkDao(db, clock: clock),
        _outputDir = outputDir,
        _tempRoot = tempDir ?? Directory('${outputDir.path}/$kPendingDirName');

  final ParkDatabase _db;
  final ParkDao _dao;
  final DownloadTransport transport;
  final Directory _outputDir;
  final CbzExporter exporter;
  final Directory _tempRoot;
  final int maxUnitAttempts;

  /// 正在跑的一轮（`pump` 是单飞：重复调用共享同一个 future）。
  Future<void>? _pump;

  // ── 读 ───────────────────────────────────────────────────────────────────

  /// 进程重启后把被掐断的 `running` 清回 `queued`（16 章「Doze / 后台」）。
  Future<void> recover() async {
    await (_db.update(_db.downloads)
          ..where((Downloads t) => t.state.equals(DownloadStates.running)))
        .write(DownloadsCompanion(
      state: const Value<String>(DownloadStates.queued),
      updatedAt: Value<int>(_dao.nowMs()),
    ));
  }

  /// 全部任务，按创建顺序（自增 id 升序）。
  Future<List<DownloadTask>> tasks() async {
    final List<DownloadRow> rows = await (_db.select(_db.downloads)
          ..orderBy([(Downloads t) => OrderingTerm.asc(t.id)]))
        .get();
    final List<DownloadTask> out = <DownloadTask>[];
    for (final DownloadRow row in rows) {
      final DownloadTask? task = await _toTask(row);
      if (task != null) out.add(task);
    }
    return out;
  }

  /// 单条任务；不存在返回 `null`。
  Future<DownloadTask?> taskOf(String taskId) async {
    final DownloadRow? row = await _rowOf(_idOf(taskId));
    return row == null ? null : _toTask(row);
  }

  // ── 写 ───────────────────────────────────────────────────────────────────

  /// 入队一章节。同 (作品, 章节键) 重复入队只会复用同一个任务行。
  Future<DownloadTask> enqueue({
    required String sourceId,
    required Work work,
    required String chapterLabel,
    required String chapterKey,
    int totalUnits = 20,
    bool autoStart = true,
  }) async {
    final int now = _dao.nowMs();
    final int workId = await _dao.upsertWork(
      workUpsertOf(work, sourceId: sourceId, updatedAt: now),
    );

    // 章节记录承载「标签 + 总单元数」：表里没有 label/total 列，但 chapters 有。
    final List<ChapterRow> chapters = await _dao.listChapters(workId);
    final int chapterIndex = chapters.isEmpty ? 1 : chapters.last.index + 1;
    final String chapterRemoteId = 'dl:$chapterKey';
    await _dao.upsertChapters(workId, <ChapterUpsert>[
      ChapterUpsert(
        remoteId: chapterRemoteId,
        index: chapterIndex,
        title: chapterLabel,
        count: totalUnits,
        updatedAt: now,
      ),
    ]);
    final ChapterRow chapter = (await _dao.listChapters(workId))
        .firstWhere((ChapterRow c) => c.remoteId == chapterRemoteId);

    final DownloadRow? existing = await (_db.select(_db.downloads)
          ..where((Downloads t) =>
              t.workId.equals(workId) & t.chapterId.equals(chapter.id)))
        .getSingleOrNull();
    if (existing != null) {
      if (autoStart) _schedulePump();
      return (await _toTask(existing))!;
    }

    final int taskId = await _db.into(_db.downloads).insert(
          DownloadsCompanion.insert(
            workId: workId,
            chapterId: Value<int>(chapter.id),
            state: DownloadStates.queued,
            bytes: const Value<int>(0),
            updatedAt: now,
          ),
        );
    if (autoStart) _schedulePump();
    return (await taskOf('$taskId'))!;
  }

  /// 暂停：`queued` / `running` → `paused`（已下字节与页文件都留着）。
  Future<void> pause(String taskId) async {
    final int id = _idOf(taskId);
    final DownloadRow? row = await _rowOf(id);
    if (row == null) return;
    if (row.state != DownloadStates.queued &&
        row.state != DownloadStates.running) {
      return;
    }
    await _write(id, state: DownloadStates.paused);
  }

  /// 继续：`paused` → `queued`，从断点接着下。
  Future<void> resume(String taskId, {bool autoStart = true}) async {
    final int id = _idOf(taskId);
    final DownloadRow? row = await _rowOf(id);
    if (row == null || row.state != DownloadStates.paused) return;
    await _write(id, state: DownloadStates.queued);
    if (autoStart) _schedulePump();
  }

  /// 重试：`failed` → `queued`，**进度不清零**（页文件还在，从断点续）。
  Future<void> retry(String taskId, {bool autoStart = true}) async {
    final int id = _idOf(taskId);
    final DownloadRow? row = await _rowOf(id);
    if (row == null || row.state != DownloadStates.failed) return;
    await _write(id, state: DownloadStates.queued, clearError: true);
    if (autoStart) _schedulePump();
  }

  /// 取消：删任务行 + 删临时页（已导出产物与收藏都不动）。
  Future<void> cancel(String taskId) async {
    final int id = _idOf(taskId);
    await (_db.delete(_db.downloads)..where((Downloads t) => t.id.equals(id)))
        .go();
    await _deleteDir(_taskDir(id));
  }

  /// 清理已完成（只删任务行，导出文件与收藏不动）。
  Future<void> clearCompleted() async {
    await (_db.delete(_db.downloads)
          ..where((Downloads t) => t.state.equals(DownloadStates.done)))
        .go();
  }

  /// 清理失败任务（连临时页一起删）。
  Future<void> clearFailed() async {
    final List<DownloadRow> failed = await (_db.select(_db.downloads)
          ..where((Downloads t) => t.state.equals(DownloadStates.failed)))
        .get();
    for (final DownloadRow row in failed) {
      await _deleteDir(_taskDir(row.id));
    }
    await (_db.delete(_db.downloads)
          ..where((Downloads t) => t.state.equals(DownloadStates.failed)))
        .go();
  }

  // ── 执行 ─────────────────────────────────────────────────────────────────

  /// 跑一轮：把所有 `queued` 任务串行处理完。可重入（共享同一轮）。
  Future<void> pump() {
    final Future<void>? running = _pump;
    if (running != null) return running;
    final Future<void> future = _pumpAll().whenComplete(() {
      _pump = null;
      // 收尾时再看一眼：这一轮结束瞬间新入队的任务别被漏掉。
      unawaited(_resumeIfPending());
    });
    _pump = future;
    return future;
  }

  /// 等待当前这一轮（没有在跑就立即返回）。
  Future<void> get idle async {
    final Future<void>? running = _pump;
    if (running != null) await running;
  }

  void _schedulePump() {
    // 入队/继续/重试后自动开跑，但不阻塞调用方。
    unawaited(pump());
  }

  Future<void> _resumeIfPending() async {
    try {
      final DownloadRow? pending = await (_db.select(_db.downloads)
            ..where((Downloads t) => t.state.equals(DownloadStates.queued))
            ..limit(1))
          .getSingleOrNull();
      if (pending != null) _schedulePump();
    } catch (_) {
      // 库已关（退出/测试收尾）：安静结束，不抛出未处理异步错误。
    }
  }

  Future<void> _pumpAll() async {
    while (true) {
      final DownloadRow? next = await (_db.select(_db.downloads)
            ..where((Downloads t) => t.state.equals(DownloadStates.queued))
            ..orderBy([(Downloads t) => OrderingTerm.asc(t.id)])
            ..limit(1))
          .getSingleOrNull();
      if (next == null) return;
      try {
        await _run(next);
      } catch (_) {
        // 单个任务里的意外错误（磁盘满、路径不可写…）只让这条失败，不卡住队列。
        await _fail(next.id, FailureCopy.downloadFailed);
      }
    }
  }

  Future<void> _run(DownloadRow row) async {
    await _write(row.id, state: DownloadStates.running, clearError: true);

    final WorkRow? work = await (_db.select(_db.works)
          ..where((Works t) => t.id.equals(row.workId)))
        .getSingleOrNull();
    final ChapterRow? chapter = row.chapterId == null
        ? null
        : await (_db.select(_db.chapters)
              ..where((Chapters t) => t.id.equals(row.chapterId!)))
            .getSingleOrNull();
    if (work == null || chapter == null) {
      await _fail(row.id, FailureCopy.downloadFailed);
      return;
    }

    final int total = chapter.count ?? 0;
    if (total <= 0) {
      await _fail(row.id, FailureCopy.downloadFailed);
      return;
    }

    final Directory dir = _taskDir(row.id);
    await dir.create(recursive: true);
    int bytes = await _bytesOnDisk(dir);

    // 断点：跳过已经完整的单元。
    int unit = 0;
    while (unit < total && await _isUnitComplete(dir, unit)) {
      unit++;
    }

    while (unit < total) {
      // 用户暂停/取消：状态不再 running 就退出，别把已下的丢掉。
      final String? state = await _stateOf(row.id);
      if (state != DownloadStates.running) return;

      if (!await _downloadUnit(row.id, chapter.remoteId, unit, dir)) {
        // 失败已经写进 error 列，交回用户重试。
        return;
      }
      bytes = await _bytesOnDisk(dir);
      await _write(row.id, bytes: bytes);
      unit++;
    }

    final File cbz = await exporter.export(
      workTitle: work.title,
      chapterTitle: chapter.title,
      pages: <File>[for (int i = 0; i < total; i++) _unitFile(dir, i)],
      outputDir: _outputDir,
      modified: DateTime.fromMillisecondsSinceEpoch(_dao.nowMs()),
    );
    await _write(
      row.id,
      state: DownloadStates.done,
      bytes: bytes,
      path: cbz.path,
      clearError: true,
    );
    await _deleteDir(dir);
  }

  /// 下一个单元，带「断点续传 + 有限重试」。返回是否成功。
  Future<bool> _downloadUnit(
    int taskId,
    String chapterKey,
    int unit,
    Directory dir,
  ) async {
    final File part = _unitFile(dir, unit);
    int attempts = 0;
    while (true) {
      final int have = await part.exists() ? await part.length() : 0;
      try {
        final TransportChunk chunk =
            await transport.fetchUnit(chapterKey, unit, fromByte: have);
        if (chunk.bytes.isNotEmpty) {
          await part.writeAsBytes(chunk.bytes, mode: FileMode.append, flush: true);
        }
        final int now = await part.exists() ? await part.length() : 0;
        if (chunk.complete || now >= transport.unitSizeBytes) return true;
        // 传输没报错但给不满：算一次失败尝试，避免无限循环。
        attempts++;
        if (attempts >= maxUnitAttempts) {
          await _fail(taskId, FailureCopy.downloadFailed);
          return false;
        }
      } on DownloadTransportFailure catch (error) {
        attempts++;
        if (attempts >= maxUnitAttempts) {
          await _fail(taskId, error.message);
          return false;
        }
      }
    }
  }

  // ── 内部工具 ─────────────────────────────────────────────────────────────

  Future<DownloadTask?> _toTask(DownloadRow row) async {
    final WorkRow? work = await (_db.select(_db.works)
          ..where((Works t) => t.id.equals(row.workId)))
        .getSingleOrNull();
    if (work == null) return null;
    final ChapterRow? chapter = row.chapterId == null
        ? null
        : await (_db.select(_db.chapters)
              ..where((Chapters t) => t.id.equals(row.chapterId!)))
            .getSingleOrNull();
    final int total = chapter?.count ?? 0;
    // 完成态：临时页已清掉，直接按总单元数报满；其他态数已完整的单元文件。
    final int done = row.state == DownloadStates.done
        ? total
        : await _completeUnits(_taskDir(row.id), total);
    return DownloadTask(
      id: '${row.id}',
      sourceId: work.sourceId,
      work: workFromRow(work),
      chapterLabel: chapter?.title ?? '',
      done: done,
      total: total,
      stage: _stageOf(row.state),
      // downloads 没有 created_at 列，用 updated_at 近似「最近一次变化的时间」。
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt),
      failureHint: row.error,
    );
  }

  DownloadStage _stageOf(String state) {
    switch (state) {
      case DownloadStates.paused:
        return DownloadStage.paused;
      case DownloadStates.done:
        return DownloadStage.completed;
      case DownloadStates.failed:
        return DownloadStage.failed;
      default:
        return DownloadStage.running;
    }
  }

  Future<int> _completeUnits(Directory dir, int total) async {
    if (!await dir.exists()) return 0;
    int done = 0;
    for (int unit = 0; unit < total; unit++) {
      if (await _isUnitComplete(dir, unit)) {
        done++;
      } else {
        break;
      }
    }
    return done;
  }

  Future<int> _bytesOnDisk(Directory dir) async {
    if (!await dir.exists()) return 0;
    int total = 0;
    await for (final FileSystemEntity entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.part')) {
        total += await entity.length();
      }
    }
    return total;
  }

  Future<bool> _isUnitComplete(Directory dir, int unit) async {
    final File part = _unitFile(dir, unit);
    if (!await part.exists()) return false;
    return await part.length() >= transport.unitSizeBytes;
  }

  File _unitFile(Directory dir, int unit) =>
      File('${dir.path}/${'$unit'.padLeft(4, '0')}.part');

  Directory _taskDir(int taskId) => Directory('${_tempRoot.path}/$taskId');

  Future<void> _deleteDir(Directory dir) async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<String?> _stateOf(int taskId) async {
    final DownloadRow? row = await _rowOf(taskId);
    return row?.state;
  }

  Future<DownloadRow?> _rowOf(int taskId) async {
    return (_db.select(_db.downloads)
          ..where((Downloads t) => t.id.equals(taskId)))
        .getSingleOrNull();
  }

  Future<void> _write(
    int taskId, {
    String? state,
    int? bytes,
    String? path,
    String? error,
    bool clearError = false,
  }) async {
    await (_db.update(_db.downloads)
          ..where((Downloads t) => t.id.equals(taskId)))
        .write(DownloadsCompanion(
      state: state == null ? const Value<String>.absent() : Value<String>(state),
      bytes: bytes == null ? const Value<int>.absent() : Value<int>(bytes),
      path: path == null ? const Value<String?>.absent() : Value<String?>(path),
      error: clearError
          ? const Value<String?>(null)
          : (error == null ? const Value<String?>.absent() : Value<String?>(error)),
      updatedAt: Value<int>(_dao.nowMs()),
    ));
  }

  Future<void> _fail(int taskId, String message) async {
    await _write(taskId, state: DownloadStates.failed, error: message);
  }

  int _idOf(String taskId) => int.parse(taskId);
}
