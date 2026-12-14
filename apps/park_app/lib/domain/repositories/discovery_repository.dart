import '../models/discovery_feed.dart';

/// 发现页数据源：一次取回「继续看 + 最新更新 + 榜单」。
///
/// 只依赖 Domain 模型；不认 drift、不碰网络、不 import Flutter。
abstract interface class DiscoveryRepository {
  /// 取发现页全量数据（分类过滤在页面内存里做，切换分类不再请求）。
  Future<DiscoveryFeed> feed();
}
