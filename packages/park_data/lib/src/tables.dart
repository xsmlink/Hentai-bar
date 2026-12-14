/// drift 表定义（`SPEC.md` 9.1 表清单 + 9.2 DDL 摘要）。
///
/// 约定：
/// - 列名用 snake_case（drift 把 Dart 的 camelCase getter 直接映射成 snake_case 列名，
///   所以 `sourceId` → `source_id`），与 9.2 的 DDL 逐字对齐；
/// - 表类名用复数、数据类用 `*Row`（`@DataClassName`）：`Work` / `Chapter` 这些名字
///   已经被 `park_protocol` 的协议模型占用，生成 `Work` 数据类会和它撞名；
/// - 只有 9.1 明确要求的键才建：`works` UK(source_id, remote_id)、
///   `chapters` UK(work_id, remote_id)、`progress` PK(work_id)、`favorites` PK(work_id)、
///   `kv` PK(ns, key)；
/// - 不建外键约束（SQLite 的 FK 需要 `PRAGMA foreign_keys=ON` 且级联行为必须显式声明，
///   9.2 没有要求；删除作品的级联清理放在 DAO 里显式做，避免迁移期行为差异）。
library;

import 'package:drift/drift.dart';

/// 9.2 的 `media_kind` 取值（`SPEC.md` 9.2 CHECK 子句 / `kMediaKindNames`）。
const List<String> kMediaKinds = <String>['comic', 'novel', 'video'];

/// 已安装源（`SPEC.md` 9.1 `sources`）。
///
/// `id` 是 manifest 的反向域名标识（`park_protocol` 的 `Manifest.id`），所以是 TEXT 主键，
/// 不是自增整数——`works.source_id` / `work_alias.source_id` 引用的就是它。
@DataClassName('SourceRow')
class Sources extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// 插件自身版本（semver 字符串，比较交给 `park_protocol`）。
  TextColumn get version => text()();

  /// 协议主版本，v1 恒为 1。
  IntColumn get apiVersion => integer().withDefault(const Constant(1))();

  /// 该源声明支持的媒体类型，逗号连接（manifest 里是数组，9.1 只给一个字段位）。
  TextColumn get mediaKind => text()();

  /// 启用/停用（停用不卸载，保留 store 与 Cookie，`SPEC.md` 16 章「插件更新丢数据」）。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// 统计信息 JSON（成功次数、平均耗时等），宿主自己解释。
  TextColumn get stats => text().nullable()();

  /// 安装时的 manifest 原文，重装/诊断用。
  TextColumn get manifest => text().nullable()();

  IntColumn get installedAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 作品（`SPEC.md` 9.1 / 9.2 `works`）。
@DataClassName('WorkRow')
@TableIndex(name: 'idx_works_title', columns: <Symbol>{#title})
class Works extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 反查 `sources.id`。
  TextColumn get sourceId => text()();

  /// 源侧作品 id（字符串，协议里是 `Work.id`）。
  TextColumn get remoteId => text()();

  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  TextColumn get cover => text().nullable()();
  TextColumn get summary => text().nullable()();

  /// `comic` | `novel` | `video`（9.2 的 CHECK 约束见 [customConstraints]）。
  TextColumn get mediaKind => text()();

  /// 标签（协议 `Work.tags` 的 JSON 数组字符串）。
  ///
  /// 9.2 的 `works` DDL 没有这一列，但 9.1 的 `works_fts` 要索引 `tags`：contentless
  /// 虚表不存原文，重建索引时只能回表取字段，所以 tags 必须有落点。属于 9.3 允许的
  /// 「加可空列」加法，不破坏任何既有语义。
  TextColumn get tags => text().nullable()();

  /// 源特有字段原样保留（协议「未知字段一律透传」）。
  TextColumn get extra => text().nullable()();

  /// 源侧最后更新时间（毫秒时间戳，由调用方传入，宿主不自己取时间）。
  IntColumn get updatedAt => integer()();

  @override
  List<Set<Column<Object>>> get uniqueKeys =>
      <Set<Column<Object>>>[
        <Column<Object>>{sourceId, remoteId},
      ];

  @override
  List<String> get customConstraints =>
      <String>["CHECK (media_kind IN ('comic','novel','video'))"];
}

/// 跨源同一作品的归并（`SPEC.md` 9.1 `work_alias`，对应 E5 多源同作品去重）。
@DataClassName('WorkAliasRow')
@TableIndex(name: 'idx_work_alias_canonical', columns: <Symbol>{#canonicalId})
class WorkAlias extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 归并后的规范作品：`works.id`。
  IntColumn get canonicalId => integer()();

  /// 被归并的条目所在源与 `works.id`。
  TextColumn get sourceId => text()();
  IntColumn get workId => integer()();

  /// 归并置信度 0–1（E5 打分结果，宿主解释）。
  RealColumn get score => real().withDefault(const Constant(1.0))();

  IntColumn get createdAt => integer()();
}

/// 章节（`SPEC.md` 9.1 `chapters`）。
///
/// 列名 `index` 是 SQLite 关键字，但 SQLite 允许它作为标识符使用；
/// 顺序语义由 DAO 的 `ORDER BY index` 保证（9.1「按 index 顺序」）。
@DataClassName('ChapterRow')
@TableIndex(name: 'idx_chapters_work_index', columns: <Symbol>{#workId, #index})
class Chapters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get workId => integer()();

  /// 源侧章节 id（协议 `Chapter.id`）。
  TextColumn get remoteId => text()();

  /// 章节序号，0 起（协议 `Chapter.index`）。
  IntColumn get index => integer()();

  TextColumn get title => text()();

  /// 分组名（`Chapter.group`，可空）。
  TextColumn get group => text().nullable()();

  /// 该章条目数（漫画页数 / 视频分片数，`Chapter.count`，可空）。
  IntColumn get count => integer().nullable()();

  IntColumn get updatedAt => integer()();

  @override
  List<Set<Column<Object>>> get uniqueKeys =>
      <Set<Column<Object>>>[
        <Column<Object>>{workId, remoteId},
      ];
}

/// 阅读进度（`SPEC.md` 9.1 `progress`，PK(workId) — 一个作品一条）。
///
/// 三种进度量互斥、都由调用方给，宿主**不截断**（9 章 + `park_media.pagination` 的
/// `clampOffset` 是渲染层的事）：
/// - 小说 `charOffset`；
/// - 漫画 `page`；
/// - 视频 `positionSec`。
@DataClassName('ProgressRow')
class Progress extends Table {
  IntColumn get workId => integer()();
  IntColumn get chapterId => integer().nullable()();

  /// 章节的源侧 id，用于换源/重装后仍能定位（9.3「进度绝不允许丢」）。
  TextColumn get chapterRemoteId => text().nullable()();

  IntColumn get charOffset => integer().nullable()();
  IntColumn get page => integer().nullable()();
  IntColumn get positionSec => integer().nullable()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{workId};
}

/// 收藏（`SPEC.md` 9.1 `favorites`，PK(workId)）。
@DataClassName('FavoriteRow')
class Favorites extends Table {
  IntColumn get workId => integer()();

  /// 收藏分组（UI 分组用，可空 = 默认分组）。
  TextColumn get groupId => text().nullable()();

  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{workId};
}

/// 下载任务（`SPEC.md` 9.1 `downloads`，idx(state)）。
@DataClassName('DownloadRow')
@TableIndex(name: 'idx_downloads_state', columns: <Symbol>{#state})
class Downloads extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get workId => integer()();
  IntColumn get chapterId => integer().nullable()();

  /// `queued` | `running` | `paused` | `done` | `failed`（宿主解释，9.2 无 CHECK）。
  TextColumn get state => text()();

  IntColumn get bytes => integer().withDefault(const Constant(0))();

  /// 落盘路径（内部缓存目录，SAF 相关见 16 章）。
  TextColumn get path => text().nullable()();

  /// 失败原因（错误码或文本）。
  TextColumn get error => text().nullable()();

  IntColumn get updatedAt => integer()();
}

/// 浏览历史（`SPEC.md` 9.1 `history`，idx(lastAt)）。
///
/// 9.1 没有声明键；这里把 `work_id` 当主键（一个作品一条记录，`recordHistory` 幂等），
/// 同时按 `last_at` 建索引供「最近阅读」排序。
@DataClassName('HistoryRow')
@TableIndex(name: 'idx_history_last', columns: <Symbol>{#lastAt})
class History extends Table {
  IntColumn get workId => integer()();
  IntColumn get lastAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{workId};
}

/// 设置、源 store、同步元数据（`SPEC.md` 9.1 `kv`，PK(ns, key)）。
///
/// `ns` 是命名空间：`host` 存宿主偏好（当前域）、`setting` 存设置、`store:<sourceId>`
/// 存源 store、`sync` 存同步元数据。值统一是 TEXT（JSON 或裸字符串，宿主自己解释）。
@DataClassName('KvRow')
class Kv extends Table {
  TextColumn get ns => text()();
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{ns, key};
}
