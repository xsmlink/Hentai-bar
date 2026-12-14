/// `ParkDatabase`：drift 数据库入口、schema 版本与迁移策略（`SPEC.md` 9.3）。
///
/// 迁移纪律（9.3，逐条落实）：
/// - `schemaVersion` 单调递增，目前 [currentSchemaVersion] = 1；
/// - 每次升级只做加法（加表、加可空列），写在 `onUpgrade` 的 `if (from < N)` 分支里；
/// - 破坏性变更必须先改 `SPEC.md`，并在迁移里做「备份 → 转换 → 校验行数」三步，
///   且 `works` / `chapters` 可重建、`progress` / `favorites` **绝不允许丢**；
/// - [upgradeHook] 是升级路径的测试钩子：注入后可在 v1→v2 空迁移里断言
///   `progress` / `favorites` 的行数没变（`test/migration_test.dart`）。
///
/// `works_fts` 不在 drift 的表列表里（9.1 只把它标成 `virtual table`，9.2 要求
/// `content=''` 的 contentless FTS5），所以由 [ensureWorksFtsSchema] 用一条
/// `customStatement` 维护，`onCreate` 与每次 `beforeOpen` 都跑一遍（幂等）。
library;

import 'package:drift/drift.dart';

import 'fts.dart';
import 'tables.dart';

part 'db.g.dart';

/// 当前 schema 版本。
///
/// v1：9.1 表的首版。
/// v2：**预留**，尚未有任何列/表变更——`onUpgrade` 里留了空分支与注释，
///     证明升级路径存在且只做加法。
const int currentSchemaVersion = 1;

/// 升级钩子：`onUpgrade` 里在「已声明的加法迁移」之后调用，仅供测试注入。
typedef ParkUpgradeHook = Future<void> Function(
  ParkDatabase db,
  int from,
  int to,
);

/// 建 FTS5 虚表（幂等）。`beforeOpen` 每次都跑，兼容被外部工具建过的库。
Future<void> ensureWorksFtsSchema(GeneratedDatabase db) async {
  await db.customStatement(kWorksFtsDdl);
}

@DriftDatabase(
  tables: <Type>[
    Sources,
    Works,
    WorkAlias,
    Chapters,
    Progress,
    Favorites,
    Downloads,
    History,
    Kv,
  ],
)
class ParkDatabase extends _$ParkDatabase {
  /// [e] 是执行器：生产用 `NativeDatabase(File)`，测试用 `NativeDatabase.memory()`。
  ///
  /// [schemaVersionOverride] 只给迁移测试用（用 `2` 打开同一个文件库，触发一次
  /// v1→v2 空升级再断言数据没丢）；生产永远不传。
  ParkDatabase(
    super.e, {
    this.schemaVersionOverride,
    this.upgradeHook,
  });

  final int? schemaVersionOverride;

  /// 升级测试钩子，见库级注释。
  final ParkUpgradeHook? upgradeHook;

  @override
  int get schemaVersion => schemaVersionOverride ?? currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          // FTS5 虚表不归 drift 管，建表后立刻补上。
          await ensureWorksFtsSchema(this);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // 每次升级一个具名函数，只做加法；v2 目前是空迁移。
          if (from < 2) {
            await migrateV1ToV2(m);
          }
          await upgradeHook?.call(this, from, to);
        },
        beforeOpen: (OpeningDetails details) async {
          // 幂等补建 FTS5 表：老库（v1 早期）或外部工具建的库也能查询。
          await ensureWorksFtsSchema(this);
        },
      );

  /// **v1 → v2 迁移（预留，空迁移）**。
  ///
  /// v2 还没有表结构变更，函数体保持为空；具名函数的意义是：
  /// 下次真加表/加可空列只改这里，[migration] 的分发不用动。
  /// `test/migration_test.dart` 已用 `schemaVersionOverride: 2` 打开同一个 v1 文件库，
  /// 断言空迁移后 `favorites` / `progress` 的行数与内容原样保留、`user_version` 变 2。
  ///
  /// 只做加法：`await m.createTable(newTable);` / `await m.addColumn(works, works.tags);`。
  /// 破坏性变更必须先改 `SPEC.md` 9.2/9.3，并在函数里做「备份 → 转换 → 校验行数」。
  Future<void> migrateV1ToV2(Migrator m) async {
    // v2：无结构变更（空的加法分支）。
  }

  /// 读 SQLite 的 `PRAGMA user_version`（= [schemaVersion]），测试断言用。
  Future<int> readUserVersion() async {
    final QueryRow row = await customSelect('PRAGMA user_version').getSingle();
    return row.read<int>('user_version');
  }

  /// 某张表的行数，迁移测试断言用。
  Future<int> countRows(String table) async {
    final QueryRow row =
        await customSelect('SELECT COUNT(*) AS c FROM $table').getSingle();
    return row.read<int>('c');
  }
}
