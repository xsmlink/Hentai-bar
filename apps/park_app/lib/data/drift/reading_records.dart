/// 应用层阅读记录：域模型 `ReadingProgress` 的落库形态。
///
/// 为什么落在 `kv` 而不是 `park_data.progress`：9.1 的 progress 表只有
/// `char_offset / page / position_sec` 三个**整数**位，而域模型的 `fraction` 是
/// 0–1 的 `double`（本章内进度百分比），没有列能放；把 fraction 折算成 charOffset
/// 会污染将来阅读器的字符偏移语义（P4 要按真实 charOffset 定位）。所以：
///
/// - 作品本体仍走 `park_data.works`（书架/收藏/下载共用一份作品数据）；
/// - 「读到哪一章、章内多少」这类应用级记录落在 `kv`，`ns = 'app.reading'`、
///   `key = '<sourceId>|<remoteId>'`、`value = 固定形状 JSON`。
///
/// 键名与字段顺序都固定，保证备份「导出 → 导入 → 再导出」逐字节可比。
library;

import 'dart:convert';

import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:park_data/park_data.dart';

/// 阅读记录所在的 kv 命名空间。
const String kReadingNamespace = 'app.reading';

/// 一条应用层阅读记录。
class ReadingRecord {
  const ReadingRecord({
    required this.sourceId,
    required this.remoteId,
    required this.chapterTitle,
    required this.chapterIndex,
    required this.fraction,
    required this.updatedAt,
  });

  final String sourceId;

  /// 作品在源侧的 id（= 协议 `Work.id`）。
  final String remoteId;
  final String chapterTitle;

  /// 章节序号，从 1 开始（协议 `Chapter.index` 的约定）。
  final int chapterIndex;

  /// 本章内进度 0–1。
  final double fraction;
  final DateTime updatedAt;

  /// 稳定 JSON 字符串（字段顺序固定）。
  String encode() => jsonEncode(<String, Object?>{
        'sourceId': sourceId,
        'remoteId': remoteId,
        'chapterTitle': chapterTitle,
        'chapterIndex': chapterIndex,
        'fraction': fraction,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      });

  /// 容错解析：形状不对返回 `null`（坏记录不该让整页历史消失）。
  static ReadingRecord? tryDecode(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final Object? sourceId = decoded['sourceId'];
    final Object? remoteId = decoded['remoteId'];
    final Object? title = decoded['chapterTitle'];
    final Object? index = decoded['chapterIndex'];
    final Object? fraction = decoded['fraction'];
    final Object? updatedAt = decoded['updatedAt'];
    if (sourceId is! String || sourceId.isEmpty) return null;
    if (remoteId is! String || remoteId.isEmpty) return null;
    if (title is! String) return null;
    // 落库是 UTC（ISO-8601），给 UI 的仍是本地时间，避免跨时区比较出错。
    final DateTime? at =
        updatedAt is String ? DateTime.tryParse(updatedAt)?.toLocal() : null;
    if (at == null) return null;
    return ReadingRecord(
      sourceId: sourceId,
      remoteId: remoteId,
      chapterTitle: title,
      chapterIndex: index is num ? index.toInt() : 1,
      fraction: fraction is num ? fraction.toDouble() : 0,
      updatedAt: at,
    );
  }

  /// kv 里的键。
  static String keyOf(String sourceId, String remoteId) =>
      '$sourceId|$remoteId';

  @override
  bool operator ==(Object other) =>
      other is ReadingRecord &&
      other.sourceId == sourceId &&
      other.remoteId == remoteId &&
      other.chapterTitle == chapterTitle &&
      other.chapterIndex == chapterIndex &&
      other.fraction == fraction &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
        sourceId,
        remoteId,
        chapterTitle,
        chapterIndex,
        fraction,
        updatedAt,
      );

  @override
  String toString() =>
      'ReadingRecord($sourceId/$remoteId, #$chapterIndex, ${(fraction * 100).round()}%)';
}

/// `kv` 命名空间 `app.reading` 的读写（书架「最近阅读」与历史页共用）。
class ReadingRecordStore {
  ReadingRecordStore(this.db, {required this.dao});

  final ParkDatabase db;
  final ParkDao dao;

  /// 写入 / 覆盖一条记录（同一作品只留一条，主键是 (ns, key)）。
  Future<void> write(ReadingRecord record) async {
    await dao.putKv(
      kReadingNamespace,
      ReadingRecord.keyOf(record.sourceId, record.remoteId),
      record.encode(),
      updatedAt: record.updatedAt.millisecondsSinceEpoch,
    );
  }

  /// 一条记录（不存在返回 null）。
  Future<ReadingRecord?> read(String sourceId, String remoteId) async {
    final String? raw =
        await dao.getKv(kReadingNamespace, ReadingRecord.keyOf(sourceId, remoteId));
    return raw == null ? null : ReadingRecord.tryDecode(raw);
  }

  /// 全部记录，按 `updatedAt` 倒序；时间相同时按 (sourceId, remoteId) 排，
  /// 保证顺序稳定（备份 diff 依赖这一点）。
  Future<List<ReadingRecord>> all() async {
    final List<QueryRow> rows = await db.customSelect(
      'SELECT key, value FROM kv WHERE ns = ?',
      variables: <Variable<Object>>[Variable<String>(kReadingNamespace)],
    ).get();
    final List<ReadingRecord> records = <ReadingRecord>[];
    for (final QueryRow row in rows) {
      final ReadingRecord? record = ReadingRecord.tryDecode(row.read<String>('value'));
      if (record != null) records.add(record);
    }
    records.sort((ReadingRecord a, ReadingRecord b) {
      final int byTime = b.updatedAt.compareTo(a.updatedAt);
      if (byTime != 0) return byTime;
      final int bySource = a.sourceId.compareTo(b.sourceId);
      if (bySource != 0) return bySource;
      return a.remoteId.compareTo(b.remoteId);
    });
    return records;
  }

  /// 清空全部阅读记录。
  Future<void> clear() async {
    await (db.delete(db.kv)..where((Kv t) => t.ns.equals(kReadingNamespace)))
        .go();
  }

  /// 从备份恢复时的批量写入。**新者胜**：本地记录更晚就不覆盖，
  /// 免得「恢复旧备份」把本机刚读的进度推回去。
  Future<void> writeAll(Iterable<ReadingRecord> records) async {
    for (final ReadingRecord record in records) {
      final ReadingRecord? local = await read(record.sourceId, record.remoteId);
      if (local != null && local.updatedAt.isAfter(record.updatedAt)) continue;
      await write(record);
    }
  }

  /// 排序键的稳定性单测用：kv 里的 `updated_at` 应等于记录时间。
  Future<int?> storedUpdatedAtMs(String sourceId, String remoteId) async {
    final List<QueryRow> rows = await db.customSelect(
      'SELECT updated_at FROM kv WHERE ns = ? AND key = ?',
      variables: <Variable<Object>>[
        Variable<String>(kReadingNamespace),
        Variable<String>(ReadingRecord.keyOf(sourceId, remoteId)),
      ],
    ).get();
    return rows.isEmpty ? null : rows.single.read<int>('updated_at');
  }
}
