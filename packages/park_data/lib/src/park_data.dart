/// `park_data` 的统一出口（P3 存储层）。
///
/// 分层：
/// - `tables.dart`：drift 表定义（`SPEC.md` 9.1 / 9.2）；
/// - `db.dart`：`ParkDatabase`、schema 版本、迁移策略（9.3）；
/// - `fts.dart`：`works_fts` 的 FTS5 DDL 与 bigram 索引文本（9.2 + 16 章）；
/// - `dao.dart`：读写用例（幂等 upsert、进度、收藏、历史、kv、检索）；
/// - `backup.dart`：冻结格式的备份导出/导入（9.3）；
/// - `host_preference.dart`：`HostPreferencePersistence` 的 drift 实现。
library;

export 'backup.dart';
export 'dao.dart';
export 'db.dart';
export 'fts.dart';
export 'host_preference.dart';
export 'tables.dart';
