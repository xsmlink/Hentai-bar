/// 三套本地 fixture 假数据：comic / novel / video。
///
/// 形状严格对齐 `docs/spec/SPEC.md` 4.2.1（Work / Chapter）与 4.3（三种媒体载荷）：
/// - `title` ≤ 200、`tags` ≤ 20 项、`summary` ≤ 2000、novel `content` 很小（单章 ≤ 512 KB）；
/// - video 的 `streams[].type` 只用 `hls`。
///
/// URL 一律只写**路径**（如 `/img/comic-1/1.png`），由 router 层按请求 Host 补成绝对地址，
/// 这样 `--port 0` 取随机端口时也能返回可直接播放/加载的绝对 URL。
library;

/// 支持的媒体类别；feed 未带 `kind` 时默认取第一项 `comic`。
const List<String> kKinds = <String>['comic', 'novel', 'video'];

/// feed 默认每页条数。取 2 是为了让 4 部作品稳定切成「第一页 next:"2"、第二页 next:null」。
const int kFeedPageSize = 2;

/// search 默认每页条数（搜索结果少，一页返回完，next 为 null）。
const int kSearchPageSize = 20;

/// 单章：`id` 形如 `comic-1-c1`，`index` 从 1 起。
class MockChapter {
  const MockChapter({
    required this.id,
    required this.title,
    required this.index,
    required this.payload,
    this.group,
    this.count,
  });

  final String id;
  final String title;
  final int index;
  final String? group;
  final int? count;

  /// SPEC 4.3 的章节载荷：comic / novel / video 三选一。
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'index': index,
        if (group != null) 'group': group,
        if (count != null) 'count': count,
      };
}

/// 单部作品：`id` 形如 `comic-1`。
class MockWork {
  const MockWork({
    required this.id,
    required this.kind,
    required this.title,
    required this.author,
    required this.tags,
    required this.summary,
    required this.latest,
    required this.cover,
    required this.chapters,
  });

  final String id;
  final String kind;
  final String title;
  final String author;
  final List<String> tags;
  final String summary;
  final String latest;
  final String cover;
  final List<MockChapter> chapters;

  MockChapter? chapterById(String chapterId) {
    for (final chapter in chapters) {
      if (chapter.id == chapterId) return chapter;
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'cover': cover,
        'author': author,
        'tags': tags,
        'summary': summary,
        'latest': latest,
        'mediaKind': kind,
        'extra': <String, Object?>{'fixture': true, 'chapterCount': chapters.length},
      };
}

/// 全部假数据，按 kind 索引。
final Map<String, List<MockWork>> kCatalog = <String, List<MockWork>>{
  'comic': _comicWorks(),
  'novel': _novelWorks(),
  'video': _videoWorks(),
};

// ---------------------------------------------------------------------------
// 构造辅助
// ---------------------------------------------------------------------------

/// cover 与 latest 由 id / 章节自动推导，避免手写与章节列表漂移。
MockWork _work({
  required String id,
  required String kind,
  required String title,
  required String author,
  required List<String> tags,
  required String summary,
  required List<MockChapter> chapters,
}) =>
    MockWork(
      id: id,
      kind: kind,
      title: title,
      author: author,
      tags: tags,
      summary: summary,
      latest: chapters.isEmpty ? '' : chapters.last.title,
      cover: '/img/$id/1.png',
      chapters: chapters,
    );

/// 漫画章：3 页，页序 URL 为 `/img/{work}/{n}.png`。
MockChapter _comicChapter(String workId, int n, String subtitle) {
  final pages = <Map<String, Object?>>[
    for (var i = 1; i <= 3; i += 1)
      <String, Object?>{
        'url': '/img/$workId/$i.png',
        'width': 720,
        'height': 1280,
      },
  ];
  return MockChapter(
    id: '$workId-c$n',
    title: '第$n话 · $subtitle',
    index: n,
    count: pages.length,
    payload: <String, Object?>{'kind': 'comic', 'pages': pages},
  );
}

/// 小说章：纯文本，内容很小（百来字），远低于 512 KB 上限。
MockChapter _novelChapter(String workId, int n, String subtitle, String body) {
  final content = '$body\n\n（fixture 第$n章，仅用于本地 smoke，不含正文版权内容。）';
  return MockChapter(
    id: '$workId-c$n',
    title: '第$n章 · $subtitle',
    index: n,
    group: '第一卷',
    count: content.length,
    payload: <String, Object?>{
      'kind': 'novel',
      'format': 'text',
      'content': content,
      'title': '第$n章 · $subtitle',
    },
  );
}

/// 视频章（一集）：streams 只用 `hls`，指向 `/media/{work}/master.m3u8`。
MockChapter _videoChapter(String workId, int n, String title) {
  final durationSec = 240 + n * 15;
  return MockChapter(
    id: '$workId-c$n',
    title: title,
    index: n,
    group: '第一季',
    count: durationSec,
    payload: <String, Object?>{
      'kind': 'video',
      'streams': <Map<String, Object?>>[
        <String, Object?>{
          'url': '/media/$workId/master.m3u8',
          'type': 'hls',
          'quality': '720p',
        },
        <String, Object?>{
          'url': '/media/$workId/master.m3u8',
          'type': 'hls',
          'quality': '480p',
        },
      ],
      'durationSec': durationSec,
      'poster': '/img/$workId/1.png',
    },
  );
}

// ---------------------------------------------------------------------------
// comic：4 部 × 3 章
// ---------------------------------------------------------------------------

List<MockWork> _comicWorks() => <MockWork>[
      _work(
        id: 'comic-1',
        kind: 'comic',
        title: '深空拾荒者',
        author: '白鲸',
        tags: <String>['科幻', '冒险', '太空'],
        summary: '退役打捞船在柯伊伯带捡到一只不属于任何公司的黑匣子，船长决定先拆开看看。',
        chapters: <MockChapter>[
          _comicChapter('comic-1', 1, '信号'),
          _comicChapter('comic-1', 2, '残骸带'),
          _comicChapter('comic-1', 3, '回声'),
        ],
      ),
      _work(
        id: 'comic-2',
        kind: 'comic',
        title: '城市回声',
        author: '林Momo',
        tags: <String>['都市', '悬疑'],
        summary: '地铁末班车每天多出一站，只有值夜班的站务员听得见那一站的名字。',
        chapters: <MockChapter>[
          _comicChapter('comic-2', 1, '末班车'),
          _comicChapter('comic-2', 2, '多出的一站'),
          _comicChapter('comic-2', 3, '回声'),
        ],
      ),
      _work(
        id: 'comic-3',
        kind: 'comic',
        title: '雾海灯塔',
        author: '迟野',
        tags: <String>['奇幻', '海岛', '成长'],
        summary: '灯塔十年没亮过，守塔人却每晚都准时擦灯罩，等一个不会来的船队。',
        chapters: <MockChapter>[
          _comicChapter('comic-3', 1, '灯罩'),
          _comicChapter('comic-3', 2, '雾季'),
          _comicChapter('comic-3', 3, '船队'),
        ],
      ),
      _work(
        id: 'comic-4',
        kind: 'comic',
        title: '像素农场',
        author: '九号',
        tags: <String>['日常', '治愈'],
        summary: '一觉醒来，现实里的菜地变成了 8×8 像素格，浇水要按格子来。',
        chapters: <MockChapter>[
          _comicChapter('comic-4', 1, '第一格'),
          _comicChapter('comic-4', 2, '浇水'),
          _comicChapter('comic-4', 3, '收获'),
        ],
      ),
    ];

// ---------------------------------------------------------------------------
// novel：4 部 × 3 章
// ---------------------------------------------------------------------------

List<MockWork> _novelWorks() => <MockWork>[
      _work(
        id: 'novel-1',
        kind: 'novel',
        title: '长夜列车',
        author: '苏木',
        tags: <String>['推理', '夜行'],
        summary: '一列永不到站的夜车，乘客每站只能带走一件属于自己的东西。',
        chapters: <MockChapter>[
          _novelChapter('novel-1', 1, '上车', '检票员把票根折成两半，一半给他，一半自己收进胸前的铁盒里。车窗外没有站台，只有连续不断的黑。'),
          _novelChapter('novel-1', 2, '第一站', '灯亮起来的时候，走廊尽头多了一扇门。门牌上写着他早就想扔掉的旧名字，笔迹是他自己的。'),
          _novelChapter('novel-1', 3, '带走', '他把那件东西放进口袋，车厢忽然变轻了一点点，像有人从这趟车上取下了一颗螺丝。'),
        ],
      ),
      _work(
        id: 'novel-2',
        kind: 'novel',
        title: '纸上的海',
        author: '何往',
        tags: <String>['文学', '海洋'],
        summary: '渔村最后一个会画海图的人，把整片海画进了孙女的作业本。',
        chapters: <MockChapter>[
          _novelChapter('novel-2', 1, '潮线', '他用铅笔在作业本的格子里画下第一道潮线，说海是会呼吸的，所以线不能画直。'),
          _novelChapter('novel-2', 2, '暗礁', '孙女问暗礁为什么长得像一个人的侧脸，他愣了一下，把橡皮收了回去。'),
          _novelChapter('novel-2', 3, '退潮', '退潮之后，纸上留下淡淡的水痕，像真的有一片海在这里待过一夜。'),
        ],
      ),
      _work(
        id: 'novel-3',
        kind: 'novel',
        title: '归零',
        author: '陈拾',
        tags: <String>['科幻', '时间'],
        summary: '城市每天零点重置一次，只有便利店的收银小票会记得昨天。',
        chapters: <MockChapter>[
          _novelChapter('novel-3', 1, '零点', '零点整，整座城市像被谁按了撤销键，只有收银机吐出一张写着昨天的小票。'),
          _novelChapter('novel-3', 2, '小票', '她把三十七张小票按日期铺在柜台上，拼出一条谁都没走过的街。'),
          _novelChapter('novel-3', 3, '归零', '这一夜她决定不睡，看看到底是谁在按那个键。'),
        ],
      ),
      _work(
        id: 'novel-4',
        kind: 'novel',
        title: '镜中城',
        author: '顾遥',
        tags: <String>['奇幻', '镜像'],
        summary: '城里所有镜子在同一天开始延迟三秒，包括人的眼睛。',
        chapters: <MockChapter>[
          _novelChapter('novel-4', 1, '三秒', '他抬手，镜子里的人慢了半拍才抬手，笑的时候也慢半拍。'),
          _novelChapter('novel-4', 2, '对面', '第三秒里多出来的那半拍，镜子里的人在说话，声音只有水能听见。'),
          _novelChapter('novel-4', 3, '同步', '要修好这座城市，得先决定谁才是慢的那一个。'),
        ],
      ),
    ];

// ---------------------------------------------------------------------------
// video：4 部 × 2 章（每集一条 hls 播放列表）
// ---------------------------------------------------------------------------

List<MockWork> _videoWorks() => <MockWork>[
      _work(
        id: 'video-1',
        kind: 'video',
        title: '山与海之间',
        author: '麦田',
        tags: <String>['纪录', '自然'],
        summary: '一条山脊公路，两端分别是牧人和渔民，镜头跟着雨季走了一个来回。',
        chapters: <MockChapter>[
          _videoChapter('video-1', 1, '第一集 · 上山'),
          _videoChapter('video-1', 2, '第二集 · 下海'),
        ],
      ),
      _work(
        id: 'video-2',
        kind: 'video',
        title: '街角食堂',
        author: '阿禾',
        tags: <String>['美食', '市井'],
        summary: '开了二十七年的街角食堂，菜单只有八道菜，老板记得每个熟客的口味。',
        chapters: <MockChapter>[
          _videoChapter('video-2', 1, '第一集 · 八道菜'),
          _videoChapter('video-2', 2, '第二集 · 打烊之后'),
        ],
      ),
      _work(
        id: 'video-3',
        kind: 'video',
        title: '夜航',
        author: '江离',
        tags: <String>['剧情', '夜色'],
        summary: '末班渡轮上的六个人，各自带着一件不想被看见的行李。',
        chapters: <MockChapter>[
          _videoChapter('video-3', 1, '第一集 · 起雾'),
          _videoChapter('video-3', 2, '第二集 · 靠岸'),
        ],
      ),
      _work(
        id: 'video-4',
        kind: 'video',
        title: '光线练习',
        author: '木木',
        tags: <String>['实验', '光影'],
        summary: '没有台词的十分钟，只用窗、纱帘和一台旧投影仪讨论「看见」。',
        chapters: <MockChapter>[
          _videoChapter('video-4', 1, '第一段 · 窗'),
          _videoChapter('video-4', 2, '第二段 · 纱帘'),
        ],
      ),
    ];

// ---------------------------------------------------------------------------
// 查询辅助
// ---------------------------------------------------------------------------

/// 按 kind 取作品列表；未知 kind 返回 null。
List<MockWork>? worksOfKind(String kind) => kCatalog[kind];

/// 跨 kind 按 id 找作品。
MockWork? workById(String workId) {
  for (final kind in kKinds) {
    final works = kCatalog[kind];
    if (works == null) continue;
    for (final work in works) {
      if (work.id == workId) return work;
    }
  }
  return null;
}

/// 跨 kind 按章节 id 找 (work, chapter)；找不到返回 null。
({MockWork work, MockChapter chapter})? chapterById(String chapterId) {
  for (final kind in kKinds) {
    final works = kCatalog[kind];
    if (works == null) continue;
    for (final work in works) {
      final chapter = work.chapterById(chapterId);
      if (chapter != null) return (work: work, chapter: chapter);
    }
  }
  return null;
}

/// search 用：标题 / 作者 / tags / summary 的包含匹配（大小写不敏感）。
bool matchesQuery(MockWork work, String query) {
  if (query.isEmpty) return true;
  final needle = query.toLowerCase();
  if (work.title.toLowerCase().contains(needle)) return true;
  if (work.author.toLowerCase().contains(needle)) return true;
  if (work.summary.toLowerCase().contains(needle)) return true;
  for (final tag in work.tags) {
    if (tag.toLowerCase().contains(needle)) return true;
  }
  return false;
}

/// 序列化入口（便于 router 统一补绝对 URL 后再编码）。
Map<String, Object?> workJson(MockWork work) => work.toJson();
