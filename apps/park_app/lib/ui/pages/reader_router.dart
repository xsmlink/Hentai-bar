import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/content_session.dart';
import '../../media/comic/comic_models.dart';
import '../../media/image/image_decoder.dart';
import '../../media/image/network_image_decoder.dart';
import '../../media/novel/novel_models.dart';
import '../../media/video/default_player.dart';
import '../../media/video/player_controller.dart';
import '../tokens/tokens.dart';
import 'player_page.dart';
import 'reader_comic_page.dart';
import 'reader_novel_page.dart';

/// 按 `mediaKind` 把一章内容路由到对应阅读器（`SPEC.md` 3.2 数据流末梢）。
///
/// 壳不理解 url 背后是什么，只按 `kind` 选管线（4.3 约定）；数据由
/// [ContentSession] 给，阅读器组件只收「已经校验过的载荷」。
class ReaderRouter extends StatefulWidget {
  const ReaderRouter({
    super.key,
    required this.session,
    required this.sourceId,
    required this.workId,
    required this.chapter,
    this.initialCharOffset = 0,
    this.initialPage = 0,
    this.cropMargins = true,
    this.playerFactory,
    this.onBack,
    this.onChapterChanged,
    this.onProgress,
  });

  final ContentSession session;
  final String sourceId;
  final String workId;
  final Chapter chapter;
  final int initialCharOffset;
  final int initialPage;
  final bool cropMargins;

  /// 播放器工厂；默认用 [FakePlayerController]（演示/测试），生产注入真实适配器。
  final PlayerController Function()? playerFactory;

  final VoidCallback? onBack;
  final ValueChanged<Chapter>? onChapterChanged;

  /// 进度回调（charOffset / page / 秒），由调用方落库。
  final void Function(Chapter chapter, int position)? onProgress;

  @override
  State<ReaderRouter> createState() => _ReaderRouterState();
}

/// 把播放器的按秒落库转成路由层的进度回调。
class _CallbackProgressSink implements ProgressSink {
  _CallbackProgressSink({required this.onSave});

  final void Function(int seconds) onSave;

  @override
  Future<void> save({required String chapterId, required int seconds}) async {
    onSave(seconds);
  }
}

class _ReaderRouterState extends State<ReaderRouter> {
  ChapterContent? _content;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
    });
    try {
      final ChapterContent content =
          await widget.session.loadChapter(widget.sourceId, widget.chapter.id);
      if (!mounted) return;
      setState(() => _content = content);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant ReaderRouter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chapter.id != widget.chapter.id) {
      _content = null;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ChapterContent? content = _content;
    if (_failed) {
      return _shellError();
    }
    if (content == null) {
      return Scaffold(
        appBar: AppBar(leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onBack)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final ChapterPayload payload = content.payload;
    // 阅读器各自管自己的 AppBar / 浮层，但「系统返回 / 边缘侧滑」统一在这里兜住：
    // 否则漫画阅读器（无 AppBar）会把用户困在页里（真机必现）。
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) widget.onBack?.call();
      },
      child: Stack(
        children: <Widget>[
          _readerFor(payload),
          // 只有漫画阅读器没有自己的返回入口（播放器/小说页各自有），
          // 所以这层悬浮返回键**只在漫画时显示**，避免出现两个「返回」。
          if (payload is ComicPayload)
            Positioned(
              top: ParkSpacing.sm,
              left: ParkSpacing.sm,
              child: SafeArea(
                child: Material(
                  color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.72),
                  shape: const CircleBorder(),
                  elevation: ParkLayers.hairline,
                  child: IconButton(
                    tooltip: '返回',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: widget.onBack,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _shellError() => Scaffold(
        appBar: AppBar(leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onBack)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('这一章暂时打不开'),
              SizedBox(height: ParkSpacing.md),
              OutlinedButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ),
      );

  /// 按内容载荷挑阅读器（三种媒体各自的页面）。
  Widget _readerFor(ChapterPayload payload) {
    switch (payload) {
      case ComicPayload(:final List<ComicPage> pages):
        return ComicReaderPage(
          sourceId: widget.sourceId,
          workId: widget.workId,
          chapter: ComicChapter(
            id: widget.chapter.id,
            title: widget.chapter.title,
            pages: pages,
            index: widget.chapter.index,
          ),
          decoder: _decoderFor(pages),
          initialPage: widget.initialPage,
          cropMargins: widget.cropMargins,
          onChapterChanged: (ComicChapterStep step) => _stepChapter(step),
          onPageChanged: (int page) => widget.onProgress?.call(widget.chapter, page),
        );
      case NovelPayload(:final String content, :final String? title):
        return NovelReaderPage(
          chapter: NovelChapter(
            id: widget.chapter.id,
            title: title ?? widget.chapter.title,
            text: content,
            index: widget.chapter.index,
          ),
          initialCharOffset: widget.initialCharOffset,
          onProgress: (NovelChapter chapter, int charOffset, int _) =>
              widget.onProgress?.call(widget.chapter, charOffset),
        );
      case VideoPayload(:final List<VideoStream> streams):
        return _buildPlayer(VideoSource.fromChapter(
          title: widget.chapter.title,
          streams: streams,
          subtitles: streams.expand((VideoStream s) => s.subtitles).toList(),
        ));
    }
  }

  /// 播放页：默认按流地址选实现（http → 真实播放，synthetic → 假控制器），测试可注入。
  Widget _buildPlayer(VideoSource source) {
    final PlayerController controller = (widget.playerFactory ?? () => defaultPlayerFor(source))();
    return PlayerPage(
      controller: controller,
      source: source,
      chapterId: widget.chapter.id,
      onNextEpisode: null,
      progressSink: _CallbackProgressSink(
        onSave: (int seconds) => widget.onProgress?.call(widget.chapter, seconds),
      ),
    );
  }

  /// 真源给的是 http(s) 地址 → 用真实下载解码；演示数据是 synthetic:// → 用合成解码器。
  ImageDecoder _decoderFor(List<ComicPage> pages) {
    if (pages.isNotEmpty && pages.first.url.startsWith('http')) {
      return NetworkImageDecoder();
    }
    return SyntheticImageDecoder();
  }

  void _stepChapter(ComicChapterStep step) {
    widget.onChapterChanged?.call(widget.chapter);
  }
}
