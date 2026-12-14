/// 协议实体 ↔ `park_data` 行的映射（Domain 的 `Work` 不认识 drift 行）。
///
/// 三处损失与它们的补偿方式：
/// 1. `Work.latest`（最新章节展示用）在 9.1 的 `works` 表里没有列 →
///    存进 `extra` JSON 的保留键 [`kLatestExtraKey`]，读出时还原并从 `extra` 里摘掉；
/// 2. `Work.tags` 在 `works.tags` 里是 JSON 数组字符串，由 `park_data.decodeTags` 还原；
/// 3. `Work.raw` 是协议原样透传的字段，壳不持久化未知字段——重建时给空 map。
library;

import 'dart:convert';

import 'package:park_data/park_data.dart';
import 'package:park_protocol/park_protocol.dart';

/// `extra` 里保留 `Work.latest` 的键（源侧若真的用了同名键，读出时以保留键为准）。
const String kLatestExtraKey = 'latest';

/// `works.media_kind` 字符串 → 协议枚举；未知值回落到 `novel`（表上有 CHECK，
/// 正常不会出现，容错是为了外部工具写坏的库不至于让书架整体崩）。
MediaKind mediaKindOfWire(String wire) =>
    MediaKind.byWire(wire) ?? MediaKind.novel;

/// 协议枚举 → `works.media_kind` 字符串。
String wireOfMediaKind(MediaKind kind) => kind.wire;

/// `works` 行 → 协议 `Work`。
Work workFromRow(WorkRow row) {
  final Map<String, Object?> extra = decodeExtraMap(row.extra);
  final Object? latest = extra.remove(kLatestExtraKey);
  return Work(
    id: row.remoteId,
    title: row.title,
    tags: decodeTags(row.tags),
    mediaKind: mediaKindOfWire(row.mediaKind),
    cover: row.cover,
    author: row.author,
    summary: row.summary,
    latest: latest is String ? latest : null,
    extra: extra.isEmpty ? null : extra,
  );
}

/// 协议 `Work` → `upsertWork` 入参。
///
/// [updatedAt] 由调用方给（收获源数据的时间），不给则交给 DAO 的时钟。
WorkUpsert workUpsertOf(
  Work work, {
  required String sourceId,
  int? updatedAt,
}) {
  return WorkUpsert(
    sourceId: sourceId,
    remoteId: work.id,
    title: work.title,
    mediaKind: wireOfMediaKind(work.mediaKind),
    author: work.author,
    cover: work.cover,
    summary: work.summary,
    tags: work.tags,
    extra: encodeExtra(work),
    updatedAt: updatedAt,
  );
}

/// `Work.extra` + `Work.latest` → `works.extra` 列的 JSON 字符串。
String? encodeExtra(Work work) {
  final Map<String, Object?> merged = <String, Object?>{
    ...?work.extra,
    if (work.latest != null) kLatestExtraKey: work.latest,
  };
  return merged.isEmpty ? null : jsonEncode(merged);
}

/// `works.extra` 列 → map；坏 JSON 当空 map（宁可少字段也不让书架崩）。
Map<String, Object?> decodeExtraMap(String? raw) {
  if (raw == null || raw.trim().isEmpty) return <String, Object?>{};
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> e in decoded.entries)
          '${e.key}': e.value,
      };
    }
  } on FormatException {
    // 落到下面的空 map。
  }
  return <String, Object?>{};
}

/// 一次阅读记录在 `chapters` 表里的 remoteId（`ReadingProgress` 只有标题与序号，
/// 没有源侧章节 id，所以用「序号 + 标题」拼一个稳定键，重进同一章不会新增行）。
String chapterRemoteIdOf(int chapterIndex, String chapterTitle) =>
    'app:$chapterIndex:$chapterTitle';
