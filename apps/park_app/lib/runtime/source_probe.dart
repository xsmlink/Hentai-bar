import 'package:park_protocol/park_protocol.dart';

import '../domain/models/content_session.dart';

/// 一次源自检的结果（给源管理页直接展示，也写进运行时诊断）。
class SourceProbeResult {
  const SourceProbeResult({
    required this.ok,
    required this.feedCount,
    required this.detailTitle,
    required this.chapterCount,
    required this.elapsed,
    this.errorCode,
    this.errorMessage,
  });

  final bool ok;
  final int feedCount;
  final String? detailTitle;
  final int chapterCount;
  final Duration elapsed;
  final String? errorCode;
  final String? errorMessage;

  /// 一句话结论（不暴露堆栈，只给用户能懂的话）。
  String get summary {
    if (!ok) {
      return '自检失败：${errorCode ?? ErrorCode.internal.wire} · ${errorMessage ?? '源没有返回可用数据'}';
    }
    return '自检通过：feed $feedCount 条 · 《${detailTitle ?? '-'}》$chapterCount 章 · ${elapsed.inMilliseconds} ms';
  }
}

/// 对某个已安装源跑一遍「feed → 第一条详情」，确认运行时真的能取到内容。
///
/// 这是装完源后的第一道验证：能在自检里通过，发现问题就只会是具体页面/图片层面的事。
class SourceProbe {
  const SourceProbe(this.session);

  final ContentSession session;

  Future<SourceProbeResult> run(String sourceId) async {
    final Stopwatch watch = Stopwatch()..start();
    try {
      final List<Work> feed = await session.feed(sourceId);
      if (feed.isEmpty) {
        watch.stop();
        return SourceProbeResult(
          ok: false,
          feedCount: 0,
          detailTitle: null,
          chapterCount: 0,
          elapsed: watch.elapsed,
          errorCode: ErrorCode.notfound.wire,
          errorMessage: 'feed 是空的（源没返回条目，或分类需要参数）',
        );
      }
      final Work first = feed.first;
      final WorkDetail detail = await session.loadDetail(sourceId, first.id);
      watch.stop();
      return SourceProbeResult(
        ok: detail.chapters.isNotEmpty,
        feedCount: feed.length,
        detailTitle: detail.work.title,
        chapterCount: detail.chapters.length,
        elapsed: watch.elapsed,
        errorCode: detail.chapters.isEmpty ? ErrorCode.notfound.wire : null,
        errorMessage: detail.chapters.isEmpty ? '详情里没有章节' : null,
      );
    } on ParkError catch (e) {
      watch.stop();
      return SourceProbeResult(
        ok: false,
        feedCount: 0,
        detailTitle: null,
        chapterCount: 0,
        elapsed: watch.elapsed,
        errorCode: e.code.wire,
        errorMessage: e.message,
      );
    } catch (e) {
      watch.stop();
      return SourceProbeResult(
        ok: false,
        feedCount: 0,
        detailTitle: null,
        chapterCount: 0,
        elapsed: watch.elapsed,
        errorCode: ErrorCode.internal.wire,
        errorMessage: '$e',
      );
    }
  }
}
