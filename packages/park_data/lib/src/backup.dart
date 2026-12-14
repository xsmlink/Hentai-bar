/// 用户可见的备份 JSON：导出 / 导入（`SPEC.md` 9.3 冻结格式 + D10「同步不含凭证」）。
///
/// 格式（v1.0 冻结，键顺序固定，便于人工 diff）：
/// ```
/// {
///   "version": 1,
///   "exportedAt": "2026-12-14T11:36:55.000Z",
///   "sources":  [ {id,name,version,apiVersion,mediaKind:[...],enabled} ],
///   "favorites":[ {sourceId,remoteId,title,mediaKind,createdAt,groupId?} ],
///   "progress": [ {sourceId,remoteId,title,mediaKind,chapterRemoteId?,
///                  charOffset?,page?,positionSec?,updatedAt} ],
///   "settings": { key: value }
/// }
/// ```
///
/// 三条硬约束：
/// 1. **不含任何凭证**：`sources` 只带 id/name/version/apiVersion/mediaKind/enabled；
///    `settings` 只取 `kv` 的 `ns='setting'`，且 key 命中
///    [kSensitiveKeyPattern]（cookie / token / secret / password / auth / session …）
///    的一律丢弃。D10 明确「同步个人数据是便利，同步凭证是风险」。
/// 2. **跨设备身份是 (sourceId, remoteId)**：`works.id` 是本地自增，不能进备份；
///    导入时按 (sourceId, remoteId) 重新落库，进度/收藏才不会串行。
/// 3. **合并规则**：收藏取并集（本地已有则保留本地 `createdAt`）；
///    进度取 `updatedAt` 更新的一方；设置只补本地缺失的 key（本地优先）。
///    导入必须整体在一个事务里，失败不留下半份数据。
///
/// 因为键顺序固定、集合都排过序，`导出 → 导入空库 → 再导出` 在同一个时钟下
/// **逐字节相等**（`test/backup_test.dart`）。
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import 'dao.dart';
import 'db.dart';
import 'tables.dart';

/// 备份格式版本（9.3 冻结；破坏性变更必须先在 `SPEC.md` 登记并升这个号）。
const int kBackupVersion = 1;

/// 判定「疑似凭证」的 key 片段：命中即不进备份、也不从备份导入。
final RegExp kSensitiveKeyPattern = RegExp(
  r'cookie|token|secret|password|passwd|auth|session|credential',
  caseSensitive: false,
);

/// 设置所在的 kv 命名空间（`host` 是设备本地的当前域，单独存在、不进备份）。
const String kSettingsNamespace = 'setting';

/// 导入结果计数（测试与「备份与恢复」页都用它给结论）。
class BackupImportResult {
  const BackupImportResult({
    this.sourcesWritten = 0,
    this.favoritesAdded = 0,
    this.favoritesKept = 0,
    this.progressUpdated = 0,
    this.progressKept = 0,
    this.settingsAdded = 0,
    this.settingsKept = 0,
  });

  final int sourcesWritten;

  /// 备份里新增的收藏（并集里本地没有的）。
  final int favoritesAdded;

  /// 备份里有、本地也有 → 保留本地（并集里已存在）。
  final int favoritesKept;

  /// 备份的进度更新（`updatedAt` 比本地新）。
  final int progressUpdated;

  /// 备份的进度更旧 → 保留本地。
  final int progressKept;

  final int settingsAdded;
  final int settingsKept;

  @override
  String toString() => 'BackupImportResult(sources: $sourcesWritten, '
      'favorites: +$favoritesAdded/$favoritesKept kept, '
      'progress: ~$progressUpdated/$progressKept kept, '
      'settings: +$settingsAdded/$settingsKept kept)';
}

/// 备份导出/导入。
class BackupService {
  BackupService(this.dao);

  final ParkDao dao;

  ParkDatabase get db => dao.db;

  // ── 导出 ─────────────────────────────────────────────────────────────────

  /// 生成备份 JSON 对象（Map 顺序固定）。
  Future<Map<String, Object?>> exportBackup() async {
    final List<SourceRow> sources = await (db.select(db.sources)
          ..orderBy(<OrderClauseGenerator<Sources>>[
            (Sources t) => OrderingTerm.asc(t.id),
          ]))
        .get();

    final List<TypedResult> favoriteRows =
        await (db.select(db.favorites).join(<Join<HasResultSet, dynamic>>[
      innerJoin(db.works, db.works.id.equalsExp(db.favorites.workId)),
    ])
              ..orderBy(<OrderingTerm>[
                OrderingTerm.asc(db.works.sourceId),
                OrderingTerm.asc(db.works.remoteId),
              ]))
            .get();

    final List<TypedResult> progressRows =
        await (db.select(db.progress).join(<Join<HasResultSet, dynamic>>[
      innerJoin(db.works, db.works.id.equalsExp(db.progress.workId)),
    ])
              ..orderBy(<OrderingTerm>[
                OrderingTerm.asc(db.works.sourceId),
                OrderingTerm.asc(db.works.remoteId),
              ]))
            .get();

    final List<KvRow> settingRows = await (db.select(db.kv)
          ..where((Kv t) => t.ns.equals(kSettingsNamespace))
          ..orderBy(<OrderClauseGenerator<Kv>>[
            (Kv t) => OrderingTerm.asc(t.key),
          ]))
        .get();

    return <String, Object?>{
      'version': kBackupVersion,
      'exportedAt': _isoUtc(dao.nowMs()),
      'sources': <Object?>[
        for (final SourceRow s in sources)
          <String, Object?>{
            'id': s.id,
            'name': s.name,
            'version': s.version,
            'apiVersion': s.apiVersion,
            'mediaKind': _splitKinds(s.mediaKind),
            'enabled': s.enabled,
          },
      ],
      'favorites': <Object?>[
        for (final TypedResult row in favoriteRows)
          <String, Object?>{
            'sourceId': row.readTable(db.works).sourceId,
            'remoteId': row.readTable(db.works).remoteId,
            'title': row.readTable(db.works).title,
            'mediaKind': row.readTable(db.works).mediaKind,
            'createdAt': row.readTable(db.favorites).createdAt,
            if (row.readTable(db.favorites).groupId != null)
              'groupId': row.readTable(db.favorites).groupId,
          },
      ],
      'progress': <Object?>[
        for (final TypedResult row in progressRows) _progressJson(row),
      ],
      'settings': <String, Object?>{
        for (final KvRow kv in settingRows)
          if (!kSensitiveKeyPattern.hasMatch(kv.key)) kv.key: kv.value,
      },
    };
  }

  /// 导出为 JSON 字符串（不带缩进，便于设备间传输与哈希比对）。
  Future<String> exportBackupJson() async => jsonEncode(await exportBackup());

  // ── 导入 ─────────────────────────────────────────────────────────────────

  /// 导入备份。[json] 可以是 JSON 字符串，也可以是已解析的 Map。
  ///
  /// 版本不等于 [kBackupVersion] 抛 [FormatException]（前向不兼容就停下，不猜）。
  Future<BackupImportResult> importBackup(Object? json) {
    final Map<String, Object?> data = _asMap(
      json is String ? jsonDecode(json) : json,
      'backup',
    );
    final int version = _optionalInt(data['version'], 'version') ?? 0;
    if (version != kBackupVersion) {
      throw FormatException('不支持的备份版本: $version（期望 $kBackupVersion）');
    }
    return db.transaction(() async {
      int sourcesWritten = 0;
      int favoritesAdded = 0;
      int favoritesKept = 0;
      int progressUpdated = 0;
      int progressKept = 0;
      int settingsAdded = 0;
      int settingsKept = 0;

      for (final Object? raw in _asList(data['sources'], 'sources')) {
        final Map<String, Object?> s = _asMap(raw, 'sources[]');
        if (await _importSource(s)) sourcesWritten += 1;
      }

      for (final Object? raw in _asList(data['favorites'], 'favorites')) {
        final Map<String, Object?> f = _asMap(raw, 'favorites[]');
        final int workId = await _resolveWork(f, 'favorites[]');
        final int createdAt = _optionalInt(f['createdAt'], 'favorites[].createdAt') ??
            dao.nowMs();
        if (await dao.isFavorite(workId)) {
          favoritesKept += 1;
        } else {
          await dao.favorite(
            workId,
            groupId: _optionalString(f['groupId']),
            createdAt: createdAt,
          );
          favoritesAdded += 1;
        }
      }

      for (final Object? raw in _asList(data['progress'], 'progress')) {
        final Map<String, Object?> p = _asMap(raw, 'progress[]');
        final int workId = await _resolveWork(p, 'progress[]');
        final int importedAt = _optionalInt(p['updatedAt'], 'progress[].updatedAt') ?? 0;
        final ProgressRow? local = await dao.getProgress(workId);
        if (local != null && local.updatedAt >= importedAt) {
          progressKept += 1;
          continue;
        }
        final int? charOffset = _optionalInt(p['charOffset'], 'progress[].charOffset');
        final int? page = _optionalInt(p['page'], 'progress[].page');
        final int? positionSec =
            _optionalInt(p['positionSec'], 'progress[].positionSec');
        if (<int?>[charOffset, page, positionSec].where((int? v) => v != null).length !=
            1) {
          // 坏条目跳过，不让整份备份失败。
          progressKept += 1;
          continue;
        }
        final ChapterRow? chapter = _optionalString(p['chapterRemoteId']) == null
            ? null
            : await _findChapter(workId, _optionalString(p['chapterRemoteId'])!);
        await dao.saveProgress(
          workId: workId,
          chapterId: chapter?.id ?? local?.chapterId,
          chapterRemoteId: _optionalString(p['chapterRemoteId']),
          charOffset: charOffset,
          page: page,
          positionSec: positionSec,
          updatedAt: importedAt,
        );
        progressUpdated += 1;
      }

      final Map<String, Object?> settings = _asMap(data['settings'] ?? const <String, Object?>{}, 'settings');
      for (final MapEntry<String, Object?> e in settings.entries) {
        if (kSensitiveKeyPattern.hasMatch(e.key)) continue;
        if (e.value is! String) continue;
        final String? local = await dao.getKv(kSettingsNamespace, e.key);
        if (local != null) {
          settingsKept += 1;
          continue;
        }
        await dao.putKv(kSettingsNamespace, e.key, e.value! as String);
        settingsAdded += 1;
      }

      return BackupImportResult(
        sourcesWritten: sourcesWritten,
        favoritesAdded: favoritesAdded,
        favoritesKept: favoritesKept,
        progressUpdated: progressUpdated,
        progressKept: progressKept,
        settingsAdded: settingsAdded,
        settingsKept: settingsKept,
      );
    });
  }

  // ── 内部 ─────────────────────────────────────────────────────────────────

  /// 已存在的源只更新描述字段（保留 `enabled` / `installed_at`），新源插入。
  Future<bool> _importSource(Map<String, Object?> s) async {
    final String id = _requireString(s['id'], 'sources[].id');
    final String name = _optionalString(s['name']) ?? id;
    final String version = _optionalString(s['version']) ?? '0.0.0';
    final int apiVersion = _optionalInt(s['apiVersion'], 'sources[].apiVersion') ?? 1;
    final List<String> kinds = <String>[
      for (final Object? k in _asList(s['mediaKind'] ?? const <Object?>[], 'sources[].mediaKind'))
        if (k is String && kMediaKinds.contains(k)) k,
    ];
    final String mediaKind = kinds.isEmpty ? 'novel' : kinds.join(',');

    final SourceRow? existing =
        await (db.select(db.sources)..where((Sources t) => t.id.equals(id)))
            .getSingleOrNull();
    final int now = dao.nowMs();
    if (existing == null) {
      await db.into(db.sources).insert(
            SourcesCompanion.insert(
              id: id,
              name: name,
              version: version,
              mediaKind: mediaKind,
              installedAt: now,
              updatedAt: now,
              apiVersion: Value<int>(apiVersion),
              enabled: Value<bool>(s['enabled'] is bool ? s['enabled']! as bool : true),
            ),
          );
    } else {
      await (db.update(db.sources)..where((Sources t) => t.id.equals(id))).write(
        SourcesCompanion(
          name: Value<String>(name),
          version: Value<String>(version),
          apiVersion: Value<int>(apiVersion),
          mediaKind: Value<String>(mediaKind),
          updatedAt: Value<int>(now),
        ),
      );
    }
    return true;
  }

  /// 备份条目里的 (sourceId, remoteId) → 本地 `works.id`，没有就按备份里的
  /// title / mediaKind 建一条（作品是收藏与进度的宿主，不能靠创建顺序撞 id）。
  Future<int> _resolveWork(Map<String, Object?> entry, String where) async {
    final String sourceId = _requireString(entry['sourceId'], '$where.sourceId');
    final String remoteId = _requireString(entry['remoteId'], '$where.remoteId');
    final WorkRow? existing = await dao.getWorkByRemote(sourceId, remoteId);
    if (existing != null) return existing.id;
    final String mediaKind = _optionalString(entry['mediaKind']) ?? 'novel';
    return dao.upsertWork(
      WorkUpsert(
        sourceId: sourceId,
        remoteId: remoteId,
        title: _optionalString(entry['title']) ?? remoteId,
        mediaKind: kMediaKinds.contains(mediaKind) ? mediaKind : 'novel',
      ),
    );
  }

  Future<ChapterRow?> _findChapter(int workId, String remoteId) async {
    return (db.select(db.chapters)
          ..where((Chapters t) =>
              t.workId.equals(workId) & t.remoteId.equals(remoteId)))
        .getSingleOrNull();
  }

  Map<String, Object?> _progressJson(TypedResult row) {
    final ProgressRow p = row.readTable(db.progress);
    final WorkRow w = row.readTable(db.works);
    return <String, Object?>{
      'sourceId': w.sourceId,
      'remoteId': w.remoteId,
      'title': w.title,
      'mediaKind': w.mediaKind,
      if (p.chapterRemoteId != null) 'chapterRemoteId': p.chapterRemoteId,
      if (p.charOffset != null) 'charOffset': p.charOffset,
      if (p.page != null) 'page': p.page,
      if (p.positionSec != null) 'positionSec': p.positionSec,
      'updatedAt': p.updatedAt,
    };
  }
}

/// 毫秒时间戳 → 备份里的 ISO-8601 UTC 字符串（不含微秒，跨端可比对）。
String _isoUtc(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

List<String> _splitKinds(String raw) => <String>[
      for (final String part in raw.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];

Map<String, Object?> _asMap(Object? value, String where) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return <String, Object?>{
      for (final MapEntry<Object?, Object?> e in value.entries) '${e.key}': e.value,
    };
  }
  throw FormatException('$where 应该是对象，实际是 ${value.runtimeType}');
}

List<Object?> _asList(Object? value, String where) {
  if (value == null) return const <Object?>[];
  if (value is List) return value;
  throw FormatException('$where 应该是数组，实际是 ${value.runtimeType}');
}

String _requireString(Object? value, String where) {
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('$where 缺失或不是非空字符串');
}

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int? _optionalInt(Object? value, String where) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException('$where 应该是整数，实际是 ${value.runtimeType}');
}
