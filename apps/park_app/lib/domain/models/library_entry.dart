import 'package:park_protocol/park_protocol.dart';

/// 书架条目：一条「这个源里的这部作品」的记录。
///
/// 作品本体直接复用协议实体 [Work]，不重造字段（来源、标题、封面、媒体类型
/// 都以协议为准），这里只加壳自己的收藏 / 最近阅读语义。
class LibraryEntry {
  const LibraryEntry({
    required this.sourceId,
    required this.work,
    this.favorite = false,
    this.lastReadAt,
    this.progressLabel,
    this.groupId,
  });

  /// 所属源 id（manifest.id）。
  final String sourceId;
  final Work work;
  final bool favorite;

  /// 最近一次阅读时间，未读过为空。
  final DateTime? lastReadAt;

  /// 进度的人话描述（「第 12 话 / 共 40 话」）。
  final String? progressLabel;

  /// 收藏分组（空 = 默认分组）。
  final String? groupId;

  LibraryEntry copyWith({
    String? sourceId,
    Work? work,
    bool? favorite,
    DateTime? lastReadAt,
    String? progressLabel,
    String? groupId,
    bool clearGroup = false,
  }) {
    return LibraryEntry(
      sourceId: sourceId ?? this.sourceId,
      work: work ?? this.work,
      favorite: favorite ?? this.favorite,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      progressLabel: progressLabel ?? this.progressLabel,
      groupId: clearGroup ? null : (groupId ?? this.groupId),
    );
  }

  /// 收藏状态的唯一键：同一部作品跨源不共用（去重是 E5 的事）。
  LibraryKey get key => LibraryKey(sourceId: sourceId, workId: work.id);

  @override
  String toString() => 'LibraryEntry($sourceId/${work.id}, favorite=$favorite)';
}

/// 作品定位键。
class LibraryKey {
  const LibraryKey({required this.sourceId, required this.workId});

  final String sourceId;
  final String workId;

  @override
  bool operator ==(Object other) =>
      other is LibraryKey &&
      other.sourceId == sourceId &&
      other.workId == workId;

  @override
  int get hashCode => Object.hash(sourceId, workId);
}
