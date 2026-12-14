/// `HostPreferencePersistence` 的 drift 实现（`SPEC.md` 7.2「当前域」偏好落盘）。
///
/// 存在 `kv` 表，`ns = 'host'`、`key = sourceId`、`value = 域名`：
/// - 换域后写一次，下次启动 `HostPreference` 直接读回上次的当前域，不用从第一域重试；
/// - 按源隔离（key 是 sourceId），一个源的轮转不影响另一个源；
/// - `host` 命名空间**不进备份**（当前域跟设备所在网络有关，跨设备同步只会帮倒忙），
///   `backup.dart` 只导出 `setting` 命名空间。
library;

import 'package:park_runtime/park_runtime.dart';

import 'dao.dart';
import 'db.dart';

/// `kv` 里存宿主偏好的命名空间。
const String kHostNamespace = 'host';

/// 把 [HostPreference] 的当前域落到 `kv`，新实例读回同一个域。
class DriftHostPreferencePersistence implements HostPreferencePersistence {
  /// 直接用 DAO（共享时钟与事务）。
  DriftHostPreferencePersistence(this.dao);

  /// 从数据库现取一个 DAO；[clock] 只影响 `updated_at`，不影响读写结果。
  DriftHostPreferencePersistence.forDatabase(
    ParkDatabase db, {
    int Function()? clock,
  }) : dao = ParkDao(db, clock: clock);

  final ParkDao dao;

  @override
  Future<String?> load(String sourceId) {
    return dao.getKv(kHostNamespace, sourceId);
  }

  @override
  Future<void> save(String sourceId, String host) {
    return dao.putKv(kHostNamespace, sourceId, host);
  }

  /// 清掉某源的当前域（卸载源时用）。
  ///
  /// 与 `MemoryHostPreference.clear` 的约定一致：写空串而不是删行——
  /// 「空串 = 没有偏好」，`hydrate` 会忽略它，所以新实例不会把旧域读回来；
  /// 删行会让「已清」和「从没写过」不可区分（下次 hydrate 仍会尝试落盘的旧值）。
  Future<void> clear(String sourceId) {
    return dao.putKv(kHostNamespace, sourceId, '');
  }
}
