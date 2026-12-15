import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../media/image/image_decoder.dart';
import '../tokens/tokens.dart';

/// 看图模式：横向逐张 + 双指缩放 + 缩略图条 + 单击显示/隐藏控件。
///
/// 与漫画阅读器（纵向连续）是两种不同的读法：图集/写真类内容横向翻更顺手，
/// 也便于逐张保存。页面只收协议里的 [ComicPage] 列表，不认站点。
class ImageGalleryPage extends StatefulWidget {
  const ImageGalleryPage({
    super.key,
    required this.title,
    required this.pages,
    this.initialIndex = 0,
    this.decoder,
    this.onIndexChanged,
    this.onBack,
    this.onSave,
  });

  final String title;
  final List<ComicPage> pages;
  final int initialIndex;

  /// 解码器（真实实现走 isolate；测试注入合成实现）。
  final ImageDecoder? decoder;
  final ValueChanged<int>? onIndexChanged;
  final VoidCallback? onBack;
  final ValueChanged<int>? onSave;

  @override
  State<ImageGalleryPage> createState() => ImageGalleryPageState();
}

class ImageGalleryPageState extends State<ImageGalleryPage> {
  late final PageController _pager = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _chromeVisible = true;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.pages.length) return;
    _pager.animateToPage(
      index,
      duration: ParkMotion.page,
      curve: ParkMotion.pageCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int total = widget.pages.length;
    return Scaffold(
      backgroundColor: ParkColors.readerBackdrop,
      body: Stack(
        children: <Widget>[
          GestureDetector(
            onTap: () => setState(() => _chromeVisible = !_chromeVisible),
            child: PageView.builder(
              controller: _pager,
              itemCount: total,
              onPageChanged: (int index) {
                setState(() => _index = index);
                widget.onIndexChanged?.call(index);
              },
              itemBuilder: (BuildContext context, int index) {
                final ComicPage page = widget.pages[index];
                return InteractiveViewer(
                  key: ValueKey<String>('gallery-page-$index'),
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: (page.width != null && page.height != null && page.height! > 0)
                          ? page.width! / page.height!
                          : 3 / 4,
                      child: _GalleryImage(
                        page: page,
                        index: index,
                        placeholderColor: colors.surfaceContainerLowest,
                        placeholderTextColor: colors.outline,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_chromeVisible) ...<Widget>[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  color: ParkColors.readerChrome,
                  padding: EdgeInsets.symmetric(horizontal: ParkSpacing.sm, vertical: ParkSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        tooltip: '返回',
                        color: Colors.white,
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back),
                      ),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      Text(
                        '${total == 0 ? 0 : _index + 1} / $total',
                        key: const ValueKey<String>('gallery-counter'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      IconButton(
                        tooltip: '保存',
                        color: Colors.white,
                        onPressed: () => widget.onSave?.call(_index),
                        icon: const Icon(Icons.download_outlined),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                child: Container(
                  height: 64,
                  color: ParkColors.readerChrome,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: ParkSpacing.sm, vertical: ParkSpacing.xs),
                    itemCount: total,
                    itemBuilder: (BuildContext context, int index) {
                      final bool active = index == _index;
                      return Padding(
                        padding: EdgeInsets.only(right: ParkSpacing.xs),
                        child: GestureDetector(
                          key: ValueKey<String>('gallery-thumb-$index'),
                          onTap: () => _goTo(index),
                          child: Container(
                            width: 44,
                            decoration: BoxDecoration(
                              borderRadius: ParkRadius.coverBorder,
                              border: Border.all(
                                color: active ? colors.primary : Colors.white24,
                                width: active ? 2 : 1,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(fontSize: ParkFontSize.aux, color: Colors.white70),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 看图模式里的一张图：http(s) 直接按 URL 加载（带源给的 headers），
/// 其它（如演示用的 synthetic://）保持占位；失败给重试。
class _GalleryImage extends StatefulWidget {
  const _GalleryImage({
    required this.page,
    required this.index,
    required this.placeholderColor,
    required this.placeholderTextColor,
  });

  final ComicPage page;
  final int index;
  final Color placeholderColor;
  final Color placeholderTextColor;

  @override
  State<_GalleryImage> createState() => _GalleryImageState();
}

class _GalleryImageState extends State<_GalleryImage> {
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final ComicPage page = widget.page;
    if (!page.url.startsWith('http')) {
      return ColoredBox(
        color: widget.placeholderColor,
        child: Center(
          child: Text(
            '${widget.index + 1}',
            style: TextStyle(
              fontSize: ParkFontSize.display,
              color: widget.placeholderTextColor,
            ),
          ),
        ),
      );
    }

    final Map<String, String> headers = <String, String>{
      for (final MapEntry<String, Object?> h
          in (page.headers ?? const <String, Object?>{}).entries)
        h.key: '${h.value ?? ''}',
    };

    return Image.network(
      page.url,
      key: ValueKey<String>('gallery-image-${widget.index}-$_attempt'),
      headers: headers,
      fit: BoxFit.contain,
      loadingBuilder: (BuildContext context, Widget child, ImageChunkEvent? progress) {
        if (progress == null) return child;
        final double? value = progress.expectedTotalBytes == null
            ? null
            : progress.cumulativeBytesLoaded / progress.expectedTotalBytes!;
        return Center(
          child: SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(value: value, strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return ColoredBox(
          color: widget.placeholderColor,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('这张图没加载出来', style: TextStyle(color: Colors.white70)),
                ParkSpacing.gapSm,
                OutlinedButton(
                  onPressed: () => setState(() => _attempt += 1),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
