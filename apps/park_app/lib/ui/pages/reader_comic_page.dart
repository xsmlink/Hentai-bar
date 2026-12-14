import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart' show ComicPage;

import '../../media/comic/comic_models.dart';
import '../../media/image/image_cache.dart';
import '../../media/image/image_decoder.dart';
import '../../media/image/image_pipeline.dart';
import '../tokens/tokens.dart';
import '../widgets/media_page_indicator.dart';
import '../widgets/media_page_tile.dart';
import '../widgets/media_reader_toolbar.dart';

/// 切章方向（左右滑动 / 底栏按钮共用）。
enum ComicChapterStep { previous, next }

/// 漫画阅读器：纵向连续滚动 + 双击 2x + ±2 页预加载 + 裁白边开关 + 页号悬浮条。
///
/// 数据（页 / 章节）由调用方给，解码器可注入（`SPEC.md` 8.1 第 3 条），
/// 页面本身不碰网络、不认识站点。
class ComicReaderPage extends StatefulWidget {
  const ComicReaderPage({
    super.key,
    required this.sourceId,
    required this.workId,
    required this.chapter,
    required this.decoder,
    this.initialPage = 0,
    this.cropMargins = true,
    this.wifi = true,
    this.cache,
    this.onPageChanged,
    this.onChapterChanged,
    this.onPreload,
    this.onNeighborChapterPreload,
  });

  final String sourceId;
  final String workId;
  final ComicChapter chapter;

  /// 解码器（真实实现走 isolate + `instantiateImageCodec`，测试注入合成解码器）。
  final ImageDecoder decoder;
  final int initialPage;
  final bool cropMargins;
  final bool wifi;
  final MediaImageCache? cache;

  final ValueChanged<int>? onPageChanged;
  final ValueChanged<ComicChapterStep>? onChapterChanged;

  /// 当前预加载窗口（页序号），测试用来断言 ±2。
  final ValueChanged<List<int>>? onPreload;

  /// 相邻章预取页数（仅 Wi-Fi 生效，`SPEC.md` 8.1 第 5 条）。
  final ValueChanged<int>? onNeighborChapterPreload;

  @override
  State<ComicReaderPage> createState() => ComicReaderPageState();
}

class ComicReaderPageState extends State<ComicReaderPage> {
  static const ComicPreloadPolicy _policy = ComicPreloadPolicy();
  static const double _zoomScale = 2;

  /// 页与页之间留 1 px 缝：既当分隔线，也让浮点取整不会把列撑溢出。
  static const double _pageHeightSlack = 1;

  late final ImagePipeline _pipeline = ImagePipeline(
    decoder: widget.decoder,
    cache: widget.cache,
    cropMargins: widget.cropMargins,
  );

  final ScrollController _scroll = ScrollController();
  final TransformationController _zoom = TransformationController();
  final Map<int, PreparedImage> _images = <int, PreparedImage>{};
  final Set<int> _requested = <int>{};

  late int _index;
  bool _zoomed = false;
  bool _crop = true;
  bool _neighborRequested = false;
  bool _loadFailed = false;
  double _itemHeight = 1;

  int get _pageCount => widget.chapter.pages.length;

  /// 页宽高比（宽 / 高）。
  double get _pageAspect {
    for (final ComicPage page in widget.chapter.pages) {
      final int w = page.width ?? 0;
      final int h = page.height ?? 0;
      if (w > 0 && h > 0) return w / h;
    }
    return 3 / 4;
  }

  @override
  void initState() {
    super.initState();
    _index = _pageCount == 0
        ? 0
        : widget.initialPage.clamp(0, _pageCount - 1).toInt();
    _crop = widget.cropMargins;
    _scroll.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureWindow(_index);
      if (_index > 0) _scrollTo(_index);
      if (_pageCount > 0) widget.onPageChanged?.call(_index);
    });
  }

  @override
  void didUpdateWidget(covariant ComicReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cropMargins != widget.cropMargins) {
      _setCrop(widget.cropMargins);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_handleScroll);
    _scroll.dispose();
    _zoom.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ 预加载
  void _ensureWindow(int index) {
    if (_pageCount == 0) return;
    final List<int> window = _policy.window(index, _pageCount);
    widget.onPreload?.call(window);
    for (final int pageIndex in window) {
      if (_requested.add(pageIndex)) {
        _load(pageIndex);
      }
    }
    final int neighborPages = _policy.neighborPages(wifi: widget.wifi);
    if (!_neighborRequested &&
        neighborPages > 0 &&
        index >= _pageCount - 1) {
      _neighborRequested = true;
      widget.onNeighborChapterPreload?.call(neighborPages);
    }
  }

  Future<void> _load(int index) async {
    final page = widget.chapter.pages[index];
    final String key = widget.chapter.cacheKeyFor(
      sourceId: widget.sourceId,
      workId: widget.workId,
      pageIndex: index,
    );
    final Map<String, String>? headers = page.headers?.map(
      (String field, Object? value) =>
          MapEntry<String, String>(field, '${value ?? ''}'),
    );
    try {
      final PreparedImage prepared = await _pipeline.prepare(
        key: key,
        url: page.url,
        headers: headers,
      );
      if (!mounted) return;
      setState(() {
        _images[index] = prepared;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _requested.remove(index);
        _loadFailed = true;
      });
    }
  }

  void _retryFailed() {
    setState(() {
      _loadFailed = false;
      _requested.clear();
    });
    _ensureWindow(_index);
  }

  // ------------------------------------------------------------ 滚动 / 页号
  void _handleScroll() {
    if (!_scroll.hasClients) return;
    final double height = _itemHeight <= 0 ? 1 : _itemHeight;
    final int next = (_scroll.position.pixels / height).round().clamp(
          0,
          _pageCount == 0 ? 0 : _pageCount - 1,
        );
    if (next != _index) {
      setState(() => _index = next);
      widget.onPageChanged?.call(next);
      _ensureWindow(next);
    }
  }

  void _scrollTo(int index) {
    if (!_scroll.hasClients) return;
    final double target = index * _itemHeight;
    if (target <= _scroll.position.maxScrollExtent) {
      _scroll.jumpTo(target);
    }
  }

  // ------------------------------------------------------------ 缩放 / 裁边
  void _toggleZoom() {
    final bool zoomIn = !_zoomed;
    setState(() => _zoomed = zoomIn);
    _zoom.value = zoomIn
        ? (Matrix4.diagonal3Values(_zoomScale, _zoomScale, 1)
          ..setTranslationRaw(0, 0, 0))
        : Matrix4.identity();
  }

  void _setCrop(bool value) {
    if (_crop == value) return;
    setState(() {
      _crop = value;
      _pipeline.cropMargins = value;
    });
    // 已缓存的图重算裁边量（命中缓存，不重新解码）。
    for (final int index in _requested.toList()) {
      _load(index);
    }
  }

  void _goStep(ComicChapterStep step) {
    widget.onChapterChanged?.call(step);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            MediaReaderTopBar(
              title: widget.chapter.title,
              subtitle: '第 ${widget.chapter.index} 章',
              actions: <Widget>[
                IconButton(
                  tooltip: _crop ? '关闭裁白边' : '开启裁白边',
                  onPressed: () => _setCrop(!_crop),
                  icon: Icon(
                    _crop
                        ? Icons.crop_free_rounded
                        : Icons.crop_portrait_rounded,
                  ),
                ),
              ],
            ),
            Expanded(
              child: _pageCount == 0
                  ? Center(
                      child: Text(
                        '这一章还没有页面。',
                        style: theme.textTheme.bodyMedium,
                      ),
                    )
                  : LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints constraints) {
                        final double width = constraints.maxWidth;
                        final double pageHeight =
                            width / _pageAspect + _pageHeightSlack;
                        _itemHeight = pageHeight;
                        return _buildViewport(pageHeight: pageHeight);
                      },
                    ),
            ),
            if (_loadFailed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ParkSpacing.lg,
                  vertical: ParkSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '有几页没打开，稍后重试一下。',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _retryFailed,
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            MediaReaderBottomBar(
              progressLabel: '${_pageCount == 0 ? 0 : _index + 1} / $_pageCount',
              onPrevious: () => _goStep(ComicChapterStep.previous),
              onNext: () => _goStep(ComicChapterStep.next),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport({required double pageHeight}) {
    return Stack(
      children: <Widget>[
        InteractiveViewer(
          transformationController: _zoom,
          minScale: 1,
          maxScale: 4,
          panEnabled: _zoomed,
          scaleEnabled: false,
          child: GestureDetector(
            onDoubleTap: _toggleZoom,
            onHorizontalDragEnd: (DragEndDetails details) {
              if (_zoomed) return;
              final double velocity = details.primaryVelocity ?? 0;
              if (velocity < -400) _goStep(ComicChapterStep.next);
              if (velocity > 400) _goStep(ComicChapterStep.previous);
            },
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.zero,
              itemExtent: pageHeight,
              itemCount: _pageCount,
              itemBuilder: (BuildContext context, int index) {
                // 页高按源声明的宽高比估算后固定，滚动位置才可精确推算页号；
                // 超出这一格的极长页（切片的图）交给 OverflowBox 裁切显示。
                return SizedBox(
                  height: pageHeight,
                  width: double.infinity,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    child: MediaPageTile(
                      key: ValueKey<int>(index),
                      image: _images[index],
                      pageNumber: index + 1,
                      loading: _requested.contains(index),
                      defaultAspectRatio: _pageAspect,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: ParkSpacing.md,
          child: IgnorePointer(
            child: Center(
              child: MediaPageIndicator(
                icon: Icons.auto_stories_outlined,
                label: '${_index + 1} / $_pageCount',
                detail: _zoomed ? '2x' : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
