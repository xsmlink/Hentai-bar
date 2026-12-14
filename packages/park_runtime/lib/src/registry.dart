/// 已安装源的注册表（`SPEC.md` 5.4 第一步：`registry.get(sourceId)`）。
library;

import 'engine.dart';

/// 源注册表抽象。P1 只需内存实现；持久化安装表由存储层接。
abstract interface class SourceRegistry {
  /// 按 id 取源包；未安装返回 `null`（宿主据此报 `E_NOTFOUND`）。
  SourcePackage? get(String sourceId);

  /// 列出全部已安装源。
  List<SourcePackage> list();

  /// 登记/覆盖一个源。
  void put(SourcePackage pkg);

  /// 移除一个源；返回是否真的移除了。
  bool remove(String sourceId);
}

/// 内存实现（P1 用；`dart test` 与 smoke 都靠它）。
class MemorySourceRegistry implements SourceRegistry {
  final Map<String, SourcePackage> _packages = <String, SourcePackage>{};

  @override
  SourcePackage? get(String sourceId) => _packages[sourceId];

  @override
  List<SourcePackage> list() => List<SourcePackage>.unmodifiable(_packages.values);

  @override
  void put(SourcePackage pkg) {
    _packages[pkg.sourceId] = pkg;
  }

  @override
  bool remove(String sourceId) => _packages.remove(sourceId) != null;
}
