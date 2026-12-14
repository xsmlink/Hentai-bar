import 'package:park_protocol/park_protocol.dart';

/// 源运行时引擎的统一抽象（`SPEC.md` 5.1：Android 用 WebView 池，桌面/CI 用 Node 子进程）。
///
/// 引擎只做三件事：装载一个源脚本、按方法调用、释放。
/// 形状校验不在这里做——那是宿主（`RuntimeContentSession`）的责任。
abstract interface class SourceEngine {
  /// 装载源：给源 id 与脚本正文（Venera `ComicSource` 或 Park `main.js`）。
  Future<void> load({
    required String sourceId,
    required String sourceCode,
    Map<String, Object?> store = const <String, Object?>{},
  });

  /// 调用一个方法（`feed` / `search` / `detail` / `chapter`），返回**已解码**的 JSON。
  ///
  /// 失败抛 [ParkError]：协议错误码来自引擎，形状/限额由调用方再校验。
  Future<Object?> invoke(String method, Map<String, Object?> params);

  /// 释放底层资源（WebView / 子进程）。
  Future<void> dispose();
}

/// 引擎能力不足（例如当前平台还没有对应的运行时后端）时抛这个。
class EngineUnavailable extends ParkError {
  EngineUnavailable(String message)
      : super(ErrorCode.unsupported, message, method: null);
}
