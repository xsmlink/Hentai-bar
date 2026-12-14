import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/download/download_queue.dart';
import 'package:park_app/data/download/download_transport.dart';
import 'package:park_app/data/drift/drift_downloads_repository.dart';
import 'package:park_app/data/drift/park_data_repositories.dart';
import 'package:park_app/data/drift/park_database_file.dart';
import 'package:park_app/domain/models/download_task.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_data/park_data.dart';

import 'support.dart';

/// 下载状态机：入队 / 暂停 / 继续 / 取消 / 重试 / 断点续传 / 重启恢复。
void main() {
  configureDriftForTests();

  const int unitSize = 512;
  const int totalUnits = 3;

  late Directory temp;
  late ParkDatabase db;

  setUp(() async {
    temp = await createTempDir('queue');
    db = openInMemoryParkDatabase();
  });

  tearDown(() async {
    await db.close();
    await deleteTempDir(temp);
  });

  Directory outputDir([String name = 'downloads']) =>
      Directory('${temp.path}/$name');

  DownloadQueue queueWith(
    DownloadTransport transport, {
    int maxUnitAttempts = kMaxUnitAttempts,
    Directory? dir,
  }) {
    return DownloadQueue(
      db: db,
      transport: transport,
      outputDir: dir ?? outputDir(),
      clock: fixedClock,
      maxUnitAttempts: maxUnitAttempts,
    );
  }

  Future<DownloadTask> enqueue(DownloadQueue queue) {
    return queue.enqueue(
      sourceId: kSourceId,
      work: comicWork(),
      chapterLabel: '第 12 话 静默区',
      chapterKey: 'w-deep-space|第 12 话 静默区',
      totalUnits: totalUnits,
      autoStart: false,
    );
  }

  /// 数一下 zip 中央目录里的条目数（CBZ 必须是合法 zip）。
  int zipEntryCount(Uint8List bytes) {
    final ByteData data = ByteData.sublistView(bytes);
    final int eocd = bytes.length - 22;
    expect(data.getUint32(eocd, Endian.little), 0x06054b50,
        reason: '找不到 EOCD，导出的不是 zip');
    return data.getUint16(eocd + 10, Endian.little);
  }

  test('入队 → 跑完 → 状态与产物', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask queued = await enqueue(queue);
    expect(queued.stage, DownloadStage.running, reason: 'queued 归「进行中」');
    expect(queued.done, 0);
    expect(queued.total, totalUnits);
    expect(queued.chapterLabel, '第 12 话 静默区');
    expect(queued.work.title, '深空拾荒者');

    await queue.pump();

    final List<DownloadTask> tasks = await queue.tasks();
    expect(tasks, hasLength(1));
    final DownloadTask done = tasks.single;
    expect(done.stage, DownloadStage.completed);
    expect(done.done, totalUnits);
    expect(done.total, totalUnits);
    expect(done.percent, 100);
    expect(done.failureHint, isNull);
    expect(done.id, queued.id);

    // 产物：CBZ 落在下载目录，文件名按 park_media 规范。
    final List<File> cbz = outputDir()
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.endsWith('.cbz'))
        .toList();
    expect(cbz, hasLength(1));
    expect(cbz.single.path, endsWith('深空拾荒者 - 第 12 话 静默区.cbz'));
    expect(zipEntryCount(await cbz.single.readAsBytes()), totalUnits);

    // 临时页目录清空。
    final Directory pending = Directory('${outputDir().path}/$kPendingDirName');
    expect(pending.existsSync() ? pending.listSync().isEmpty : true, isTrue);
  });

  test('暂停后不跑；继续后跑完', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask task = await enqueue(queue);
    await queue.pause(task.id);

    await queue.pump();
    expect((await queue.taskOf(task.id))!.stage, DownloadStage.paused);
    expect((await queue.taskOf(task.id))!.done, 0);

    await queue.resume(task.id, autoStart: false);
    expect((await queue.taskOf(task.id))!.stage, DownloadStage.running);

    await queue.pump();
    final DownloadTask after = (await queue.taskOf(task.id))!;
    expect(after.stage, DownloadStage.completed);
    expect(after.done, totalUnits);
  });

  test('取消：删任务行与临时页', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask task = await enqueue(queue);
    await queue.cancel(task.id);

    expect(await queue.tasks(), isEmpty);
    expect(
      Directory('${outputDir().path}/$kPendingDirName/${task.id}').existsSync(),
      isFalse,
    );
  });

  test('失败 → 重试：进度不清零，从断点续传', () async {
    // 单元 1 第一次只给一半就断，且只允许尝试 1 次 → 整条任务失败。
    final DownloadQueue flaky = queueWith(
      FakeDownloadTransport(
        unitSizeBytes: unitSize,
        cutAfterBytes: const <int, int>{1: 256},
      ),
      maxUnitAttempts: 1,
    );
    final DownloadTask task = await enqueue(flaky);
    await flaky.pump();

    final DownloadTask failed = (await flaky.taskOf(task.id))!;
    expect(failed.stage, DownloadStage.failed);
    expect(failed.done, 1, reason: '单元 0 已完成，单元 1 只拿到一半');
    expect(failed.failureHint, isNotNull);

    // 「重启」：同一个库 + 新的传输层（这一次不会断）。
    final FakeDownloadTransport healthy = FakeDownloadTransport(unitSizeBytes: unitSize);
    final DownloadQueue revived = queueWith(healthy);
    await revived.retry(task.id, autoStart: false);
    await revived.pump();

    final DownloadTask done = (await revived.taskOf(task.id))!;
    expect(done.stage, DownloadStage.completed);
    expect(done.done, totalUnits);

    // 断点续传：单元 1 的第一次请求从 256 字节处开始；单元 0 不再重下。
    final ({int unit, int fromByte}) resumePoint =
        healthy.log.firstWhere((({int unit, int fromByte}) r) => r.unit == 1);
    expect(resumePoint.fromByte, 256);
    expect(healthy.log.where((({int unit, int fromByte}) r) => r.unit == 0),
        isEmpty);
  });

  test('一直失败 → failed + 人话提示', () async {
    final DownloadQueue queue = queueWith(
      FakeDownloadTransport(
        unitSizeBytes: unitSize,
        failures: const <int, int>{0: 99},
      ),
    );
    final DownloadTask task = await enqueue(queue);
    await queue.pump();

    final DownloadTask failed = (await queue.taskOf(task.id))!;
    expect(failed.stage, DownloadStage.failed);
    expect(failed.failureHint, contains('没下下来'));
    expect(failed.done, 0);
  });

  test('重启恢复：recover 把 running 清回 queued，再跑能跑完', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask task = await enqueue(queue);
    // 模拟「进程在跑的时候被杀」：表里留下 running。
    await db.customStatement(
      "UPDATE downloads SET state = 'running' WHERE id = ?",
      <Object?>[int.parse(task.id)],
    );

    await queue.recover();
    final List<QueryRow> rows = await db
        .customSelect(
          'SELECT state, bytes FROM downloads WHERE id = ?',
          variables: <Variable<Object>>[Variable<int>(int.parse(task.id))],
        )
        .get();
    expect(rows.single.read<String>('state'), DownloadStates.queued);
    expect(rows.single.read<int>('bytes'), 0);

    await queue.pump();
    expect((await queue.taskOf(task.id))!.stage, DownloadStage.completed);
  });

  test('清理已完成', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask task = await enqueue(queue);
    await queue.pump();
    expect((await queue.taskOf(task.id))!.stage, DownloadStage.completed);

    await queue.clearCompleted();
    expect(await queue.tasks(), isEmpty);
  });

  test('重复入队同一章节只有一个任务行', () async {
    final DownloadQueue queue = queueWith(FakeDownloadTransport(unitSizeBytes: unitSize));
    final DownloadTask first = await enqueue(queue);
    final DownloadTask second = await enqueue(queue);
    expect(second.id, first.id);
    final List<QueryRow> rows =
        await db.customSelect('SELECT COUNT(*) AS c FROM downloads').get();
    expect(rows.single.read<int>('c'), 1);
  });

  test('接上 DriftDownloadsRepository：enqueue 自动开跑，load 读回完成态', () async {
    final ParkDataRepositories repos = ParkDataRepositories(
      db: db,
      downloadDir: outputDir('wired'),
      transport: FakeDownloadTransport(unitSizeBytes: unitSize),
      clock: fixedClock,
    );

    final DownloadTask task = await repos.downloads.enqueue(
      LibraryEntry(sourceId: kSourceId, work: comicWork()),
      chapterLabel: '第 3 话',
      totalUnits: totalUnits,
    );
    expect(task.stage, DownloadStage.running);

    await (repos.downloads as DriftDownloadsRepository).queue.idle;
    final List<DownloadTask> loaded = await repos.downloads.load();
    expect(loaded.single.stage, DownloadStage.completed);
    expect(loaded.single.done, totalUnits);
  });
}
