import 'package:park_media/park_media.dart'
    show
        PageSlice,
        NovelLayout,
        kMinFontSize,
        kMaxFontSize,
        kMinLineHeight,
        kMaxLineHeight,
        paginate,
        pageOfOffset,
        clampOffset;

/// 三档翻页（`SPEC.md` 8.2：仿真 / 上下滚动 / 无动画）。
enum NovelPageTurn {
  /// 仿真翻页（默认）：页与页之间有 280 ms 的方向性过渡。
  simulation,

  /// 上下滚动：整章一屏滚到底，不按页切。
  scroll,

  /// 无动画：直接换页。
  none;

  String get label => switch (this) {
        NovelPageTurn.simulation => '仿真',
        NovelPageTurn.scroll => '滚动',
        NovelPageTurn.none => '无动画',
      };
}

/// 排版参数（字号 14–26、行距 1.4–2.0）。
///
/// 越界值统一走 [clamped]，避免 UI 传进 0 或 999 把分页算崩。
class NovelTypography {
  const NovelTypography({this.fontSize = 18, this.lineHeight = 1.6});

  final double fontSize;
  final double lineHeight;

  static const double minFontSize = kMinFontSize;
  static const double maxFontSize = kMaxFontSize;
  static const double minLineHeight = kMinLineHeight;
  static const double maxLineHeight = kMaxLineHeight;

  /// 每档字号步进（字体面板 +/− 一次走多少）。
  static const double fontSizeStep = 1;

  static const NovelTypography defaults = NovelTypography();

  NovelTypography clamped() => NovelTypography(
        fontSize: fontSize.isFinite
            ? fontSize.clamp(minFontSize, maxFontSize).toDouble()
            : defaults.fontSize,
        lineHeight: lineHeight.isFinite
            ? lineHeight.clamp(minLineHeight, maxLineHeight).toDouble()
            : defaults.lineHeight,
      );

  NovelTypography copyWith({double? fontSize, double? lineHeight}) =>
      NovelTypography(
        fontSize: fontSize ?? this.fontSize,
        lineHeight: lineHeight ?? this.lineHeight,
      ).clamped();

  /// 字号 +/-（自动夹到区间边界，再按不改其他参数）。
  NovelTypography step(int delta) =>
      copyWith(fontSize: fontSize + delta * fontSizeStep);

  /// 给 `park_media.NovelLayout` 用的排版参数。
  NovelLayout toLayout({
    required double pageWidth,
    required double pageHeight,
    double marginH = 16,
    double marginV = 16,
  }) {
    final NovelTypography safe = clamped();
    return NovelLayout.clamped(
      fontSize: safe.fontSize,
      lineHeight: safe.lineHeight,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
      marginH: marginH,
      marginV: marginV,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NovelTypography &&
      other.fontSize == fontSize &&
      other.lineHeight == lineHeight;

  @override
  int get hashCode => Object.hash(fontSize, lineHeight);

  @override
  String toString() =>
      'NovelTypography($fontSize px / $lineHeight x)';
}

/// 一章小说文本。
class NovelChapter {
  const NovelChapter({
    required this.id,
    required this.title,
    required this.text,
    this.index = 1,
  });

  final String id;
  final String title;
  final String text;
  final int index;
}

/// 分页器：按「章节 + 排版参数」缓存分页结果（`SPEC.md` 8.2「分页」）。
///
/// 改字号只会让当前章的 key 变化，因此只重排当前章。
class NovelPaginator {
  final Map<String, List<PageSlice>> _cache = <String, List<PageSlice>>{};
  int _rebuilds = 0;

  /// 实际重排次数（缓存命中不计数），测试用来断言「只重排当前章」。
  int get rebuilds => _rebuilds;
  int get cachedLayouts => _cache.length;

  String keyFor(String chapterId, NovelLayout layout) =>
      layout.paginationCacheKey(chapterId);

  /// 取分页结果（命中缓存直接返回）。
  List<PageSlice> pagesFor({
    required NovelChapter chapter,
    required NovelLayout layout,
  }) {
    final String key = keyFor(chapter.id, layout);
    final List<PageSlice>? cached = _cache[key];
    if (cached != null) return cached;
    final List<PageSlice> pages = paginate(chapter.text, layout);
    _cache[key] = pages;
    _rebuilds += 1;
    return pages;
  }

  /// `charOffset` 落在第几页（换字号重排后仍能定位同一处文本）。
  int pageIndexFor({
    required NovelChapter chapter,
    required NovelLayout layout,
    required int charOffset,
  }) {
    final List<PageSlice> pages = pagesFor(chapter: chapter, layout: layout);
    return pageOfOffset(
      pages,
      clampOffset(chapter.text, charOffset),
    );
  }

  /// 某页起始偏移（写进度用）。
  int offsetForPage(List<PageSlice> pages, int pageIndex) {
    if (pages.isEmpty) return 0;
    final int index =
        pageIndex < 0 ? 0 : (pageIndex >= pages.length ? pages.length - 1 : pageIndex);
    return pages[index].startChar;
  }

  void clear() => _cache.clear();
}
