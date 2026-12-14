/// 协议写死的限额（`SPEC.md` 4.2 / 5.2 / 4.3）。这些数值不许在别处重复定义。
library;

/// 协议主版本。v1 固定为 1；主版本变化 = 破坏性变更。
const int kApiVersion = 1;

/// 宿主当前支持的协议主版本区间表（`SPEC.md` 4.5）。
const List<int> kSupportedApiVersions = <int>[1];

/// 单次调用入参上限：64 KB。
const int kMaxParamsBytes = 64 * 1024;

/// 单次调用返回体上限：2 MB。
const int kMaxResultBytes = 2 * 1024 * 1024;

/// `detail` 返回的章节数上限。
const int kMaxChapters = 5000;

/// `novel` 载荷 `content` 的字节上限：512 KB。
const int kMaxNovelContentBytes = 512 * 1024;

/// `Work.title` 字符上限。
const int kMaxTitleChars = 200;

/// `Work.summary` 字符上限。
const int kMaxSummaryChars = 2000;

/// `Work.tags` 条数上限。
const int kMaxTags = 20;

/// manifest `name` 字符上限。
const int kMaxManifestNameChars = 40;

/// `feed` / `search` 单页条目上限。
///
/// `SPEC.md` 只写了「返回体 ≤ 2 MB」，没给条数。取 500 作为保守默认值：
/// 既拦得住一次返回整库的实现，又不会误伤正常分页的源。登记于 `docs/p1-notes.md`。
const int kMaxFeedItems = 500;

/// 协议里单一源 store 的容量上限：1 MB（`SPEC.md` 5.3）。
const int kMaxStoreBytes = 1024 * 1024;

/// 池同时存活实例上限（`SPEC.md` 5.2）。
const int kMaxPoolInstances = 6;

/// 池内存软线：250 MB，触线只提前回收空闲实例。
const int kPoolSoftLimitBytes = 250 * 1024 * 1024;

/// 池内存硬线：350 MB，触线不再新开实例。
const int kPoolHardLimitBytes = 350 * 1024 * 1024;

/// 实例空闲回收：5 分钟。
const Duration kPoolIdleTimeout = Duration(minutes: 5);

/// 单次调用超时：30 秒。
const Duration kInvokeTimeout = Duration(seconds: 30);

/// 熔断：10 分钟窗口内 5 次失败即打开，打开后 10 分钟内不再尝试。
const int kBreakerFailureThreshold = 5;

/// 熔断失败计数的统计窗口。
const Duration kBreakerWindow = Duration(minutes: 10);

/// 熔断打开后的冷却时长。
const Duration kBreakerCooldown = Duration(minutes: 10);

/// 同域并发上限（`SPEC.md` 7.2）。
const int kMaxConcurrencyPerHost = 4;

/// 同域最小请求间隔。
const Duration kMinIntervalPerHost = Duration(milliseconds: 150);

/// 单请求超时（在 30 s 整体预算之内）。
const Duration kRequestTimeout = Duration(seconds: 15);

/// 桥/协议里允许的媒体类型。
const List<String> kMediaKindNames = <String>['comic', 'novel', 'video'];

/// 四个方法名（冻结）。
const String kMethodFeed = 'feed';
const String kMethodSearch = 'search';
const String kMethodDetail = 'detail';
const String kMethodChapter = 'chapter';

/// 全部方法名。
const List<String> kAllMethods = <String>[
  kMethodFeed,
  kMethodSearch,
  kMethodDetail,
  kMethodChapter,
];
