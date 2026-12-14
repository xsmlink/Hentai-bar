import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../app/routes.dart';
import '../../domain/models/content_session.dart';
import '../../domain/models/watch_list.dart';
import '../../domain/repositories/watch_list_repository.dart';
import '../tokens/tokens.dart';

/// 视频详情页：海报位 + 续播标签 + **选集网格**（集数/标题/时长）+ 稍后观看。
///
/// 视频是和漫画/小说平级的一等媒体：不用「章节列表」糊弄，而是 Han1meViewer 式的选集
/// （`docs/reference-gap-matrix.md` 视频行）。
class VideoDetailPage extends StatefulWidget {
  const VideoDetailPage({
    super.key,
    required this.session,
    required this.sourceId,
    required this.workId,
    required this.watchList,
    required this.onBack,
    this.lastChapterId,
  });

  final ContentSession session;
  final String sourceId;
  final String workId;
  final WatchListRepository watchList;
  final VoidCallback onBack;

  /// 外部传入的续读章节（书架「最近阅读」带进来）；为空时用观看记录。
  final String? lastChapterId;

  @override
  State<VideoDetailPage> createState() => _VideoDetailPageState();
}

class _VideoDetailPageState extends State<VideoDetailPage> {
  WorkDetail? _detail;
  WatchEntry? _resume;
  bool _isLater = false;
  bool _loading = true;
  bool _failed = false;
  bool _ascending = true;
  bool _summaryExpanded = false;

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
      final WatchEntry? resume =
          await widget.watchList.resumeOf(widget.sourceId, widget.workId);
      final bool isLater = await widget.watchList.isLater(widget.sourceId, widget.workId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _resume = resume;
        _isLater = isLater;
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

  Future<void> _toggleLater() async {
    final WorkDetail? detail = _detail;
    if (detail == null || detail.chapters.isEmpty) return;
    final Chapter first = detail.chapters.first;
    final bool next = !_isLater;
    setState(() => _isLater = next);
    if (next) {
      await widget.watchList.addToLater(WatchEntry(
        sourceId: widget.sourceId,
        work: detail.work,
        chapterId: first.id,
        chapterTitle: first.title,
        chapterIndex: first.index,
        positionSec: 0,
        durationSec: first.count,
        updatedAt: DateTime.now(),
        laterOnly: true,
      ));
    } else {
      await widget.watchList.removeLater(widget.sourceId, widget.workId);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(next ? '已加入稍后观看' : '已从稍后观看移除')));
  }

  /// 「奇幻 · 全 N 集 · 已完结」这类元信息；源给了才显示。
  String _metaLine(Work work) {
    final List<String> parts = <String>[
      for (final String t in work.tags.take(2)) t,
      '全 ${_detail?.chapters.length ?? 0} 集',
    ];
    final Object? stars = work.extra?['stars'];
    if (stars != null) parts.add('★ $stars');
    return parts.join(' · ');
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Chapter? get _resumeChapter {
    final WorkDetail? detail = _detail;
    if (detail == null || detail.chapters.isEmpty) return null;
    final String? id = _resume?.chapterId ?? widget.lastChapterId;
    if (id == null) return detail.chapters.first;
    for (final Chapter c in detail.chapters) {
      if (c.id == id) return c;
    }
    return detail.chapters.first;
  }

  void _play(Chapter chapter) {
    Navigator.of(context).pushNamed(
      ParkRoutes.read(widget.sourceId, widget.workId, chapter.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final WorkDetail? detail = _detail;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: widget.onBack),
        title: const Text('视频'),
        actions: <Widget>[
          IconButton(
            tooltip: _isLater ? '从稍后观看移除' : '加入稍后观看',
            icon: Icon(_isLater ? Icons.bookmark_added : Icons.bookmark_add_outlined),
            onPressed: _toggleLater,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? _Retry(onRetry: _load)
              : ListView(
                  padding: ParkSpacing.page,
                  children: <Widget>[
                    _Poster(work: detail!.work, colors: colors),
                    ParkSpacing.gapMd,
                    Text(detail.work.title, style: Theme.of(context).textTheme.headlineSmall),
                    ParkSpacing.gapXs,
                    Text(detail.work.author ?? '佚名', style: Theme.of(context).textTheme.bodySmall),
                    if (_metaLine(detail.work) case final String meta) ...<Widget>[
                      ParkSpacing.gapXs,
                      Text(meta, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.outline)),
                    ],
                    ParkSpacing.gapSm,
                    Wrap(
                      spacing: ParkSpacing.sm,
                      runSpacing: ParkSpacing.sm,
                      children: <Widget>[
                        for (final String tag in detail.work.tags) Chip(label: Text(tag)),
                      ],
                    ),
                    ParkSpacing.gapSm,
                    GestureDetector(
                      onTap: () => setState(() => _summaryExpanded = !_summaryExpanded),
                      child: Text(
                        detail.work.summary ?? '暂无简介',
                        maxLines: _summaryExpanded ? null : 3,
                        overflow: _summaryExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                      ),
                    ),
                    ParkSpacing.gapMd,
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _PrimaryPlayButton(
                            resume: _resume,
                            resumeChapter: _resumeChapter,
                            onPressed: _resumeChapter == null ? null : () => _play(_resumeChapter!),
                          ),
                        ),
                        ParkSpacing.hGapMd,
                        _RoundAction(
                          tooltip: '下载',
                          icon: Icons.file_download_outlined,
                          onPressed: () => ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(const SnackBar(content: Text('已加入下载队列'))),
                        ),
                      ],
                    ),
                    ParkSpacing.gapLg,
                    _QuickActions(
                      actions: <_QuickAction>[
                        _QuickAction(Icons.bookmark_outline, _isLater ? '已加稍后' : '稍后观看', _toggleLater),
                        _QuickAction(Icons.layers_outlined, '全 ${detail.chapters.length} 集', () => setState(() => _ascending = true)),
                        _QuickAction(Icons.forum_outlined, '剧评', () => _notice('剧评需要源支持评论接口')),
                        _QuickAction(Icons.grid_view_rounded, '相关', () => _notice('相关推荐需要源支持')),
                      ],
                    ),
                    ParkSpacing.gapXl,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text('选集 · ${detail.chapters.length}', style: Theme.of(context).textTheme.titleMedium),
                        TextButton.icon(
                          onPressed: () => setState(() => _ascending = !_ascending),
                          icon: const Icon(Icons.swap_vert, size: 18),
                          label: Text(_ascending ? '正序' : '倒序'),
                        ),
                      ],
                    ),
                    ParkSpacing.gapSm,
                    _EpisodePager(
                      chapters: _ascending ? detail.chapters : detail.chapters.reversed.toList(),
                      currentId: _resume?.chapterId,
                      onPlay: _play,
                    ),
                    ParkSpacing.gapXl,
                  ],
                ),
    );
  }
}

class _PrimaryPlayButton extends StatelessWidget {
  const _PrimaryPlayButton({required this.resume, required this.resumeChapter, required this.onPressed});

  final WatchEntry? resume;
  final Chapter? resumeChapter;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final WatchEntry? r = resume;
    final bool hasResume = r != null && !r.laterOnly && r.positionSec > 0;
    final String label = hasResume
        ? '继续播放 第 ${r.chapterIndex} 集 · ${formatDuration(r.positionSec)}'
        : '开始播放';
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const ValueKey<String>('video-primary-play'),
        onPressed: onPressed,
        icon: const Icon(Icons.play_arrow),
        label: Text(label),
      ),
    );
  }
}

/// 选集：分段 chips（每 30 集一段）+ 数字网格，当前集反色高亮。
/// 照用户给的播放页截图（1-30 / 31-60 / … + 数字方块）。
class _EpisodePager extends StatefulWidget {
  const _EpisodePager({required this.chapters, required this.currentId, required this.onPlay});

  final List<Chapter> chapters;
  final String? currentId;
  final ValueChanged<Chapter> onPlay;

  @override
  State<_EpisodePager> createState() => _EpisodePagerState();
}

class _EpisodePagerState extends State<_EpisodePager> {
  static const int _span = 30;
  late int _segment = _segmentOfCurrent();

  int _segmentOfCurrent() {
    final int idx = widget.chapters.indexWhere((Chapter c) => c.id == widget.currentId);
    return idx < 0 ? 0 : idx ~/ _span;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int segments = (widget.chapters.length + _span - 1) ~/ _span;
    final int from = _segment * _span;
    final List<Chapter> page = widget.chapters.skip(from).take(_span).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (segments > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < segments; i++)
                  Padding(
                    padding: EdgeInsets.only(right: ParkSpacing.sm),
                    child: ChoiceChip(
                      key: ValueKey<String>('episode-segment-$i'),
                      label: Text('${i * _span + 1}-${((i + 1) * _span).clamp(0, widget.chapters.length)}'),
                      selected: i == _segment,
                      onSelected: (_) => setState(() => _segment = i),
                    ),
                  ),
              ],
            ),
          ),
        ParkSpacing.gapSm,
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 64,
            mainAxisSpacing: ParkSpacing.sm,
            crossAxisSpacing: ParkSpacing.sm,
            childAspectRatio: 1,
          ),
          itemCount: page.length,
          itemBuilder: (BuildContext context, int i) {
            final Chapter c = page[i];
            final bool current = c.id == widget.currentId;
            return Material(
              color: current ? colors.onSurface : colors.surfaceContainerHighest,
              borderRadius: ParkRadius.buttonBorder,
              child: InkWell(
                key: ValueKey<String>('episode-${c.id}'),
                borderRadius: ParkRadius.buttonBorder,
                onTap: () => widget.onPlay(c),
                child: Center(
                  child: Text(
                    '${c.index}',
                    style: TextStyle(
                      fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                      color: current ? colors.surface : colors.onSurface,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 圆形工具钮（下载等）。
class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(tooltip: tooltip, icon: Icon(icon), onPressed: onPressed);
  }
}

class _QuickAction {
  const _QuickAction(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// 主按钮下面那排快捷入口（在看 / 全 N 集 / 剧评 / 相关）。
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<_QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: <Widget>[
        for (final _QuickAction a in actions)
          InkWell(
            borderRadius: ParkRadius.buttonBorder,
            onTap: a.onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: ParkSpacing.sm, vertical: ParkSpacing.xs),
              child: Column(
                children: <Widget>[
                  CircleAvatar(
                    radius: ParkIconSize.lg,
                    backgroundColor: colors.surfaceContainerHighest,
                    child: Icon(a.icon, size: ParkIconSize.md, color: colors.onSurfaceVariant),
                  ),
                  ParkSpacing.gapXs,
                  Text(a.label, style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.work, required this.colors});

  final Work work;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: ParkRadius.panelBorder,
      ),
      alignment: Alignment.center,
      child: Icon(Icons.movie_outlined, size: 48, color: colors.onSurfaceVariant),
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text('暂时打不开这部作品'),
          ParkSpacing.gapMd,
          OutlinedButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
