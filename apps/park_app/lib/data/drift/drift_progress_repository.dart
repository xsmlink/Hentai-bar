/// 阅读进度 / 历史仓库的 drift 实现。
///
/// 落库策略见 `reading_records.dart`：
/// - 作品本体写 `park_data.works`（`upsertWork` 幂等，书架/下载共用）；
/// - 「读到第几章、章内多少」写 `kv(ns='app.reading')`，因为 9.1 的 `progress`
///   表没有 0–1 的 fraction 列，塞进 `char_offset` 会污染 P4 阅读器的字符偏移语义。
library;

import 'package:park_data/park_data.dart';

import '../../domain/models/reading_progress.dart';
import '../../domain/repositories/progress_repository.dart';
import 'reading_records.dart';
import 'work_mapping.dart';

class DriftProgressRepository implements ProgressRepository {
  DriftProgressRepository(ParkDatabase db, {int Function()? clock})
      : this._(db, ParkDao(db, clock: clock));

  DriftProgressRepository._(ParkDatabase db, this._dao)
      : _records = ReadingRecordStore(db, dao: _dao);

  final ParkDao _dao;
  final ReadingRecordStore _records;

  @override
  Future<List<ReadingProgress>> history() async {
    final List<ReadingRecord> records = await _records.all();
    final List<ReadingProgress> out = <ReadingProgress>[];
    for (final ReadingRecord record in records) {
      final WorkRow? work =
          await _dao.getWorkByRemote(record.sourceId, record.remoteId);
      // 作品行已不存在（例如只清了 works）时不伪造作品，历史里跳过这一条。
      if (work == null) continue;
      out.add(ReadingProgress(
        sourceId: record.sourceId,
        work: workFromRow(work),
        chapterTitle: record.chapterTitle,
        chapterIndex: record.chapterIndex,
        fraction: record.fraction,
        updatedAt: record.updatedAt,
      ));
    }
    return out;
  }

  @override
  Future<void> clearHistory() async {
    await _records.clear();
  }

  @override
  Future<void> record(ReadingProgress progress) async {
    final int stamp = progress.updatedAt.millisecondsSinceEpoch;
    // 作品先落库（历史页要用标题/封面渲染），再写应用级记录。
    await _dao.upsertWork(
      workUpsertOf(progress.work, sourceId: progress.sourceId, updatedAt: stamp),
    );
    await _records.write(ReadingRecord(
      sourceId: progress.sourceId,
      remoteId: progress.work.id,
      chapterTitle: progress.chapterTitle,
      chapterIndex: progress.chapterIndex,
      fraction: progress.fraction,
      updatedAt: progress.updatedAt,
    ));
  }
}
