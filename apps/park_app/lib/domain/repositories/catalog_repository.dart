import '../models/catalog_source.dart';

/// 源目录（Venera `index.json`）：列出可安装的源、已安装状态、启停。
///
/// 这是「源与插件」页和发现页站点货架的数据来源。实现可以是本地索引、网络索引或内存。
abstract interface class CatalogRepository {
  /// 全部源（已安装的排前面，其余按索引顺序）。
  Future<List<CatalogSource>> all();

  /// 安装：下载源脚本到本机并登记（实现决定落盘方式）。
  Future<void> install(String key);

  /// 卸载：删脚本，保留 store 与 Cookie（SPEC 5.3：按 id 保留，更新只替换代码）。
  Future<void> uninstall(String key);

  /// 读取已安装源脚本正文；未安装返回 null。
  Future<String?> scriptOf(String key);

  /// 启用 / 停用（停用不卸载）。
  Future<void> setEnabled(String key, {required bool enabled});
}
