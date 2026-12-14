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

## 迁移策略

- `schemaVersion` 单调递增，当前 `currentSchemaVersion = 1`；
- `onUpgrade` **只做加法**（加表、加可空列），按 `if (from < N)` 分段；
  破坏性变更必须先改 `SPEC.md`，并在迁移里「备份 → 转换 → 校验行数」；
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

| 依赖 | 用途 |
|---|---|
| `drift` | 表定义、查询构造、事务、迁移 |
| `sqlite3` | 执行器（测试用 `NativeDatabase.memory()`） |
| `park_media` | `bigrams()` / `ftsQuery()`：FTS 切分与查询串，**不重新实现** |
| `park_runtime` | `HostPreferencePersistence` 接口（`DriftHostPreferencePersistence` 实现它） |
| `drift_dev` + `build_runner`（dev） | 生成 `lib/src/db.g.dart` |

没有引入 drift 的 FTS 扩展/`.drift` 文件：`works_fts` 用一条 `customStatement` 就够了，
少一层构建期依赖。`analysis_options.yaml` 已排除 `*.g.dart`，生成代码不手改。

## 测试

```bash
dart run build_runner build     # 改表后重新生成 db.g.dart
dart analyze
dart test                       # 全部用例用 NativeDatabase.memory()
```
