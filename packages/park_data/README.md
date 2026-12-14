# park_data

阅读器存储层（P3）：drift/SQLite 表结构、迁移、DAO、FTS5 检索、备份 JSON、宿主偏好落盘。

> 定位：**只认识表、不认识站点**。所有时间都由调用方给（`ParkDao(clock:)`），
> 所有进度量都不截断（越界纠正属于渲染层，见 `park_media.pagination.clampOffset`）。

## 规格出处

| 能力 | 文件 | `SPEC.md` 出处 |
|---|---|---|
| 表结构、键与索引 | `lib/src/tables.dart` | 9.1 表清单、9.2 DDL 摘要 |
| 数据库、schema 版本、迁移 | `lib/src/db.dart` | 9.3 迁移策略、R6「迁移丢进度」 |
| FTS5 虚表与索引文本 | `lib/src/fts.dart` | 9.2 `works_fts`、16 章「FTS5 中文」 |
| DAO / 检索 | `lib/src/dao.dart` | 9.1 各表用途 |
| 备份导出/导入 | `lib/src/backup.dart` | 9.3 冻结格式、D10「同步不含凭证」、V11 |
| 当前域落盘 | `lib/src/host_preference.dart` | 7.2 域名切换、`HostPreferencePersistence` |

## 用法

```dart
import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';

final db = ParkDatabase(NativeDatabase(File(path))); // 测试用 NativeDatabase.memory()
final dao = ParkDao(db, clock: () => bridgeNowMs);    // 时钟可注入

final workId = await dao.upsertWork(WorkUpsert(
  sourceId: 'io.example.nas',
  remoteId: 'w1',
  title: '深空拾荒者',
  mediaKind: 'novel',
  author: '某作者',
  tags: ['科幻'],
));
await dao.upsertChapters(workId, [ChapterUpsert(remoteId: 'c1', index: 1, title: '第一章')]);
await dao.saveProgress(workId: workId, chapterRemoteId: 'c1', charOffset: 4096);
await dao.searchWorks('拾荒');            // [WorkRow(...)]
await dao.toggleFavorite(workId);         // true = 现在是收藏；再调一次取消

final backup = BackupService(dao);
final String json = await backup.exportBackupJson();
await BackupService(otherDao).importBackup(json);

final persistence = DriftHostPreferencePersistence(dao); // ns='host'
```

## 表清单（v1）

| 表 | 键 / 索引 | 说明 |
|---|---|---|
| `sources` | PK(id TEXT) | 已安装源；停用不卸载，保留 store 与 Cookie |
| `works` | UK(source_id, remote_id)；idx(title) | 作品；`tags` 存 JSON 数组，供 FTS 回表重建 |
| `work_alias` | idx(canonical_id) | 跨源同一作品归并（E5） |
| `chapters` | UK(work_id, remote_id)；idx(work_id, index) | 章节，`ORDER BY index` |
| `progress` | PK(work_id) | 进度，一个作品一条；`char_offset` / `page` / `position_sec` 三选一 |
| `favorites` | PK(work_id) | 收藏 |
| `downloads` | idx(state) | 下载任务，状态落库可恢复 |
| `history` | PK(work_id)；idx(last_at) | 浏览历史，一个作品一条 |
| `kv` | PK(ns, key) | 设置（`setting`）、宿主偏好（`host`）、源 store、同步元数据 |
| `works_fts` | virtual table，`rowid = works.id` | FTS5 全文索引（title / author / tags） |

与 9.2 的两处落地说明（都是加法，不破坏 9.3）：

1. `works.tags`：9.2 的 `works` DDL 没有这一列，但 9.1 的 `works_fts` 要索引 `tags`。
   `content=''` 的 contentless 表不存原文，重建索引只能回表取字段，所以 tags 要有落点。
2. `history.work_id` 作为主键：9.1 没声明键，`recordHistory` 需要幂等（一个作品一条），
   并在 `last_at` 上单独建索引。

### DDL 与 9.2 的逐列对应

`PRAGMA table_info` 的实测列名（drift 把 Dart 的 camelCase 自动转 snake_case，
所以 `sourceId` → `source_id`）：

| 表 | 9.1 / 9.2 列出的列 | 实际列 | 追加列（可空，9.3 允许的加法） |
|---|---|---|---|
| `sources` | id, name, version, apiVersion, mediaKind, enabled, stats | 同左 | `manifest`（manifest 原文，诊断/重装）、`installed_at`、`updated_at` |
| `works` | id, sourceId, remoteId, title, author, cover, summary, mediaKind, extra, updatedAt | 同左 | `tags`（见上） |
| `work_alias` | canonicalId, sourceId, workId, score | 同左 | `id`（自增 PK，无自然键）、`created_at` |
| `chapters` | workId, remoteId, **index**, title, count | id, work_id, remote_id, **index**, title, count | `group`（源的分组名）、`updated_at` |
| `progress` | workId, chapterId, charOffset, page, positionSec, updatedAt | 同左 | `chapter_remote_id`（章节的源侧 id，换源/重装后仍能定位） |
| `favorites` | workId, groupId, createdAt | 同左 | — |
| `downloads` | id, workId, chapterId, state, bytes, path, error | 同左（id 自增） | `updated_at` |
| `history` | workId, lastAt | 同左 | — |
| `kv` | ns, key（PK 两者） | ns, key, value | `updated_at` |
| `works_fts` | title, author, tags（FTS5 虚表） | 同左 | 建表参数多 `contentless_delete=1`（见「FTS 切分方式」） |

`chapters.index` 与 9.2 字面一致：`index` 是 SQLite 关键字但可直接作列名，drift 生成
带引号的 `"index"`，`ORDER BY index` 正常。

## 迁移策略

- `schemaVersion` 单调递增，当前 `currentSchemaVersion = 1`；
- `onUpgrade` **只做加法**（加表、加可空列），按 `if (from < N)` 分段，每段一个具名函数
  （v2 是 `migrateV1ToV2`，空实现）；破坏性变更必须先改 `SPEC.md`，并在迁移里
  「备份 → 转换 → 校验行数」；
- v2 分支已存在且为空——升级路径本身有测试覆盖：用 `schemaVersionOverride: 2`
  打开同一个文件库，断言 `favorites` / `progress` 行数与内容不变；
- `upgradeHook` 是给测试注入的钩子（断言 `from` / `to`、在升级后做事），生产不传；
- `works_fts` 不归 drift 管，`onCreate` 与每次 `beforeOpen` 都跑一遍
  `CREATE VIRTUAL TABLE IF NOT EXISTS`（幂等）。

## FTS 切分方式

`tokenize='unicode61'` 会把一整串汉字当成**一个** token，所以写入与查询必须用同一套
bigram 切分（直接复用 `park_media`）：

| 环节 | 做法 |
|---|---|
| 写入 | `WorksFtsText.of(title, author, tags)` → `bigrams()` 切词、**空格连接**写入三列 |
| 查询 | `ftsQuery(raw)` → `"深空" AND "空拾" AND "拾荒"`，单字走 `"深"*` 前缀 |
| rowid | `works_fts.rowid = works.id`，由 `reindexWork` 维护（同事务先删后插） |
| 重建 | `reindexAll()` 清空后回表全量重写；`reindexWorkById(id)` 单条重建 |
| 删除能力 | DDL 多一个 `contentless_delete=1`：contentless 表默认不支持 `DELETE`，没有它就无法按 rowid 覆盖索引（SQLite ≥ 3.43；本机 3.45.1） |

`works_fts` 与 `works` 的写入在同一个事务里，不会出现「库里有作品、索引里没有」。

## 备份格式（v1.0 冻结）

```json
{
  "version": 1,
  "exportedAt": "2026-12-14T11:36:55.000Z",
  "sources":   [{"id":"io.example.nas","name":"我的 NAS","version":"1.2.0",
                 "apiVersion":1,"mediaKind":["comic","novel"],"enabled":true}],
  "favorites": [{"sourceId":"io.example.nas","remoteId":"w1","title":"深空拾荒者",
                 "mediaKind":"novel","createdAt":1786000000000}],
  "progress":  [{"sourceId":"io.example.nas","remoteId":"w1","title":"深空拾荒者",
                 "mediaKind":"novel","chapterRemoteId":"c3","charOffset":4096,
                 "updatedAt":1786000000000}],
  "settings":  {"theme": "dark"}
}
```

- **身份是 (sourceId, remoteId)**：`works.id` 是本地自增，不进备份，导入时重新落库；
- **合并规则**：收藏取并集（本地已有的保留本地 `createdAt`）；进度取 `updatedAt` 新者，
  旧的导入条目直接跳过；设置只补本地缺失的 key（本地优先）；
- **不含凭证**：`sources` 只带描述字段；`settings` 只取 `ns='setting'`，且 key 命中
  `cookie|token|secret|password|passwd|auth|session|credential` 的一律丢弃（导入同样丢）；
  `host` 命名空间（当前域）跟设备网络有关，不导出；
- 键顺序固定、集合排序，因此「导出 → 导入空库 → 再导出」在同一时钟下逐字节相等。

## 依赖说明

`SPEC.md` 1.1 已定 drift，其余都是它的必要配套。版本是本机 `pubspec.lock` 的实际解
（`dart pub get` 于 Dart 3.14.3）；约束写的是下限，不是钉死版本。

| 依赖 | 实际解 | 为什么加 | 替代方案（未采用的原因） |
|---|---|---|---|
| `drift` | 2.31.0 | 1.1 定版；类型安全查询 + 事务 + `MigrationStrategy`，表定义与迁移都在 Dart 里 | 裸 `sqflite`：无编译期列名检查、迁移靠手写字符串；`sqlite3` 裸用：DAO 全手写 SQL，9.3 的迁移校验难保证 |
| `sqlite3` | 2.9.4 | `NativeDatabase` 的执行器；测试用 `NativeDatabase.memory()`、生产用 `NativeDatabase(File)` | 不显式声明也能编译（drift 传递依赖），但版本会随 drift 漂移；显式写便于在 App 层对齐 |
| `drift_dev`（dev） | 2.31.0 | 生成 `db.g.dart`（表、Companion、查询 API） | 手写 Companion/查询层：与 9.2 的 9 张表量级不成比例 |
| `build_runner`（dev） | 2.15.1 | 跑 `drift_dev` 的生成步骤 | 无（drift 官方唯一的代码生成入口） |
| `test`（dev） | 1.31.1 | 单测；全部用内存库，不落盘 | 无 |
| `park_media`（path） | 本仓 | `bigrams()` / `ftsQuery()`：FTS 写入与查询的**同一套**切分（16 章） | 在 `park_data` 里再写一份：两份切分迟早不一致，中文就搜不到了 |
| `park_runtime`（path） | 本仓 | `HostPreferencePersistence` 接口；7.2 的「当前域」落盘要实现它 | 在 `park_data` 里自造一个同名接口：`HostRotator` 认不了，接不上 |

**没有**引入的：`sqlite3_flutter_libs`（那是 App 层打包原生库的事，纯 Dart 包不需要）、
drift 的 FTS 扩展 / `.drift` 文件（`works_fts` 一条 `customStatement` 就够，少一层
构建期依赖；见下节）。`analysis_options.yaml` 已排除 `*.g.dart`，生成代码不手改。

## 测试

```bash
dart run build_runner build     # 改表后重新生成 db.g.dart
dart analyze
dart test                       # 全部用例用 NativeDatabase.memory()
```
