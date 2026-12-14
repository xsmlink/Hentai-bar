import 'dart:convert';

import 'package:park_data/park_data.dart';

import '../../domain/models/subscription.dart';
import '../../domain/repositories/subscriptions_repository.dart';

/// 订阅（追更）的 drift 实现：整体存进 `kv(ns='app.subs', key='list')` 的 JSON 数组。
///
/// 数量级是个位数到几百条，整体读写比拆表简单；表结构不用改，也不影响备份格式。
class DriftSubscriptionsRepository implements SubscriptionsRepository {
  DriftSubscriptionsRepository(ParkDatabase db, {int Function()? clock})
      : _dao = ParkDao(db, clock: clock);

  static const String kNamespace = 'app.subs';
  static const String kKey = 'list';

  final ParkDao _dao;

  Future<Map<String, Subscription>> _readAll() async {
    final String? raw = await _dao.getKv(kNamespace, kKey);
    if (raw == null || raw.isEmpty) return <String, Subscription>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <String, Subscription>{};
      return <String, Subscription>{
        for (final Object? item in decoded)
          if (Subscription.fromJson(item) case final Subscription s) s.key: s,
      };
    } catch (_) {
      return <String, Subscription>{};
    }
  }

  Future<void> _writeAll(Map<String, Subscription> items) => _dao.putKv(
        kNamespace,
        kKey,
        jsonEncode(<Object?>[for (final Subscription s in items.values) s.toJson()]),
      );

  @override
  Future<List<Subscription>> list() async {
    final Map<String, Subscription> items = await _readAll();
    final List<Subscription> out = items.values.toList()
      ..sort((Subscription a, Subscription b) {
        final int byUpdate = (b.hasUpdate ? 1 : 0).compareTo(a.hasUpdate ? 1 : 0);
        if (byUpdate != 0) return byUpdate;
        final DateTime? ta = a.checkedAt;
        final DateTime? tb = b.checkedAt;
        if (ta == null || tb == null) return 0;
        return tb.compareTo(ta);
      });
    return out;
  }

  @override
  Future<void> follow(Subscription subscription) async {
    final Map<String, Subscription> items = await _readAll();
    items[subscription.key] = subscription;
    await _writeAll(items);
  }

  @override
  Future<void> unfollow(String key) async {
    final Map<String, Subscription> items = await _readAll();
    items.remove(key);
    await _writeAll(items);
  }

  @override
  Future<bool> isFollowing(String key) async => (await _readAll()).containsKey(key);

  @override
  Future<void> updateCheck(String key, {required int chapterCount, String? latestTitle}) async {
    final Map<String, Subscription> items = await _readAll();
    final Subscription? old = items[key];
    if (old == null) return;
    items[key] = old.copyWith(
      chapterCount: chapterCount,
      latestTitle: latestTitle,
      checkedAt: DateTime.now(),
      hasUpdate: chapterCount > old.chapterCount,
    );
    await _writeAll(items);
  }
}
