import '../models/source_entry.dart';

/// 已安装源的查询口子（P3-c 新增；`SPEC.md` 9.1 `sources` / 第 13 章安装流程）。
///
/// 只读 + 启停：安装/更新/回滚属于第 13 章工具链，不在本接口范围内。
abstract interface class SourcesRepository {
  /// 全部已安装源，按 id 升序（稳定顺序，UI 不用二次排序）。
  Future<List<SourceEntry>> installed();

  /// 取单个源，不存在返回 `null`。
  Future<SourceEntry?> find(String sourceId);

  /// 启用 / 停用（停用不卸载，保留 store 与 Cookie）。
  Future<void> setEnabled(String sourceId, {required bool enabled});
}
