import 'package:flutter/foundation.dart';
import 'package:park_protocol/park_protocol.dart';

/// 单个源的运行时诊断记录（给「源与插件」页展示：访问过哪些域、最近错误、日志尾巴）。
class SourceDiagnosticsEntry {
  SourceDiagnosticsEntry(this.sourceId);

  final String sourceId;
  final Set<String> hosts = <String>{};
  final List<String> logs = <String>[];
  String? lastError;
  String? lastErrorCode;
  DateTime? lastUsedAt;

  static const int _maxLogs = 50;

  void log(String message) {
    logs.add(message);
    if (logs.length > _maxLogs) logs.removeAt(0);
    lastUsedAt = DateTime.now();
  }

  void error(ParkError error) {
    lastError = error.message;
    lastErrorCode = error.code.wire;
    lastUsedAt = DateTime.now();
  }
}

/// 所有源的诊断汇总；`ChangeNotifier` 便于页面订阅。
///
/// 记录来自 [WebViewSourceEngine] 的日志/失败与每次请求的域，**不持久化**
/// （重启清零，属运行时观察数据）。
class SourceDiagnostics extends ChangeNotifier {
  final Map<String, SourceDiagnosticsEntry> _byId = <String, SourceDiagnosticsEntry>{};

  SourceDiagnosticsEntry entry(String sourceId) =>
      _byId.putIfAbsent(sourceId, () => SourceDiagnosticsEntry(sourceId));

  List<SourceDiagnosticsEntry> get all => _byId.values.toList(growable: false);

  void log(String sourceId, String message) {
    entry(sourceId).log(message);
    notifyListeners();
  }

  void host(String sourceId, String host) {
    final SourceDiagnosticsEntry e = entry(sourceId);
    if (e.hosts.add(host)) notifyListeners();
  }

  void error(String sourceId, ParkError error) {
    entry(sourceId).error(error);
    notifyListeners();
  }

  /// 某源当前状态：`ok` / `error` / `idle`。
  String statusOf(String sourceId) {
    final SourceDiagnosticsEntry? e = _byId[sourceId];
    if (e == null || e.lastUsedAt == null) return 'idle';
    return e.lastErrorCode == null ? 'ok' : 'error';
  }

  void clear(String sourceId) {
    _byId.remove(sourceId);
    notifyListeners();
  }
}
