import 'dart:async';

import '../../domain/models/subscription.dart';
import '../../domain/repositories/subscriptions_repository.dart';

/// 内存实现：演示 / 测试用。
class FakeSubscriptionsRepository implements SubscriptionsRepository {
  FakeSubscriptionsRepository({
    List<Subscription>? initial,
    this.latency = const Duration(milliseconds: 60),
    this.failure,
  }) : _items = <String, Subscription>{
          for (final Subscription s in initial ?? const <Subscription>[]) s.key: s,
        };

  final Map<String, Subscription> _items;
  final Duration latency;
  final Object? failure;
  final List<String> calls = <String>[];

  Future<T> _guard<T>(FutureOr<T> Function() body) async {
    await Future<void>.delayed(latency);
    final Object? err = failure;
    if (err != null) throw err;
    return await body();
  }

  @override
  Future<List<Subscription>> list() => _guard(() {
        final List<Subscription> out = _items.values.toList()
          ..sort((Subscription a, Subscription b) {
            final int byUpdate = (b.hasUpdate ? 1 : 0).compareTo(a.hasUpdate ? 1 : 0);
            if (byUpdate != 0) return byUpdate;
            final DateTime? ta = a.checkedAt;
            final DateTime? tb = b.checkedAt;
            if (ta == null || tb == null) return 0;
            return tb.compareTo(ta);
          });
        return out;
      });

  @override
  Future<void> follow(Subscription subscription) => _guard(() async {
        calls.add('follow:${subscription.work.id}');
        _items[subscription.key] = subscription;
      });

  @override
  Future<void> unfollow(String key) => _guard(() async {
        calls.add('unfollow:$key');
        _items.remove(key);
      });

  @override
  Future<bool> isFollowing(String key) => _guard(() => _items.containsKey(key));

  @override
  Future<void> updateCheck(String key, {required int chapterCount, String? latestTitle}) =>
      _guard(() async {
        final Subscription? old = _items[key];
        if (old == null) return;
        _items[key] = old.copyWith(
          chapterCount: chapterCount,
          latestTitle: latestTitle,
          checkedAt: DateTime.now(),
          hasUpdate: chapterCount > old.chapterCount,
        );
      });
}
