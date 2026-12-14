/// 打开 `park_data` 的磁盘库，并在迁移/文件损坏时回退（P3-c 验收项「迁移失败有回退」）。
///
/// 回退策略：**不删库**。把坏库改名成 `<path>.broken-<毫秒时间戳>` 留着取证，
/// 然后建一个空库让 App 继续能起（书架空着好过白屏）。回退只做一次，
/// 第二次还失败就直接把异常抛给装配层。
library;

import 'dart:io';

import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:park_data/park_data.dart';

/// 打开（或创建）数据库文件。
///
/// [log] 用来把回退原因写进应用日志（不给用户看技术细节）。
Future<ParkDatabase> openParkDatabaseFile(
  String path, {
  void Function(String message)? log,
}) async {
  final File file = File(path);
  await file.parent.create(recursive: true);

  final ParkDatabase first = ParkDatabase(NativeDatabase(file));
  try {
    await _probe(first);
    return first;
  } catch (error) {
    log?.call('数据库打开失败，准备回退：$error');
    await first.close();
  }

  final File broken =
      File('$path.broken-${DateTime.now().millisecondsSinceEpoch}');
  try {
    if (await file.exists()) await file.rename(broken.path);
    log?.call('已把无法打开的库移到 ${broken.path}');
  } on FileSystemException catch (error) {
    log?.call('坏库改名失败（继续用新库）：$error');
  }

  final ParkDatabase fresh = ParkDatabase(NativeDatabase(file));
  await _probe(fresh);
  return fresh;
}

/// 内存库（测试 / 预览用）。
ParkDatabase openInMemoryParkDatabase() => ParkDatabase(NativeDatabase.memory());

/// 真正触发打开：drift 是懒打开的，跑一条查询才会执行 onCreate / onUpgrade。
Future<void> _probe(ParkDatabase db) async {
  final List<QueryRow> rows =
      await db.customSelect('SELECT count(*) AS c FROM sqlite_master').get();
  if (rows.isEmpty) {
    throw StateError('sqlite_master 查询没有返回行');
  }
}
