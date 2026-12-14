import 'package:park_protocol/park_protocol.dart';

import '../models/library_entry.dart';

/// 书架仓库：收藏 + 最近阅读。
///
/// 这是 Domain 对外的口子；实现可以是内存（P3 假仓库）或 drift（后续），
/// UI 只认这个接口，不认识任何存储细节。
abstract interface class LibraryRepository {
  /// 收藏列表，按加入收藏的时间倒序。
  Future<List<LibraryEntry>> favorites();

  /// 最近阅读，按最近一次阅读时间倒序。
  Future<List<LibraryEntry>> recent({int limit = 20});

  /// 取单条（不存在返回 null）。
  Future<LibraryEntry?> find(LibraryKey key);

  /// 记住一部作品（打开详情时调用）：落库但不收藏，之后收藏/订阅才有对象。
  /// 已存在则刷新元数据，幂等。
  Future<void> remember(String sourceId, Work work);

  /// 设置收藏状态；幂等。
  Future<void> setFavorite(LibraryKey key, {required bool favorite});

  /// 现有收藏分组（去重、按出现顺序）；空列表表示还没建过分组。
  Future<List<String>> groups();

  /// 把一条收藏移入分组；[groupId] 为空表示移回默认分组。
  Future<void> setGroup(LibraryKey key, String? groupId);
}
