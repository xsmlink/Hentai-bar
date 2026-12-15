import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/content_session.dart';
import '../../ui/format/media_label.dart';
import '../tokens/tokens.dart';

/// 作品详情页：封面、标题、作者、标签、简介（折叠）、章节列表、
/// 「开始阅读 / 继续阅读」主按钮（`SPEC.md` 第 10 章第 3 页）。
///
/// 数据来自 [ContentSession]（插件或演示库），页面不认识任何站点。
class WorkDetailPage extends StatefulWidget {
  const WorkDetailPage({
    super.key,
    required this.session,
    required this.sourceId,
    required this.workId,
    required this.onBack,
    required this.onOpenReader,
    this.favorite = false,
    this.onToggleFavorite,
    this.onOpenGallery,
    this.subscribed = false,
    this.onToggleSubscribe,
    this.onDownloadChapter,
    this.lastChapterId,
  });

  final ContentSession session;
  final String sourceId;
  final String workId;
  final VoidCallback onBack;

  /// 进入阅读器：把「作品 + 章节 + 续读章节 id」交给调用方决定用哪种阅读器。
  final void Function(WorkDetail detail, Chapter chapter) onOpenReader;

  final bool favorite;
  final ValueChanged<bool>? onToggleFavorite;

  /// 漫画类作品额外给一个「看图模式」入口（横向逐张）；由外部决定怎么打开。
  final ValueChanged<Chapter>? onOpenGallery;

  /// 是否已订阅（追更）；由路由层查订阅仓库后传入。
  final bool subscribed;
  final ValueChanged<bool>? onToggleSubscribe;

  /// 下载某一章（漫画有效；小说/视频由上层给提示）。
  final void Function(WorkDetail detail, Chapter chapter)? onDownloadChapter;

  /// 上次读到的章节 id（续读入口）。
  final String? lastChapterId;

  @override
  State<WorkDetailPage> createState() => _WorkDetailPageState();
}

class _WorkDetailPageState extends State<WorkDetailPage> {
  WorkDetail? _detail;
  bool _loading = true;
  bool _failed = false;
  bool _summaryExpanded = false;
  bool _ascending = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final WorkDetail detail = await widget.session.loadDetail(widget.sourceId, widget.workId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _openGallery() {
    final WorkDetail? detail = _detail;
    if (detail == null || detail.chapters.isEmpty) return;
    final int index = detail.chapterIndexFor(widget.lastChapterId);
    widget.onOpenGallery?.call(detail.chapters[index]);
  }

  void _openFirst() {
    final WorkDetail? detail = _detail;
    if (detail == null || detail.chapters.isEmpty) return;
    final int index = detail.chapterIndexFor(widget.lastChapterId);
    widget.onOpenReader(detail, detail.chapters[index]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onBack),
        title: const Text('详情'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('detail-download'),
            tooltip: '下载本章',
            icon: const Icon(Icons.download_outlined),
            onPressed: () {
              final WorkDetail? d = _detail;
              if (d == null || d.chapters.isEmpty) return;
              // 下载「当前在读那一章」，没有进度时才退回第一章
              final int index = d.chapterIndexFor(widget.lastChapterId);
              widget.onDownloadChapter?.call(d, d.chapters[index]);
            },
          ),
          IconButton(
            key: const ValueKey<String>('detail-subscribe'),
            tooltip: widget.subscribed ? '取消订阅' : '订阅追更',
            icon: Icon(widget.subscribed
                ? Icons.notifications_active
                : Icons.notifications_none),
            onPressed: () => widget.onToggleSubscribe?.call(!widget.subscribed),
          ),
          IconButton(
            tooltip: widget.favorite ? '取消收藏' : '收藏',
            icon: Icon(widget.favorite ? Icons.favorite : Icons.favorite_border),
            onPressed: () => widget.onToggleFavorite?.call(!widget.favorite),
          ),
        ],
      ),
      body: _loading
          ? _Skeleton()
          : _failed
              ? _ErrorState(onRetry: _load)
              : _DetailBody(
                  detail: _detail!,
                  tokens: context.themeTokens,
                  summaryExpanded: _summaryExpanded,
                  onToggleSummary: () => setState(() => _summaryExpanded = !_summaryExpanded),
                  ascending: _ascending,
                  onToggleOrder: () => setState(() => _ascending = !_ascending),
                  onOpenChapter: (Chapter c) => widget.onOpenReader(_detail!, c),
                  onContinue: _openFirst,
                  continueLabel: widget.lastChapterId == null ? '开始阅读' : '继续阅读',
                ),
      floatingActionButton: _detail == null
          ? null
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
              child: Row(
                children: <Widget>[
                  if (_detail != null && _detail!.work.mediaKind == MediaKind.comic)
                    Padding(
                      padding: EdgeInsets.only(right: ParkSpacing.sm),
                      child: OutlinedButton.icon(
                        key: const ValueKey<String>('detail-gallery'),
                        onPressed: _openGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('看图'),
                      ),
                    ),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey<String>('detail-continue'),
                      onPressed: _detail!.chapters.isEmpty ? null : _openFirst,
                      icon: const Icon(Icons.auto_stories_outlined),
                      label: Text(
                        widget.lastChapterId == null ? '开始阅读' : '继续阅读',
                      ),
                    ),
                  ),
                ],
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

extension on BuildContext {
  ParkThemeTokens get themeTokens => ParkThemeTokens.of(this);
}

/// 把 Theme 与静态 Token 组合成页面可读的字段（色值仍只来自 color_tokens / ColorScheme）。
class ParkThemeTokens {
  const ParkThemeTokens(this.colors);

  final ColorScheme colors;

  static ParkThemeTokens of(BuildContext context) =>
      ParkThemeTokens(Theme.of(context).colorScheme);

  Color get surfaceVariant => colors.surfaceContainerHighest;
  TextStyle get titleStyle => TextStyle(fontSize: ParkFontSize.headline, fontWeight: FontWeight.w600, color: colors.onSurface);
  TextStyle get subtitleStyle => TextStyle(fontSize: ParkFontSize.title, fontWeight: FontWeight.w600, color: colors.onSurface);
  TextStyle get bodyStyle => TextStyle(fontSize: ParkFontSize.body, height: ParkLineHeight.body, color: colors.onSurface);
  TextStyle get captionStyle => TextStyle(fontSize: ParkFontSize.bodySmall, color: colors.onSurfaceVariant);

  double get spacing4 => ParkSpacing.xs;
  double get spacing8 => ParkSpacing.sm;
  double get spacing12 => ParkSpacing.md;
  double get spacing16 => ParkSpacing.lg;
  double get spacing24 => ParkSpacing.xl;
  double get spacing96 => ParkSpacing.xxl * 3;
  double get radiusCover => ParkRadius.cover;
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.detail,
    required this.tokens,
    required this.summaryExpanded,
    required this.onToggleSummary,
    required this.ascending,
    required this.onToggleOrder,
    required this.onOpenChapter,
    required this.onContinue,
    required this.continueLabel,
  });

  final WorkDetail detail;
  final ParkThemeTokens tokens;
  final bool summaryExpanded;
  final VoidCallback onToggleSummary;
  final bool ascending;
  final VoidCallback onToggleOrder;
  final ValueChanged<Chapter> onOpenChapter;
  final VoidCallback onContinue;
  final String continueLabel;

  @override
  Widget build(BuildContext context) {
    final ParkThemeTokens t = tokens;
    final Work work = detail.work;
    final List<Chapter> chapters = ascending ? detail.chapters : detail.chapters.reversed.toList();
    return ListView(
      padding: EdgeInsets.all(t.spacing16),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _Cover(work: work, tokens: t),
            SizedBox(width: t.spacing16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(work.title, style: t.subtitleStyle),
                  SizedBox(height: t.spacing8),
                  Text(work.author ?? '佚名', style: t.captionStyle),
                  SizedBox(height: t.spacing8),
                  Text(mediaKindLabel(work.mediaKind), style: t.captionStyle),
                  if (work.latest != null) ...<Widget>[
                    SizedBox(height: t.spacing4),
                    Text('最新：${work.latest}', style: t.captionStyle),
                  ],
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: t.spacing12),
        Wrap(
          spacing: t.spacing8,
          runSpacing: t.spacing8,
          children: <Widget>[
            for (final String tag in work.tags) Chip(label: Text(tag)),
          ],
        ),
        SizedBox(height: t.spacing12),
        GestureDetector(
          onTap: onToggleSummary,
          child: Text(
            work.summary ?? '暂无简介',
            style: t.bodyStyle,
            maxLines: summaryExpanded ? null : 4,
            overflow: summaryExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
        ),
        SizedBox(height: t.spacing24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('章节 · ${detail.chapters.length}', style: t.subtitleStyle),
            TextButton.icon(
              onPressed: onToggleOrder,
              icon: const Icon(Icons.swap_vert, size: 18),
              label: Text(ascending ? '正序' : '倒序'),
            ),
          ],
        ),
        for (final Chapter c in chapters)
          ListTile(
            key: ValueKey<String>('chapter-${c.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Text('${c.index}', style: t.captionStyle),
            title: Text(c.title),
            trailing: c.count == null
                ? null
                : Text(
                    work.mediaKind == MediaKind.video ? '${c.count}s' : '${c.count} 页',
                    style: t.captionStyle,
                  ),
            onTap: () => onOpenChapter(c),
          ),
        SizedBox(height: t.spacing96),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.work, required this.tokens});

  final Work work;
  final ParkThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    final ParkThemeTokens t = tokens;
    return Container(
      width: 96,
      height: 136,
      decoration: BoxDecoration(
        color: t.surfaceVariant,
        borderRadius: BorderRadius.circular(t.radiusCover),
      ),
      alignment: Alignment.center,
      child: Text(
        work.title.characters.length > 2
            ? work.title.characters.take(2).toString()
            : work.title,
        style: t.subtitleStyle,
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final Brightness brightness = Theme.of(context).brightness;
    final Color base = ParkColors.skeletonBase(brightness);
    Widget block(double w, double h) => SizedBox(
          width: w,
          height: h,
          child: DecoratedBox(
            decoration: BoxDecoration(color: base, borderRadius: ParkRadius.coverBorder),
          ),
        );
    return Padding(
      padding: ParkSpacing.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          block(96, 136),
          ParkSpacing.gapLg,
          block(200, 20),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text('暂时打不开这部作品'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
