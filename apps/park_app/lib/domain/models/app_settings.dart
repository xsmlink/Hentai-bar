/// 设置域模型。纯 Dart（不 import Flutter），因此可以整体搬进 drift 或
/// 备份 JSON，UI 只读、不持有可变状态。
library;

/// 6 套强调色预设（`SPEC.md` 11.1）。seed 色值在 `lib/ui/tokens/` 里，
/// 这里只保留「选了哪一套」这个身份，保证 Domain 不认识任何色值。
enum AccentId { indigo, tealInk, moss, violet, amber, graphite }

/// 主题模式；默认深色。
enum AppearanceMode { dark, light, system }

/// 界面密度。
enum DensityLevel { compact, standard, comfortable }

/// 小说默认翻页方式（`SPEC.md` 8.2 三档）。
enum PageTurnMode { scroll, slide, fade }

/// 字号预设，映射到全局文字缩放。
enum FontSizePreset {
  small(0.9),
  standard(1.0),
  large(1.15);

  const FontSizePreset(this.scale);

  final double scale;
}

/// 阅读设置里行高的合法区间（与 `park_media` 排版参数一致）。
const double kReaderLineHeightMin = 1.7;
const double kReaderLineHeightMax = 1.9;

/// 下载并发与缓存上限的可选值（设置页用，避免组件里写数组字面量）。
const List<int> kConcurrencyChoices = <int>[1, 2, 3, 4, 6];
const List<int> kCacheLimitChoicesMb = <int>[128, 256, 512, 1024, 2048];

/// 全局设置。不可变；所有修改走 `copyWith` 后整体交给 `SettingsRepository` 保存。
class AppSettings {
  const AppSettings({
    this.appearance = AppearanceMode.light,
    this.incognito = false,
    this.autoCheckUpdates = true,
    this.catalogIndexUrl = '',
    this.searchHistory = const <String>[],
    this.accent = AccentId.indigo,
    this.fontSize = FontSizePreset.standard,
    this.density = DensityLevel.standard,
    this.pageTurn = PageTurnMode.slide,
    this.cropMargins = true,
    this.readerLineHeight = 1.8,
    this.concurrency = 3,
    this.cacheLimitMb = 512,
    this.wifiOnlyDownloads = true,
  });

  final AppearanceMode appearance;

  /// 无痕模式：不记录历史与阅读进度。
  final bool incognito;

  /// 收藏/订阅是否自动检查更新。
  final bool autoCheckUpdates;

  /// 源目录索引地址（空 = 没有源；App 不再自带源）。
  final String catalogIndexUrl;

  /// 最近搜索过的词（新→旧，最多 20 条）。
  final List<String> searchHistory;

  static const int kMaxSearchHistory = 20;
  final AccentId accent;
  final FontSizePreset fontSize;
  final DensityLevel density;
  final PageTurnMode pageTurn;

  /// 漫画默认裁白边（`SPEC.md` 8.1 第 7 条）。
  final bool cropMargins;

  /// 阅读器行高，夹在 1.7–1.9。
  final double readerLineHeight;

  /// 网络并发数。
  final int concurrency;

  /// 媒体缓存上限（MB）。
  final int cacheLimitMb;

  /// 仅 Wi-Fi 下载。
  final bool wifiOnlyDownloads;

  AppSettings copyWith({
    AppearanceMode? appearance,
    bool? incognito,
    bool? autoCheckUpdates,
    String? catalogIndexUrl,
    List<String>? searchHistory,
    AccentId? accent,
    FontSizePreset? fontSize,
    DensityLevel? density,
    PageTurnMode? pageTurn,
    bool? cropMargins,
    double? readerLineHeight,
    int? concurrency,
    int? cacheLimitMb,
    bool? wifiOnlyDownloads,
  }) {
    return AppSettings(
      appearance: appearance ?? this.appearance,
      incognito: incognito ?? this.incognito,
      autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
      catalogIndexUrl: catalogIndexUrl ?? this.catalogIndexUrl,
      searchHistory: searchHistory ?? this.searchHistory,
      accent: accent ?? this.accent,
      fontSize: fontSize ?? this.fontSize,
      density: density ?? this.density,
      pageTurn: pageTurn ?? this.pageTurn,
      cropMargins: cropMargins ?? this.cropMargins,
      readerLineHeight: readerLineHeight ?? this.readerLineHeight,
      concurrency: concurrency ?? this.concurrency,
      cacheLimitMb: cacheLimitMb ?? this.cacheLimitMb,
      wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
    );
  }

  /// 备份 / drift 适配用的稳定形状：只放可枚举字符串，不放任何 UI 文本。
  Map<String, Object?> toJson() => <String, Object?>{
        'appearance': appearance.name,
        'incognito': incognito,
        'autoCheckUpdates': autoCheckUpdates,
        'catalogIndexUrl': catalogIndexUrl,
        'searchHistory': searchHistory,
        'accent': accent.name,
        'fontSize': fontSize.name,
        'density': density.name,
        'pageTurn': pageTurn.name,
        'cropMargins': cropMargins,
        'readerLineHeight': readerLineHeight,
        'concurrency': concurrency,
        'cacheLimitMb': cacheLimitMb,
        'wifiOnlyDownloads': wifiOnlyDownloads,
      };

  /// 容错解析：未知枚举值回落到默认值，缺失字段用默认值（旧备份可读）。
  factory AppSettings.fromJson(Map<String, Object?> json) {
    const AppSettings fallback = AppSettings();
    return AppSettings(
      appearance: _enumByName(AppearanceMode.values, json['appearance'],
          fallback.appearance),
      accent: _enumByName(AccentId.values, json['accent'], fallback.accent),
      fontSize: _enumByName(
          FontSizePreset.values, json['fontSize'], fallback.fontSize),
      density:
          _enumByName(DensityLevel.values, json['density'], fallback.density),
      pageTurn:
          _enumByName(PageTurnMode.values, json['pageTurn'], fallback.pageTurn),
      cropMargins: json['cropMargins'] as bool? ?? fallback.cropMargins,
      incognito: json['incognito'] as bool? ?? fallback.incognito,
      autoCheckUpdates:
          json['autoCheckUpdates'] as bool? ?? fallback.autoCheckUpdates,
      catalogIndexUrl:
          (json['catalogIndexUrl'] as String?)?.trim() ?? fallback.catalogIndexUrl,
      searchHistory: _clampHistory(json['searchHistory']),
      readerLineHeight: _clampLineHeight(json['readerLineHeight']),
      concurrency: _clampInt(
          json['concurrency'], kConcurrencyChoices.first,
          kConcurrencyChoices.last,
          fallback.concurrency),
      cacheLimitMb: _clampInt(
          json['cacheLimitMb'], kCacheLimitChoicesMb.first,
          kCacheLimitChoicesMb.last, fallback.cacheLimitMb),
      wifiOnlyDownloads:
          json['wifiOnlyDownloads'] as bool? ?? fallback.wifiOnlyDownloads,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.appearance == appearance &&
      other.accent == accent &&
      other.fontSize == fontSize &&
      other.density == density &&
      other.pageTurn == pageTurn &&
      other.cropMargins == cropMargins &&
      other.readerLineHeight == readerLineHeight &&
      other.concurrency == concurrency &&
      other.cacheLimitMb == cacheLimitMb &&
      other.wifiOnlyDownloads == wifiOnlyDownloads;

  @override
  int get hashCode => Object.hash(
        appearance,
        accent,
        fontSize,
        density,
        pageTurn,
        cropMargins,
        readerLineHeight,
        concurrency,
        cacheLimitMb,
        wifiOnlyDownloads,
      );
}

double _clampLineHeight(Object? raw) {
  final double value = raw is num ? raw.toDouble() : 1.8;
  if (value < kReaderLineHeightMin) return kReaderLineHeightMin;
  if (value > kReaderLineHeightMax) return kReaderLineHeightMax;
  return value;
}

int _clampInt(Object? raw, int min, int max, int fallback) {
  final int value = raw is int ? raw : fallback;
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final T value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

List<String> _clampHistory(Object? raw) {
  if (raw is! List) return const <String>[];
  final List<String> out = <String>[];
  for (final Object? item in raw) {
    if (item is! String) continue;
    final String q = item.trim();
    if (q.isEmpty || out.contains(q)) continue;
    out.add(q);
    if (out.length >= AppSettings.kMaxSearchHistory) break;
  }
  return out;
}
