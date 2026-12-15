import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/discovery_feed.dart';
import '../../domain/models/watch_list.dart';
import '../../domain/repositories/watch_list_repository.dart';
import 'fake_discovery_repository.dart' show DiscoverySeed;

/// 内存实现：演示/测试用。种子刻意和 `DemoContentSession` 的视频作品对齐，
/// 这样「发现 → 视频详情 → 续播标签」在演示数据里就成立。
class FakeWatchListRepository implements WatchListRepository {
  FakeWatchListRepository({
    this.latency = const Duration(milliseconds: 80),
    this.failure,
    bool seed = true,
  }) : _seeded = !seed;

  final Duration latency;
  final Object? failure;
  final List<String> calls = <String>[];

  /// 观看记录必须和发现页种子里的**同一条作品**对上 id，否则「续播」永远找不到。
  /// 所以这里不自己编 id，而是从发现种子按标题取那条作品（单一事实源）。
  static Work? _fromDiscovery(String title) {
    for (final DiscoveryItem item in DiscoverySeed.latest()) {
      if (item.work.title == title) return item.work;
    }
    return null;
  }

  final Map<String, WatchEntry> _later = <String, WatchEntry>{};
  final Map<String, WatchEntry> _history = <String, WatchEntry>{};

  bool _seeded;

  static String _key(String sourceId, String workId) => '$sourceId/$workId';

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final DateTime now = DateTime(2026, 12, 14, 20, 30);
    // 续播：第 2 集 12:34 / 共 24:00
    final Work mountainSea = _fromDiscovery('山与海之间') ??
        Work(id: 'work-mountain-sea', title: '山与海之间', tags: const <String>[], mediaKind: MediaKind.video);
    _history[_key('src-demo-video', mountainSea.id)] = WatchEntry(
      sourceId: 'src-demo-video',
      work: mountainSea,
      chapterId: 'video-1-c2',
      chapterTitle: '第 2 集 · 归航',
      chapterIndex: 2,
      positionSec: 754,
      durationSec: 1440,
      updatedAt: now.subtract(const Duration(hours: 5)),
    );
    // 稍后观看：还没开始看
    final Work nightStation = _fromDiscovery('夜行观测站') ??
        Work(id: 'video-2', title: '夜行观测站', tags: const <String>[], mediaKind: MediaKind.video);
    _later[_key('src-demo-video', nightStation.id)] = WatchEntry(
      sourceId: 'src-demo-video',
      work: nightStation,
      chapterId: 'video-2-c1',
      chapterTitle: '第 1 集',
      chapterIndex: 1,
      positionSec: 0,
      updatedAt: now.subtract(const Duration(days: 1)),
      laterOnly: true,
    );
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    await Future<void>.delayed(latency);
    final Object? error = failure;
    if (error != null) throw error;
    return body();
  }

  @override
  Future<List<WatchEntry>> later() => _guard(() async {
        _seed();
        final List<WatchEntry> list = _later.values.toList()
          ..sort((WatchEntry a, WatchEntry b) => b.updatedAt.compareTo(a.updatedAt));
        return list;
      });

  @override
  Future<List<WatchEntry>> history() => _guard(() async {
        _seed();
        final List<WatchEntry> list = _history.values
            .where((WatchEntry e) => !e.laterOnly)
            .toList()
          ..sort((WatchEntry a, WatchEntry b) => b.updatedAt.compareTo(a.updatedAt));
        return list;
      });

  @override
  Future<void> addToLater(WatchEntry entry) => _guard(() async {
        _seed();
        calls.add('addToLater:${entry.work.id}');
        _later.putIfAbsent(_key(entry.sourceId, entry.work.id), () => entry);
      });

  @override
  Future<void> recordProgress({
    required String sourceId,
    required String workId,
    required String chapterId,
    required String chapterTitle,
    required int chapterIndex,
    required int positionSec,
    int? durationSec,
  }) =>
      _guard(() async {
        _seed();
        calls.add('recordProgress:$workId#$chapterIndex@$positionSec');
        final Work work = _history[_key(sourceId, workId)]?.work ??
            _later[_key(sourceId, workId)]?.work ??
            Work(id: workId, title: workId, tags: const <String>[], mediaKind: MediaKind.video);
        final WatchEntry next = WatchEntry(
          sourceId: sourceId,
          work: work,
          chapterId: chapterId,
          chapterTitle: chapterTitle,
          chapterIndex: chapterIndex,
          positionSec: positionSec,
          durationSec: durationSec,
          updatedAt: DateTime.now(),
        );
        _history[_key(sourceId, workId)] = next;
        _later.remove(_key(sourceId, workId));
      });

  @override
  Future<WatchEntry?> resumeOf(String sourceId, String workId) => _guard(() async {
        _seed();
        return _history[_key(sourceId, workId)] ?? _later[_key(sourceId, workId)];
      });

  @override
  Future<bool> isLater(String sourceId, String workId) => _guard(() async {
        _seed();
        return _later.containsKey(_key(sourceId, workId));
      });

  @override
  Future<void> removeLater(String sourceId, String workId) => _guard(() async {
        _seed();
        calls.add('removeLater:$workId');
        _later.remove(_key(sourceId, workId));
      });

  @override
  Future<void> clearHistory() => _guard(() async {
        calls.add('clearHistory');
        _history.clear();
      });
}
