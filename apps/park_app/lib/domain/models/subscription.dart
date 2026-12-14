import 'package:park_protocol/park_protocol.dart';

/// 订阅（追更）：关注的某部作品 + 上次检查时的章节数，用来判断「有新章」。
class Subscription {
  const Subscription({
    required this.sourceId,
    required this.work,
    required this.chapterCount,
    this.latestTitle,
    this.checkedAt,
    this.hasUpdate = false,
  });

  final String sourceId;
  final Work work;

  /// 上次检查时的章节数（对比新值判断更新）。
  final int chapterCount;
  final String? latestTitle;
  final DateTime? checkedAt;

  /// 上次检查后发现章节变多了。
  final bool hasUpdate;

  String get key => '$sourceId/${work.id}';

  Subscription copyWith({
    int? chapterCount,
    String? latestTitle,
    DateTime? checkedAt,
    bool? hasUpdate,
  }) =>
      Subscription(
        sourceId: sourceId,
        work: work,
        chapterCount: chapterCount ?? this.chapterCount,
        latestTitle: latestTitle ?? this.latestTitle,
        checkedAt: checkedAt ?? this.checkedAt,
        hasUpdate: hasUpdate ?? this.hasUpdate,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'sourceId': sourceId,
        'work': <String, Object?>{
          'id': work.id,
          'title': work.title,
          'tags': work.tags,
          'mediaKind': work.mediaKind.wire,
          'author': work.author,
          'cover': work.cover,
          'summary': work.summary,
          'latest': work.latest,
        },
        'chapterCount': chapterCount,
        'latestTitle': latestTitle,
        'checkedAt': checkedAt?.millisecondsSinceEpoch,
        'hasUpdate': hasUpdate,
      };

  static Subscription? fromJson(Object? json) {
    if (json is! Map) return null;
    final Object? w = json['work'];
    if (w is! Map) return null;
    final MediaKind? kind = MediaKind.byWire(w['mediaKind'] as String?);
    final Object? id = w['id'];
    if (kind == null || id is! String) return null;
    return Subscription(
      sourceId: '${json['sourceId']}',
      work: Work(
        id: id,
        title: '${w['title'] ?? id}',
        tags: <String>[for (final Object? t in (w['tags'] as List?) ?? <Object?>[]) '$t'],
        mediaKind: kind,
        author: w['author'] as String?,
        cover: w['cover'] as String?,
        summary: w['summary'] as String?,
        latest: w['latest'] as String?,
      ),
      chapterCount: json['chapterCount'] is int ? json['chapterCount']! as int : 0,
      latestTitle: json['latestTitle'] as String?,
      checkedAt: json['checkedAt'] is int
          ? DateTime.fromMillisecondsSinceEpoch(json['checkedAt']! as int)
          : null,
      hasUpdate: json['hasUpdate'] == true,
    );
  }
}
