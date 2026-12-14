import 'package:drift/drift.dart';

/// 备份往返用例要在同一进程里同时开两个库（源库 + 空库），drift 的
/// 「同一执行器上建了多个数据库实例」提醒只对共用执行器的场景有意义，
/// 内存库各自独立，这里显式关掉，免得测试输出被警告淹没。
void configureDriftForTests() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
}
