import 'package:park_protocol/park_protocol.dart';

/// 一条已安装源的记录（`SPEC.md` 9.1 `sources` 表的域侧视图）。
///
/// Domain 不认识 drift：这里只保留「这个源是谁、支持哪些媒体类型、开没开」。
class SourceEntry {
  const SourceEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.mediaKinds,
    this.enabled = true,
    this.installedAt,
  });

  /// manifest 的反向域名 id（发布后不可改）。
  final String id;
  final String name;

  /// 插件自身版本（semver 字符串，比较交给 `park_protocol`）。
  final String version;

  /// 协议主版本，v1 恒为 1。
  final int apiVersion;

  final List<MediaKind> mediaKinds;

  /// 停用不卸载：store 与 Cookie 都保留（`SPEC.md` 16 章）。
  final bool enabled;

  final DateTime? installedAt;

  /// 该源是否声明了某媒体类型。
  bool declares(MediaKind kind) => mediaKinds.contains(kind);

  SourceEntry copyWith({
    String? name,
    String? version,
    int? apiVersion,
    List<MediaKind>? mediaKinds,
    bool? enabled,
    DateTime? installedAt,
  }) {
    return SourceEntry(
      id: id,
      name: name ?? this.name,
      version: version ?? this.version,
      apiVersion: apiVersion ?? this.apiVersion,
      mediaKinds: mediaKinds ?? this.mediaKinds,
      enabled: enabled ?? this.enabled,
      installedAt: installedAt ?? this.installedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SourceEntry &&
      other.id == id &&
      other.name == name &&
      other.version == version &&
      other.apiVersion == apiVersion &&
      other.enabled == enabled &&
      other.installedAt == installedAt &&
      _sameKinds(other.mediaKinds, mediaKinds);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        version,
        apiVersion,
        enabled,
        installedAt,
        Object.hashAll(mediaKinds),
      );

  static bool _sameKinds(List<MediaKind> a, List<MediaKind> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() => 'SourceEntry($id, $name, $version, enabled=$enabled)';
}
