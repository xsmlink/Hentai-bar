/// 读写用例（DAO）与 FTS 检索。
///
/// 三条贯穿全文件的纪律：
/// 1. **幂等**：`upsertWork` / `upsertChapters` / `saveProgress` / `favorite` /
///    `recordHistory` / `putKv` 重复调用不产生重复行，只刷新 `updated_at`；
/// 2. **事务**：一次「写多行 + 更新索引」必须整体成功，FTS 与 `works` 不能错位；
/// 3. **时间由调用方给**：`clock` 默认取墙钟，测试注入固定时钟，进度值一律不截断。
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:park_media/park_media.dart';

import 'db.dart';
import 'fts.dart';
import 'tables.dart';

/// 检索默认返回条数。
const int kSearchLimitDefault = 200;

/// 收藏列表的默认上限（`listFavorites`）。
const int kFavoriteListLimit = 500;

/// 历史列表的默认上限（`listHistory`）。
const int kHistoryListLimit = 500;

/// 一次 `upsertWork` 的入参：宿主从协议 `Work` 映射过来，不直接依赖 `park_protocol`。
class WorkUpsert {
  const WorkUpsert({
    required this.sourceId,
    required this.remoteId,
    required this.title,
    required this.mediaKind,
    this.author,
    this.cover,
    this.summary,
    this.tags = const <String>[],
    this.extra,
    this.updatedAt,
  });

  final String sourceId;
  final String remoteId;
  final String title;

  /// `comic` | `novel` | `video`（表上有 CHECK，写错直接抛）。
  final String mediaKind;
  final String? author;
  final String? cover;
  final String? summary;
  final List<String> tags;

  /// 源特有字段（JSON 对象字符串，原样保存）。
  final String? extra;

  /// 源侧最后更新时间；`null` 时用 DAO 的 `clock()`。
  final int? updatedAt;
}

/// 一次 `upsertChapters` 的单章入参。
class ChapterUpsert {
  const ChapterUpsert({
    required this.remoteId,
    required this.index,
    required this.title,
    this.group,
    this.count,
    this.updatedAt,
  });

  final String remoteId;

  /// 章节序号，0 起。
  final int index;
  final String title;
  final String? group;
  final int? count;
  final int? updatedAt;
}

/// 收藏列表条目：收藏行 + 作品行（一次 JOIN 取到，UI 不用二次查询）。
class FavoriteEntry {
  const FavoriteEntry({required this.favorite, required this.work});

  final FavoriteRow favorite;
  final WorkRow work;
}

/// 历史列表条目：历史行 + 作品行。
class HistoryEntry {
  const HistoryEntry({required this.history, required this.work});

  final HistoryRow history;
  final WorkRow work;
}

/// 把 `works.tags` 列的 JSON 数组还原成列表（坏数据当空列表，不让索引写失败）。
List<String> decodeTags(String? raw) {
  if (raw == null || raw.isEmpty) return const <String>[];
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) return const <String>[];
    return <String>[
      for (final Object? item in decoded)
        if (item is String) item else '$item',
    ];
  } on FormatException {
    return const <String>[];
  }
}

/// 存储层用例集合。无状态，`ParkDatabase` 有扩展 [ParkDataAccess.dao] 现取。
class ParkDao {
  ParkDao(this.db, {int Function()? clock})
      : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final ParkDatabase db;
  final int Function() _clock;

  /// 当前时间（毫秒）。测试注入固定时钟即可断言 `updated_at`。
  int nowMs() => _clock();

  // ── works ────────────────────────────────────────────────────────────────

  /// 按 UK(source_id, remote_id) 幂等写入作品，并同步刷新 `works_fts`。
  ///
  /// 返回 `works.id`（新插入或已存在的都是同一个）。
  Future<int> upsertWork(WorkUpsert work) {
    return db.transaction(() async {
      final WorkRow? existing =
          await getWorkByRemote(work.sourceId, work.remoteId);
      final int stamp = work.updatedAt ?? nowMs();
      final int id;
      if (existing == null) {
        id = await db.into(db.works).insert(
              WorksCompanion.insert(
                sourceId: work.sourceId,
                remoteId: work.remoteId,
                title: work.title,
                mediaKind: work.mediaKind,
                updatedAt: stamp,
                author: Value<String?>(work.author),
                cover: Value<String?>(work.cover),
                summary: Value<String?>(work.summary),
                tags: Value<String?>(_encodeTags(work.tags)),
                extra: Value<String?>(work.extra),
              ),
            );
      } else {
        id = existing.id;
        await (db.update(db.works)..where((Works t) => t.id.equals(id))).write(
          WorksCompanion(
            title: Value<String>(work.title),
            mediaKind: Value<String>(work.mediaKind),
            author: Value<String?>(work.author),
            cover: Value<String?>(work.cover),
            summary: Value<String?>(work.summary),
            tags: Value<String?>(_encodeTags(work.tags)),
            extra: Value<String?>(work.extra),
            updatedAt: Value<int>(stamp),
          ),
        );
      }
      await reindexWork(
        WorkRow(
          id: id,
          sourceId: work.sourceId,
          remoteId: work.remoteId,
          title: work.title,
          author: work.author,
          cover: work.cover,
          summary: work.summary,
          mediaKind: work.mediaKind,
          tags: _encodeTags(work.tags),
          extra: work.extra,
          updatedAt: stamp,
        ),
      );
      return id;
    });
  }

  /// 按源侧 id 取作品；没有返回 `null`。
  Future<WorkRow?> getWorkByRemote(String sourceId, String remoteId) {
    return (db.select(db.works)
          ..where((Works t) =>
              t.sourceId.equals(sourceId) & t.remoteId.equals(remoteId)))
        .getSingleOrNull();
  }

  /// 按 `works.id` 取作品。
  Future<WorkRow?> getWork(int id) {
    return (db.select(db.works)..where((Works t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  // ── chapters ─────────────────────────────────────────────────────────────

  /// 按 UK(work_id, remote_id) 幂等写入章节（一个事务，刷新 `updated_at`）。
  ///
  /// 返回写入条数；已存在的章节只更新不新增，`chapters.id` 保持不变
  /// （`progress.chapter_id` 依赖它）。
  Future<int> upsertChapters(int workId, Iterable<ChapterUpsert> chapters) {
    final List<ChapterUpsert> list = chapters.toList(growable: false);
    if (list.isEmpty) return Future<int>.value(0);
    return db.transaction(() async {
      final List<ChapterRow> existing = await listChapters(workId);
      final Map<String, ChapterRow> byRemote = <String, ChapterRow>{
        for (final ChapterRow row in existing) row.remoteId: row,
      };
      for (final ChapterUpsert c in list) {
        final int stamp = c.updatedAt ?? nowMs();
        final ChapterRow? old = byRemote[c.remoteId];
        if (old == null) {
          await db.into(db.chapters).insert(
                ChaptersCompanion.insert(
                  workId: workId,
                  remoteId: c.remoteId,
                  index: c.index,
                  title: c.title,
                  updatedAt: stamp,
                  group: Value<String?>(c.group),
                  count: Value<int?>(c.count),
                ),
              );
        } else {
          await (db.update(db.chapters)
                ..where((Chapters t) => t.id.equals(old.id)))
              .write(
            ChaptersCompanion(
              index: Value<int>(c.index),
              title: Value<String>(c.title),
              group: Value<String?>(c.group),
              count: Value<int?>(c.count),
              updatedAt: Value<int>(stamp),
            ),
          );
        }
      }
      return list.length;
    });
  }

  /// 某作品的章节，按 `index` 升序（同 index 用 id 兜底，保证稳定）。
  Future<List<ChapterRow>> listChapters(int workId) {
    return (db.select(db.chapters)
          ..where((Chapters t) => t.workId.equals(workId))
          ..orderBy(<OrderClauseGenerator<Chapters>>[
            (Chapters t) => OrderingTerm.asc(t.index),
            (Chapters t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  // ── progress ─────────────────────────────────────────────────────────────

  /// 保存进度（PK(workId)，一个作品一条）。
  ///
  /// `charOffset` / `page` / `positionSec` **三选一**、由调用方给，宿主不截断数值
  /// （越界纠正留给 `park_media.pagination.clampOffset` 之类的渲染层）。
  Future<void> saveProgress({
    required int workId,
    int? chapterId,
    String? chapterRemoteId,
    int? charOffset,
    int? page,
    int? positionSec,
    int? updatedAt,
  }) async {
    final int given = <int?>[charOffset, page, positionSec]
        .where((int? v) => v != null)
        .length;
    if (given != 1) {
      throw ArgumentError.value(
        given,
        'progress',
        'charOffset / page / positionSec 必须恰好给一个',
      );
    }
    await db.into(db.progress).insertOnConflictUpdate(
          ProgressCompanion.insert(
            workId: Value<int>(workId),
            updatedAt: updatedAt ?? nowMs(),
            chapterId: Value<int?>(chapterId),
            chapterRemoteId: Value<String?>(chapterRemoteId),
            charOffset: Value<int?>(charOffset),
            page: Value<int?>(page),
            positionSec: Value<int?>(positionSec),
          ),
        );
  }

  /// 取进度；没读过返回 `null`。
  Future<ProgressRow?> getProgress(int workId) {
    return (db.select(db.progress)..where((Progress t) => t.workId.equals(workId)))
        .getSingleOrNull();
  }

  // ── favorites ────────────────────────────────────────────────────────────

  /// 收藏（PK(workId)，重复收藏不重复建行，只刷新 createdAt）。
  Future<void> favorite(
    int workId, {
    String? groupId,
    int? createdAt,
  }) async {
    await db.into(db.favorites).insertOnConflictUpdate(
          FavoritesCompanion.insert(
            workId: Value<int>(workId),
            createdAt: createdAt ?? nowMs(),
            groupId: Value<String?>(groupId),
          ),
        );
  }

  /// 取消收藏。
  Future<void> unfavorite(int workId) async {
    await (db.delete(db.favorites)..where((Favorites t) => t.workId.equals(workId)))
        .go();
  }

  /// 收藏开关：已收藏则取消、未收藏则加入，返回**切换后**的状态
  /// （`true` = 现在已收藏）。读-改-写在一个事务里，两次快速点击不会互相覆盖。
  ///
  /// 书架页的一颗星按钮就调它；需要显式控制时用 [favorite] / [unfavorite]。
  Future<bool> toggleFavorite(
    int workId, {
    String? groupId,
    int? createdAt,
  }) {
    return db.transaction(() async {
      if (await isFavorite(workId)) {
        await unfavorite(workId);
        return false;
      }
      await favorite(workId, groupId: groupId, createdAt: createdAt);
      return true;
    });
  }

  /// 是否已收藏。
  Future<bool> isFavorite(int workId) async {
    final FavoriteRow? row =
        await (db.select(db.favorites)..where((Favorites t) => t.workId.equals(workId)))
            .getSingleOrNull();
    return row != null;
  }

  /// 收藏列表，`created_at` 倒序；作品行不存在（脏数据）的条目跳过。
  Future<List<FavoriteEntry>> listFavorites({int limit = kFavoriteListLimit}) async {
    final JoinedSelectStatement<HasResultSet, dynamic> query =
        db.select(db.favorites).join(<Join<HasResultSet, dynamic>>[
      innerJoin(db.works, db.works.id.equalsExp(db.favorites.workId)),
    ])
          ..orderBy(<OrderingTerm>[OrderingTerm.desc(db.favorites.createdAt)])
          ..limit(limit);
    final List<TypedResult> rows = await query.get();
    return <FavoriteEntry>[
      for (final TypedResult row in rows)
        FavoriteEntry(
          favorite: row.readTable(db.favorites),
          work: row.readTable(db.works),
        ),
    ];
  }

  // ── history ──────────────────────────────────────────────────────────────

  /// 记一次浏览（PK(workId)，同一作品只留最后时间）。
  Future<void> recordHistory(int workId, {int? at}) async {
    await db.into(db.history).insertOnConflictUpdate(
          HistoryCompanion.insert(
            workId: Value<int>(workId),
            lastAt: at ?? nowMs(),
          ),
        );
  }

  /// 历史列表，`last_at` 倒序。
  Future<List<HistoryEntry>> listHistory({int limit = kHistoryListLimit}) async {
    final JoinedSelectStatement<HasResultSet, dynamic> query =
        db.select(db.history).join(<Join<HasResultSet, dynamic>>[
      innerJoin(db.works, db.works.id.equalsExp(db.history.workId)),
    ])
          ..orderBy(<OrderingTerm>[OrderingTerm.desc(db.history.lastAt)])
          ..limit(limit);
    final List<TypedResult> rows = await query.get();
    return <HistoryEntry>[
      for (final TypedResult row in rows)
        HistoryEntry(
          history: row.readTable(db.history),
          work: row.readTable(db.works),
        ),
    ];
  }

  /// 清空历史（设置页「清理」用）。
  Future<void> clearHistory() async {
    await db.delete(db.history).go();
  }

  // ── kv ───────────────────────────────────────────────────────────────────

  /// 写 kv（PK(ns, key)，覆盖写）。
  Future<void> putKv(String ns, String key, String value, {int? updatedAt}) async {
    await db.into(db.kv).insertOnConflictUpdate(
          KvCompanion.insert(
            ns: ns,
            key: key,
            value: value,
            updatedAt: updatedAt ?? nowMs(),
          ),
        );
  }

  /// 读 kv；没有返回 `null`。
  Future<String?> getKv(String ns, String key) async {
    final KvRow? row = await (db.select(db.kv)
          ..where((Kv t) => t.ns.equals(ns) & t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  /// 删 kv。
  Future<void> deleteKv(String ns, String key) async {
    await (db.delete(db.kv)..where((Kv t) => t.ns.equals(ns) & t.key.equals(key)))
        .go();
  }

  // ── FTS ──────────────────────────────────────────────────────────────────

  /// 重写某作品的 FTS 索引：`works_fts.rowid = works.id`。
  ///
  /// 先按 rowid 删（contentless_delete，见 `fts.dart` 的说明），再插入
  /// `bigrams()` 切好的三列文本。`works_fts` 与 `works` 同事务，避免只写一半。
  Future<void> reindexWork(WorkRow work) async {
    await _writeIndex(
      work.id,
      WorksFtsText.of(
        title: work.title,
        author: work.author,
        tags: decodeTags(work.tags),
      ),
    );
  }

  /// 按 id 重建索引（回表取字段）。
  Future<void> reindexWorkById(int workId) async {
    final WorkRow? work = await getWork(workId);
    if (work == null) {
      await _deleteIndex(workId);
      return;
    }
    await reindexWork(work);
  }

  /// 全量重建索引（设置页「重建索引」/ schema 变更后用）。返回重建条数。
  Future<int> reindexAll() async {
    return db.transaction(() async {
      final List<WorkRow> rows = await db.select(db.works).get();
      await db.customStatement('DELETE FROM $kWorksFtsTable');
      for (final WorkRow row in rows) {
        await reindexWork(row);
      }
      return rows.length;
    });
  }

  /// 全文检索。
  ///
  /// 查询侧用 `park_media` 的 `ftsQuery()`（与写入侧同一套 bigram 切分），
  /// 空查询/全是标点直接返回空列表，不查库。结果按 FTS5 `rank`（bm25）排序。
  Future<List<WorkRow>> searchWorks(
    String rawQuery, {
    int limit = kSearchLimitDefault,
  }) async {
    final String match = ftsQuery(rawQuery);
    if (match.isEmpty) return const <WorkRow>[];
    final List<QueryRow> hitRows = await db.customSelect(
      'SELECT rowid FROM $kWorksFtsTable WHERE $kWorksFtsTable MATCH ? '
      'ORDER BY rank LIMIT ?',
      variables: <Variable<Object>>[
        Variable<String>(match),
        Variable<int>(limit),
      ],
    ).get();
    if (hitRows.isEmpty) return const <WorkRow>[];
    final List<int> order = <int>[
      for (final QueryRow row in hitRows) row.read<int>('rowid'),
    ];
    final List<WorkRow> works = await (db.select(db.works)
          ..where((Works t) => t.id.isIn(order)))
        .get();
    final Map<int, WorkRow> byId = <int, WorkRow>{
      for (final WorkRow w in works) w.id: w,
    };
    return <WorkRow>[
      // 按 rank 顺序还原；索引里残留但 works 已删的行直接丢掉。
      for (final int id in order)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Future<void> _writeIndex(int workId, WorksFtsText text) {
    return db.transaction(() async {
      await _deleteIndex(workId);
      await db.customStatement(
        'INSERT INTO $kWorksFtsTable (rowid, title, author, tags) '
        'VALUES (?, ?, ?, ?)',
        <Object?>[workId, text.title, text.author, text.tags],
      );
    });
  }

  Future<void> _deleteIndex(int workId) async {
    await db.customStatement(
      'DELETE FROM $kWorksFtsTable WHERE rowid = ?',
      <Object?>[workId],
    );
  }

  String? _encodeTags(List<String> tags) =>
      tags.isEmpty ? null : jsonEncode(tags);
}

/// 让调用方直接 `db.dao.upsertWork(...)`。
extension ParkDataAccess on ParkDatabase {
  /// 取一个 DAO（无状态，可以随手取）。
  ParkDao get dao => ParkDao(this);
}
