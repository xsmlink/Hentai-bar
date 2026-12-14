import 'package:park_protocol/park_protocol.dart';

/// 发现页的分类频道（「全部」不额外过滤）。
///
/// 分类只影响内容区，不触发整页重建（见 `DiscoveryPage`）。
enum DiscoveryCategory {
  all('全部', null),
  comic('漫画', MediaKind.comic),
  novel('小说', MediaKind.novel),
  video('视频', MediaKind.video);

  const DiscoveryCategory(this.label, this.kind);

  final String label;

  /// 该频道对应的媒体类型；「全部」为 null。
  final MediaKind? kind;

  bool matches(MediaKind media) => kind == null || kind == media;
}

/// 发现页的一条条目：协议作品 + 提供它的源 + 展示用的上下文。
///
/// 不重造作品字段：标题 / 封面 / 标签 / 媒体类型都以 `park_protocol.Work` 为准。
class DiscoveryItem {
  const DiscoveryItem({
    required this.sourceId,
    required this.sourceName,
    required this.work,
    this.latestText,
    this.heat,
    this.rank,
    this.progressLabel,
    this.progress = 0,
    this.updatedAt,
  });

  /// 所属源 id（manifest.id 的域侧视图）。
  final String sourceId;

  /// 源展示名（只显示，不参与路由）。
  final String sourceName;
  final Work work;

  /// 最新更新文案（「第 40 话 归航」）。
  final String? latestText;

  /// 热度（榜单排序与大数字显示）。
  final int? heat;

  /// 榜单序号（1 起）。
  final int? rank;

  /// 继续看的进度文案（「第 12 话 / 共 40 话」）。
  final String? progressLabel;

  /// 继续看的进度比例 0–1。
  final double progress;
  final DateTime? updatedAt;

  MediaKind get mediaKind => work.mediaKind;

  bool matches(DiscoveryCategory category) => category.matches(mediaKind);

  DiscoveryItem copyWith({
    String? sourceId,
    String? sourceName,
    Work? work,
    String? latestText,
    int? heat,
    int? rank,
    String? progressLabel,
    double? progress,
    DateTime? updatedAt,
  }) {
    return DiscoveryItem(
      sourceId: sourceId ?? this.sourceId,
      sourceName: sourceName ?? this.sourceName,
      work: work ?? this.work,
      latestText: latestText ?? this.latestText,
      heat: heat ?? this.heat,
      rank: rank ?? this.rank,
      progressLabel: progressLabel ?? this.progressLabel,
      progress: progress ?? this.progress,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() => 'DiscoveryItem($sourceId/${work.id}, ${work.title})';
}

/// 发现页一屏要用的三块数据：继续看 / 最新更新 / 榜单。
///
/// 一次取全量，分类切换在内存里过滤：切换是零网络、零加载态的（`P0` 口径）。
class DiscoveryFeed {
  const DiscoveryFeed({
    required this.continueReading,
    required this.latest,
    required this.ranking,
    this.updatedAt,
  });

  const DiscoveryFeed.empty()
      : continueReading = const <DiscoveryItem>[],
        latest = const <DiscoveryItem>[],
        ranking = const <DiscoveryItem>[],
        updatedAt = null;

  final List<DiscoveryItem> continueReading;

  /// 最新更新（含全部媒体类型，页面按分类过滤）。
  final List<DiscoveryItem> latest;

  /// 榜单（全局，不随分类变化）。
  final List<DiscoveryItem> ranking;
  final DateTime? updatedAt;

  /// 某个分类下的最新更新。
  List<DiscoveryItem> latestOf(DiscoveryCategory category) {
    if (category == DiscoveryCategory.all) return latest;
    return latest
        .where((DiscoveryItem item) => item.matches(category))
        .toList(growable: false);
  }

  /// 某个分类下的继续看（「全部」原样返回）。
  List<DiscoveryItem> continueOf(DiscoveryCategory category) {
    if (category == DiscoveryCategory.all) return continueReading;
    return continueReading
        .where((DiscoveryItem item) => item.matches(category))
        .toList(growable: false);
  }

  bool get isEmpty => latest.isEmpty && continueReading.isEmpty && ranking.isEmpty;

  int get itemCount =>
      continueReading.length + latest.length + ranking.length;
}

/// 发现页的人话文案（错误码不上界面，`SPEC.md` 11.2）。
abstract final class DiscoveryCopy {
  static const String title = '发现';
  static const String searchHint = '搜索作品、作者或标签';
  static const String continueSection = '继续看';
  static const String latestSection = '最新更新';
  static const String rankingSection = '榜单';
  static const String loading = '正在整理发现页…';
  static const String empty = '这里还没有内容，换个分类看看。';
  static const String emptyAction = '刷新';
  static const String failure = '发现页没能加载出来，稍后重试一下。';
  static const String retry = '重试';
}

/// 榜单热度的展示格式（1.2 万 / 3200）。
String formatHeat(int heat) {
  if (heat < 0) return '0';
  if (heat < 10000) return '$heat';
  final double wan = heat / 10000;
  return '${wan.toStringAsFixed(wan >= 10 ? 0 : 1)} 万';
}
