/// 引擎抽象与源包（`docs/contracts/p1-api.md` §5.2、`SPEC.md` 5.2）。
library;

import 'package:park_protocol/park_protocol.dart';

/// 一个已加载的 JS 源插件实例。
///
/// 一次只跑一个 invoke（`SPEC.md` 5.2：单个 WebView/进程即串行），由 [InstancePool]
/// 保证同一实例不会被并发复用。
abstract interface class EngineInstance {
  /// 执行一次方法调用，返回引擎的原始 JSON 文本：
  /// `{"ok":true,"data":{...}}` 或 `{"ok":false,"error":{code,message}}`。
  ///
  /// 失败语义（超时、进程退出、传输错误）由实现抛 [ParkError]；形状校验不在这里做
  /// ——那是宿主 `RuntimeHost` 的责任（`SPEC.md` 5.4）。
  Future<String> invoke(String method, Map<String, Object?> params);

  /// 销毁实例（关 WebView / 杀进程）。调用后实例不可再用。
  Future<void> dispose();
}

/// 引擎工厂：按源包创建实例。
abstract interface class EngineFactory {
  Future<EngineInstance> create(SourcePackage pkg);
}

/// 一个已安装的源包。`manifest` 在入池前已通过 [ManifestParser] 校验。
class SourcePackage {
  const SourcePackage({
    required this.sourceId,
    required this.dir,
    required this.manifest,
  });

  /// 与 `manifest.id` 一致，作为存储/缓存/权限的主键。
  final String sourceId;

  /// 插件目录的绝对路径（含 `main.js` 与 `assets/`）。
  final String dir;

  final Manifest manifest;

  /// 该源声明的媒体类型集合（形状校验要它）。
  Set<MediaKind> get mediaKinds => manifest.mediaKindSet;

  @override
  String toString() => 'SourcePackage($sourceId @ $dir)';
}
