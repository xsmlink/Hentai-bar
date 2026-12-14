import 'package:park_protocol/park_protocol.dart' show MediaKind;

/// 可安装的源目录条目（来自 Venera `index.json`：`{name, url, key, version}`）。
///
/// 这是「发现 → 全部站点」的数据源：49 个漫画源不再靠虚构种子，而是用户真实的索引。
class CatalogSource {
  const CatalogSource({
    required this.key,
    required this.name,
    required this.scriptUrl,
    required this.version,
    this.mediaKinds = const <MediaKind>[MediaKind.comic],
    this.description,
    this.installed = false,
  });

  /// 源的唯一键（Venera 的 `key`，也是源脚本里 `class.key`）。
  final String key;

  /// 展示名（`name`）。
  final String name;

  /// 源脚本地址（`url`，jsDelivr 上的 `.js`）。
  final String scriptUrl;

  /// 源版本（`version`）。
  final String version;

  /// 该源提供的内容类型；Venera 索引目前都是漫画源。
  final List<MediaKind> mediaKinds;
  final String? description;

  /// 是否已安装到本机。
  final bool installed;

  CatalogSource copyWith({bool? installed, String? description}) => CatalogSource(
        key: key,
        name: name,
        scriptUrl: scriptUrl,
        version: version,
        mediaKinds: mediaKinds,
        description: description ?? this.description,
        installed: installed ?? this.installed,
      );

  /// 从 index.json 的一条解析；形状不对返回 null（索引允许有坏条目，不整体失败）。
  static CatalogSource? fromJson(Object? json) {
    if (json is! Map) return null;
    final Object? key = json['key'];
    final Object? name = json['name'];
    final Object? url = json['url'];
    if (key is! String || key.isEmpty || name is! String || url is! String) return null;
    return CatalogSource(
      key: key,
      name: name,
      scriptUrl: url,
      version: json['version'] is String ? json['version']! as String : '',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'key': key,
        'name': name,
        'url': scriptUrl,
        'version': version,
        'installed': installed,
      };
}
