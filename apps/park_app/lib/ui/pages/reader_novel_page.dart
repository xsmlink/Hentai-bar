import 'package:material_ui/material_ui.dart';
import 'package:park_media/park_media.dart' show NovelLayout, PageSlice;

import '../../media/novel/novel_models.dart';
import '../tokens/tokens.dart';
import '../widgets/media_page_indicator.dart';
import '../widgets/media_reader_toolbar.dart';
import '../widgets/media_reading_panel.dart';

/// 翻页动效时长（`SPEC.md` 8.2：280 ms，`Curves.easeOutCubic`）。
const Duration kNovelPageTurnDuration = Duration(milliseconds: 280);

/// 小说阅读器：`park_media.paginate` 分页 + 字号 14–26 + 行距 1.4–2.0 +
/// 三档翻页 + 目录抽屉 + 进度记 `charOffset`（`SPEC.md` 8.2）。
///
/// 进度只存 `charOffset`：换字号重排后按偏移重新定位到「包含它的那一页」，
/// 所以「改字号不丢进度」是结构上成立的，不靠额外记忆。
class NovelReaderPage extends StatefulWidget {
  const NovelReaderPage({
    super.key,
    required this.chapter,
    this.chapters = const <NovelChapter>[],
    this.initialCharOffset = 0,
    this.typography = NovelTypography.defaults,
    this.pageTurn = NovelPageTurn.simulation,
    this.onProgress,
    this.onChapterSelected,
  });

  final NovelChapter chapter;

  /// 目录（为空时不显示抽屉入口）。
  final List<NovelChapter> chapters;
  final int initialCharOffset;
  final NovelTypography typography;
  final NovelPageTurn pageTurn;

  /// 进度回调：章节 + `charOffset` + 当前页序号。
  final void Function(NovelChapter chapter, int charOffset, int pageIndex)?
      onProgress;
  final ValueChanged<NovelChapter>? onChapterSelected;

  @override
  State<NovelReaderPage> createState() => NovelReaderPageState();
}

class NovelReaderPageState extends State<NovelReaderPage> {
  final NovelPaginator _paginator = NovelPaginator();
  final ScrollController _scroll = ScrollController();

  late NovelTypography _typography;
  late int _charOffset;

  /// 最近一次 build 的布局与页表（底栏按钮复用，避免重算不一致）。
  List<PageSlice> _lastPages = const <PageSlice>[];
  int _derivedIndex = 0;
  int _pageCount = 0;

  int _reportedIndex = -1;
  int _reportedOffset = -1;

  @override
  void initState() {
    super.initState();
    _typography = widget.typography.clamped();
    _charOffset = widget.initialCharOffset < 0 ? 0 : widget.initialCharOffset;
  }

  @override
  void didUpdateWidget(covariant NovelReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chapter.id != widget.chapter.id) {
      setState(() {
        _charOffset = 0;
        _reportedIndex = -1;
        _reportedOffset = -1;
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ 进度
  void _scheduleReport(int index) {
    if (_reportedOffset == _charOffset && _reportedIndex == index) return;
    final int offset = _charOffset;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reportedOffset = offset;
      _reportedIndex = index;
      widget.onProgress?.call(widget.chapter, offset, index);
    });
  }

  void _moveToPage(int delta) {
    final List<PageSlice> pages = _lastPages;
    if (pages.isEmpty) return;
    final int target = (_derivedIndex + delta).clamp(0, pages.length - 1);
    final int offset = pages[target].startChar;
    if (offset == _charOffset) return;
    setState(() => _charOffset = offset);
  }

  // ------------------------------------------------------------ 排版
  void _openTypographyPanel() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return MediaReadingPanel(
              typography: _typography,
              onFontSizeStep: (int delta) {
                setState(() => _typography = _typography.step(delta));
                setSheetState(() {});
              },
              onLineHeight: (double value) {
                setState(
                  () => _typography = _typography.copyWith(lineHeight: value),
                );
                setSheetState(() {});
              },
            );
          },
        );
      },
    );
  }

  // ------------------------------------------------------------ 正文
  Widget _pageContent(PageSlice slice, NovelLayout layout, TextStyle style) {
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.symmetric(
        horizontal: layout.marginH,
        vertical: layout.marginV,
      ),
      child: Text(
        widget.chapter.text.substring(slice.startChar, slice.endChar),
        style: style,
      ),
    );
  }

  Widget _body({
    required List<PageSlice> pages,
    required NovelLayout layout,
    required int index,
    required TextStyle style,
  }) {
    final ThemeData theme = Theme.of(context);
    if (pages.isEmpty) {
      return Center(
        child: Text('这一章没有正文。', style: theme.textTheme.bodyMedium),
      );
    }
    if (widget.pageTurn == NovelPageTurn.scroll) {
      return SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.symmetric(
          horizontal: layout.marginH,
          vertical: layout.marginV,
        ),
        child: Text(widget.chapter.text, style: style),
      );
    }
    final Widget content = _pageContent(pages[index], layout, style);
    if (widget.pageTurn == NovelPageTurn.none) return content;
    return AnimatedSwitcher(
      duration: kNovelPageTurnDuration,
      switchInCurve: ParkMotion.pageCurve,
      switchOutCurve: ParkMotion.pageCurve,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey<int>(index), child: content),
    );
  }

  void _handleSwipe(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    if (velocity < -400) _moveToPage(1);
    if (velocity > 400) _moveToPage(-1);
  }

  void _handleScrollEnd() {
    if (widget.pageTurn != NovelPageTurn.scroll || !_scroll.hasClients) return;
    final double max = _scroll.position.maxScrollExtent;
    final double ratio =
        max <= 0 ? 0 : (_scroll.position.pixels / max).clamp(0.0, 1.0);
    final int offset = (widget.chapter.text.length * ratio).round();
    if (offset == _charOffset) return;
    setState(() => _charOffset = offset);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chapter.title),
        actions: <Widget>[
          if (widget.chapters.isNotEmpty)
            Builder(
              builder: (BuildContext context) => IconButton(
                tooltip: '目录',
                icon: const Icon(Icons.list_rounded),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          IconButton(
            tooltip: '字号与行距',
            icon: const Icon(Icons.format_size_rounded),
            onPressed: _openTypographyPanel,
          ),
        ],
      ),
      drawer: widget.chapters.isEmpty
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: ParkSpacing.sm),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ParkSpacing.lg,
                        vertical: ParkSpacing.sm,
                      ),
                      child: Text('目录', style: theme.textTheme.titleMedium),
                    ),
                    for (final NovelChapter item in widget.chapters)
                      ListTile(
                        selected: item.id == widget.chapter.id,
                        title: Text(
                          item.title,
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onChapterSelected?.call(item);
                        },
                      ),
                  ],
                ),
              ),
            ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final NovelLayout layout = _typography.toLayout(
            pageWidth: constraints.maxWidth,
            pageHeight: constraints.maxHeight,
          );
          final List<PageSlice> pages = _paginator.pagesFor(
            chapter: widget.chapter,
            layout: layout,
          );
          final int index = _paginator.pageIndexFor(
            chapter: widget.chapter,
            layout: layout,
            charOffset: _charOffset,
          );
          _lastPages = pages;
          _derivedIndex = index;
          _pageCount = pages.length;
          _scheduleReport(index);

          final TextStyle style = theme.textTheme.bodyLarge!.copyWith(
            fontSize: layout.fontSize,
            height: layout.lineHeight,
            color: theme.colorScheme.onSurface,
          );

          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: NotificationListener<ScrollEndNotification>(
                  onNotification: (ScrollEndNotification notification) {
                    _handleScrollEnd();
                    return false;
                  },
                  child: GestureDetector(
                    onHorizontalDragEnd: _handleSwipe,
                    child: _body(
                      pages: pages,
                      layout: layout,
                      index: index,
                      style: style,
                    ),
                  ),
                ),
              ),
              if (widget.pageTurn != NovelPageTurn.scroll)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: ParkSpacing.md,
                  child: IgnorePointer(
                    child: Center(
                      child: MediaPageIndicator(
                        icon: Icons.menu_book_outlined,
                        label: '第 ${index + 1} / ${pages.length} 页',
                        detail: '${layout.fontSize.toStringAsFixed(0)} 号字',
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: MediaReaderBottomBar(
        progressLabel: widget.pageTurn == NovelPageTurn.scroll
            ? '滚动模式'
            : '${_derivedIndex + 1} / ${_pageCount == 0 ? 0 : _pageCount}',
        previousLabel: '上一页',
        nextLabel: '下一页',
        onPrevious: () => _moveToPage(-1),
        onNext: () => _moveToPage(1),
      ),
    );
  }
}
