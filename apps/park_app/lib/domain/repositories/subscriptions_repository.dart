import '../models/subscription.dart';

/// 订阅（追更）仓库：只负责存与取，不负责联网检查（那是上层用例的事）。
abstract interface class SubscriptionsRepository {
  Future<List<Subscription>> list();

  Future<void> follow(Subscription subscription);

  Future<void> unfollow(String key);

  Future<bool> isFollowing(String key);

  /// 更新某条订阅的检查结果（章节数 / 最新章标题 / 是否有更新）。
  Future<void> updateCheck(String key, {required int chapterCount, String? latestTitle});
}
