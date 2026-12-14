/// manifest（`source.json`）模型与校验（`SPEC.md` 4.1 / 4.5 / 附录 A）。
library;

import 'limits.dart';

/// 媒体类型。`wire` 是协议字符串，冻结。
enum MediaKind {
  comic('comic'),
  novel('novel'),
  video('video');

  const MediaKind(this.wire);

  final String wire;

  static MediaKind? byWire(String? wire) {
    for (final MediaKind k in MediaKind.values) {
      if (k.wire == wire) return k;
    }
    return null;
  }
}

/// semver（主.次.修订，可带 `-prerelease` 与 `+build`）。
class Semver implements Comparable<Semver> {
  const Semver(this.major, this.minor, this.patch, {this.preRelease, this.build});

  final int major;
  final int minor;
  final int patch;
  final String? preRelease;
  final String? build;

  static final RegExp _pattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+([0-9A-Za-z.-]+))?$',
  );

  static Semver? tryParse(String? text) {
    if (text == null) return null;
    final RegExpMatch? m = _pattern.firstMatch(text.trim());
    if (m == null) return null;
    return Semver(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      preRelease: m.group(4),
      build: m.group(5),
    );
  }

  @override
  int compareTo(Semver other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    // 预发布版本低于同号正式版（`1.0.0-rc1 < 1.0.0`）。
    if (preRelease == null && other.preRelease == null) return 0;
    if (preRelease == null) return 1;
    if (other.preRelease == null) return -1;
    return preRelease!.compareTo(other.preRelease!);
  }

  bool operator >(Semver other) => compareTo(other) > 0;
  bool operator <(Semver other) => compareTo(other) < 0;
  bool operator >=(Semver other) => compareTo(other) >= 0;
  bool operator <=(Semver other) => compareTo(other) <= 0;

  @override
  String toString() => '$major.$minor.$patch'
      '${preRelease == null ? '' : '-$preRelease'}'
      '${build == null ? '' : '+$build'}';

  @override
  bool operator ==(Object other) =>
      other is Semver && compareTo(other) == 0 && toString() == other.toString();

  @override
  int get hashCode => toString().hashCode;
}

/// 登录方式声明。壳据此弹登录页或设置项。
class AuthSpec {
  const AuthSpec({
    required this.type,
    this.loginUrl,
    this.fields = const <AuthField>[],
  });

  /// `none` / `cookie` / `header` / `token`。
  final String type;
  final String? loginUrl;
  final List<AuthField> fields;

  bool get needsUserInput => type != 'none';
}

class AuthField {
  const AuthField({required this.key, required this.label, this.secret = false});

  final String key;
  final String label;
  final bool secret;
}

/// 分页风格声明。
class PagingSpec {
  const PagingSpec({required this.style});

  /// `cursor` 或 `page`。
  final String style;

  static const PagingSpec cursor = PagingSpec(style: 'cursor');
  static const PagingSpec page = PagingSpec(style: 'page');
}

/// 四个方法的能力开关。
class Capabilities {
  const Capabilities({
    required this.feed,
    required this.search,
    required this.detail,
    required this.chapter,
    this.auth,
    this.paging,
    this.filters = const <String>[],
  });

  final bool feed;
  final bool search;
  final bool detail;
  final bool chapter;
  final AuthSpec? auth;
  final PagingSpec? paging;

  /// 过滤器的键名清单（v1 只做展示，不约束取值）。
  final List<String> filters;

  bool supports(String method) => switch (method) {
        'feed' => feed,
        'search' => search,
        'detail' => detail,
        'chapter' => chapter,
        _ => false,
      };
}

/// 礼貌限速声明：插件只能调低不能调高（`SPEC.md` 4.1 / 7.2）。
class RateLimitSpec {
  const RateLimitSpec({
    this.concurrency = kMaxConcurrencyPerHost,
    this.minIntervalMs = 150,
  });

  final int concurrency;
  final int minIntervalMs;

  static const RateLimitSpec defaultSpec = RateLimitSpec(
    concurrency: kMaxConcurrencyPerHost,
  );
}

/// 缓存新鲜度声明。
class CacheSpec {
  const CacheSpec({this.feedTtlSec = 600, this.detailTtlSec = 3600});

  final int feedTtlSec;
  final int detailTtlSec;

  static const CacheSpec defaultSpec = CacheSpec();
}

/// 解析 manifest 时可注入的宿主侧事实。
class ManifestOptions {
  const ManifestOptions({
    this.supportedApiVersions = kSupportedApiVersions,
    this.hostVersion,
  });

  /// 宿主支持的协议主版本区间表。
  final List<int> supportedApiVersions;

  /// 宿主自身版本，用于 `minHostVersion` 反向约束；为 `null` 时不校验。
  final String? hostVersion;

  static const ManifestOptions defaults = ManifestOptions();
}

/// manifest 校验失败。`field` 是出错字段路径，直接给插件作者看。
class ManifestException implements Exception {
  ManifestException(this.field, this.message);

  final String field;
  final String message;

  @override
  String toString() => '$field: $message';
}

/// 一份通过校验的 manifest。
class Manifest {
  const Manifest({
    required this.id,
    required this.name,
    required this.version,
    required this.apiVersion,
    required this.mediaKinds,
    required this.entry,
    required this.hosts,
    required this.capabilities,
    this.auth,
    this.rateLimit = RateLimitSpec.defaultSpec,
    this.cache = CacheSpec.defaultSpec,
    this.permissions = const <String>{},
    this.minHostVersion,
    this.raw = const <String, Object?>{},
  });

  /// 反向域名式唯一标识，发布后不可更改。
  final String id;
  final String name;

  /// 插件自身版本。
  final Semver version;

  /// 协议主版本。
  final int apiVersion;
  final List<MediaKind> mediaKinds;

  /// 入口文件，v1 固定 `main.js`。
  final String entry;

  /// 网络白名单（域名 / IP，不带 scheme、路径、端口）。
  final List<String> hosts;
  final Capabilities capabilities;

  /// 便捷入口；等价于 `capabilities.auth`。
  final AuthSpec? auth;
  final RateLimitSpec rateLimit;
  final CacheSpec cache;
  final Set<String> permissions;
  final Semver? minHostVersion;

  /// 原始 JSON（未知字段原样保留，前向兼容）。
  final Map<String, Object?> raw;

  /// 该源是否声明了某媒体类型。
  bool declares(MediaKind kind) => mediaKinds.contains(kind);

  Set<MediaKind> get mediaKindSet => mediaKinds.toSet();
}

/// manifest 解析器。所有失败都是 [ManifestException]，`field` 定位到出错字段。
abstract final class ManifestParser {
  static final RegExp _idPattern = RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$');
  static final RegExp _hostPattern = RegExp(
    r'^(?=.{1,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)*[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$',
  );
  static final RegExp _ipv4Pattern = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');

  /// 解析并校验。失败抛 [ManifestException]。
  static Manifest parse(Object? json, {ManifestOptions options = ManifestOptions.defaults}) {
    if (json is! Map) {
      throw ManifestException('source.json', 'expected object, got ${_typeName(json)}');
    }
    final Map<Object?, Object?> map = json;

    final String id = _requiredString(map, 'id', options: options, maxChars: 128);
    if (!_idPattern.hasMatch(id)) {
      throw ManifestException(
        'id',
        'expected reverse-domain id like "io.example.nas", got "$id"',
      );
    }
    final String name = _requiredString(map, 'name', options: options, maxChars: kMaxManifestNameChars);
    if (name.trim().isEmpty) {
      throw ManifestException('name', 'expected non-empty string ≤$kMaxManifestNameChars chars');
    }

    final String versionText = _requiredString(map, 'version', options: options);
    final Semver? version = Semver.tryParse(versionText);
    if (version == null) {
      throw ManifestException('version', 'expected semver (e.g. 1.2.0), got "$versionText"');
    }

    final Object? apiVersionRaw = map['apiVersion'];
    if (apiVersionRaw is! int) {
      throw ManifestException('apiVersion', 'expected int, got ${_typeName(apiVersionRaw)}');
    }
    if (!options.supportedApiVersions.contains(apiVersionRaw)) {
      throw ManifestException(
        'apiVersion',
        'expected one of ${options.supportedApiVersions}, got $apiVersionRaw',
      );
    }

    final List<MediaKind> mediaKinds = _parseMediaKinds(map, options);

    final Object? entryRaw = map['entry'];
    if (entryRaw is! String) {
      throw ManifestException('entry', 'expected string "main.js", got ${_typeName(entryRaw)}');
    }
    if (entryRaw != 'main.js') {
      throw ManifestException('entry', 'v1 only supports "main.js", got "$entryRaw"');
    }

    final List<String> hosts = _parseHosts(map, options);

    final Object? capsRaw = map['capabilities'];
    if (capsRaw is! Map) {
      throw ManifestException('capabilities', 'expected object, got ${_typeName(capsRaw)}');
    }
    final Capabilities capabilities = _parseCapabilities(capsRaw);

    final AuthSpec? auth = _parseAuth(map['auth'], options, 'auth');
    final RateLimitSpec rateLimit = _parseRateLimit(map['rateLimit'], options);
    final CacheSpec cache = _parseCache(map['cache'], options);
    final Set<String> permissions = _parsePermissions(map['permissions'], options);
    final Semver? minHostVersion = _parseMinHostVersion(map['minHostVersion'], options);

    if (auth != null && !identical(auth, capabilities.auth) && capabilities.auth != null) {
      // 两处都写时以顶层为准（`SPEC.md` 4.1 顶层 `auth` 是安装页数据源）。
    }

    return Manifest(
      id: id,
      name: name,
      version: version,
      apiVersion: apiVersionRaw,
      mediaKinds: mediaKinds,
      entry: entryRaw,
      hosts: hosts,
      capabilities: capabilities,
      auth: auth ?? capabilities.auth,
      rateLimit: rateLimit,
      cache: cache,
      permissions: permissions,
      minHostVersion: minHostVersion,
      raw: map.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v)),
    );
  }

  // --- 字段级实现 ---------------------------------------------------------

  static List<MediaKind> _parseMediaKinds(Map<Object?, Object?> map, ManifestOptions options) {
    final Object? raw = map['mediaKind'];
    if (raw is! List) {
      throw ManifestException('mediaKind', 'expected array of comic|novel|video, got ${_typeName(raw)}');
    }
    if (raw.isEmpty) {
      throw ManifestException('mediaKind', 'expected at least one of comic|novel|video');
    }
    final List<MediaKind> kinds = <MediaKind>[];
    for (int i = 0; i < raw.length; i++) {
      final Object? item = raw[i];
      final MediaKind? kind = item is String ? MediaKind.byWire(item) : null;
      if (kind == null) {
        throw ManifestException(
          'mediaKind[$i]',
          'expected one of comic|novel|video, got ${_show(item)}',
        );
      }
      if (kinds.contains(kind)) {
        throw ManifestException('mediaKind[$i]', 'duplicate "${kind.wire}"');
      }
      kinds.add(kind);
    }
    return kinds;
  }

  static List<String> _parseHosts(Map<Object?, Object?> map, ManifestOptions options) {
    final Object? raw = map['hosts'];
    if (raw is! List) {
      throw ManifestException('hosts', 'expected non-empty array of host names, got ${_typeName(raw)}');
    }
    if (raw.isEmpty) {
      throw ManifestException('hosts', 'expected at least one host');
    }
    final List<String> hosts = <String>[];
    for (int i = 0; i < raw.length; i++) {
      final Object? item = raw[i];
      if (item is! String) {
        throw ManifestException('hosts[$i]', 'expected string, got ${_typeName(item)}');
      }
      final String host = item.trim().toLowerCase();
      if (host.contains('/') || host.contains(':')) {
        throw ManifestException('hosts[$i]', 'expected bare host without scheme/port/path, got "$item"');
      }
      final bool ok = _hostPattern.hasMatch(host) || _ipv4Pattern.hasMatch(host);
      if (!ok) {
        throw ManifestException('hosts[$i]', 'expected hostname or IPv4 address, got "$item"');
      }
      if (hosts.contains(host)) {
        throw ManifestException('hosts[$i]', 'duplicate "$host"');
      }
      hosts.add(host);
    }
    return hosts;
  }

  static Capabilities _parseCapabilities(Map<Object?, Object?> caps) {
    bool flag(String key) {
      final Object? value = caps[key];
      if (value is! bool) {
        throw ManifestException('capabilities.$key', 'expected bool, got ${_typeName(value)}');
      }
      return value;
    }

    final AuthSpec? auth = _parseAuth(caps['auth'], ManifestOptions.defaults, 'capabilities.auth');
    PagingSpec? paging;
    final Object? pagingRaw = caps['paging'];
    if (pagingRaw != null) {
      if (pagingRaw is! Map) {
        throw ManifestException('capabilities.paging', 'expected object, got ${_typeName(pagingRaw)}');
      }
      final Object? style = pagingRaw['style'];
      if (style != 'cursor' && style != 'page') {
        throw ManifestException('capabilities.paging.style', 'expected "cursor"|"page", got ${_show(style)}');
      }
      paging = PagingSpec(style: style! as String);
    }
    final List<String> filters = <String>[];
    final Object? filtersRaw = caps['filters'];
    if (filtersRaw != null) {
      if (filtersRaw is! List) {
        throw ManifestException('capabilities.filters', 'expected string array, got ${_typeName(filtersRaw)}');
      }
      for (int i = 0; i < filtersRaw.length; i++) {
        final Object? f = filtersRaw[i];
        if (f is! String) {
          throw ManifestException('capabilities.filters[$i]', 'expected string, got ${_typeName(f)}');
        }
        filters.add(f);
      }
    }
    return Capabilities(
      feed: flag('feed'),
      search: flag('search'),
      detail: flag('detail'),
      chapter: flag('chapter'),
      auth: auth,
      paging: paging,
      filters: filters,
    );
  }

  static AuthSpec? _parseAuth(Object? raw, ManifestOptions options, String path) {
    if (raw == null) return null;
    if (raw is! Map) {
      throw ManifestException(path, 'expected object, got ${_typeName(raw)}');
    }
    final Object? type = raw['type'];
    if (type != 'none' && type != 'cookie' && type != 'header' && type != 'token') {
      throw ManifestException('$path.type', 'expected none|cookie|header|token, got ${_show(type)}');
    }
    final Object? loginUrl = raw['loginUrl'];
    if (loginUrl != null && loginUrl is! String) {
      throw ManifestException('$path.loginUrl', 'expected string URL, got ${_typeName(loginUrl)}');
    }
    final List<AuthField> fields = <AuthField>[];
    final Object? fieldsRaw = raw['fields'];
    if (fieldsRaw != null) {
      if (fieldsRaw is! List) {
        throw ManifestException('$path.fields', 'expected array, got ${_typeName(fieldsRaw)}');
      }
      for (int i = 0; i < fieldsRaw.length; i++) {
        final Object? f = fieldsRaw[i];
        if (f is! Map) {
          throw ManifestException('$path.fields[$i]', 'expected object, got ${_typeName(f)}');
        }
        final Object? key = f['key'];
        final Object? label = f['label'];
        if (key is! String || key.isEmpty) {
          throw ManifestException('$path.fields[$i].key', 'expected non-empty string');
        }
        if (label is! String) {
          throw ManifestException('$path.fields[$i].label', 'expected string');
        }
        fields.add(AuthField(key: key, label: label, secret: f['secret'] == true));
      }
    }
    return AuthSpec(type: type! as String, loginUrl: loginUrl as String?, fields: fields);
  }

  static RateLimitSpec _parseRateLimit(Object? raw, ManifestOptions options) {
    if (raw == null) return RateLimitSpec.defaultSpec;
    if (raw is! Map) {
      throw ManifestException('rateLimit', 'expected object, got ${_typeName(raw)}');
    }
    final Object? concurrency = raw['concurrency'];
    final Object? minIntervalMs = raw['minIntervalMs'];
    int c = RateLimitSpec.defaultSpec.concurrency;
    int interval = RateLimitSpec.defaultSpec.minIntervalMs;
    if (concurrency != null) {
      if (concurrency is! int) {
        throw ManifestException('rateLimit.concurrency', 'expected int, got ${_typeName(concurrency)}');
      }
      if (concurrency < 1 || concurrency > kMaxConcurrencyPerHost) {
        throw ManifestException(
          'rateLimit.concurrency',
          'plugin may only lower the host limit ($kMaxConcurrencyPerHost), got $concurrency',
        );
      }
      c = concurrency;
    }
    if (minIntervalMs != null) {
      if (minIntervalMs is! int) {
        throw ManifestException('rateLimit.minIntervalMs', 'expected int, got ${_typeName(minIntervalMs)}');
      }
      if (minIntervalMs < RateLimitSpec.defaultSpec.minIntervalMs) {
        throw ManifestException(
          'rateLimit.minIntervalMs',
          'plugin may only raise the host interval (${RateLimitSpec.defaultSpec.minIntervalMs} ms), got $minIntervalMs',
        );
      }
      interval = minIntervalMs;
    }
    return RateLimitSpec(concurrency: c, minIntervalMs: interval);
  }

  static CacheSpec _parseCache(Object? raw, ManifestOptions options) {
    if (raw == null) return CacheSpec.defaultSpec;
    if (raw is! Map) {
      throw ManifestException('cache', 'expected object, got ${_typeName(raw)}');
    }
    int ttl(String key, int fallback) {
      final Object? v = raw[key];
      if (v == null) return fallback;
      if (v is! int || v < 0) {
        throw ManifestException('cache.$key', 'expected non-negative int, got ${_show(v)}');
      }
      return v;
    }
    return CacheSpec(
      feedTtlSec: ttl('feedTtlSec', CacheSpec.defaultSpec.feedTtlSec),
      detailTtlSec: ttl('detailTtlSec', CacheSpec.defaultSpec.detailTtlSec),
    );
  }

  static Set<String> _parsePermissions(Object? raw, ManifestOptions options) {
    if (raw == null) return const <String>{};
    if (raw is! List) {
      throw ManifestException('permissions', 'expected string array, got ${_typeName(raw)}');
    }
    const Set<String> known = <String>{'net', 'store', 'clipboard'};
    final Set<String> out = <String>{};
    for (int i = 0; i < raw.length; i++) {
      final Object? p = raw[i];
      if (p is! String || !known.contains(p)) {
        throw ManifestException('permissions[$i]', 'expected one of ${known.join('|')}, got ${_show(p)}');
      }
      out.add(p);
    }
    return out;
  }

  static Semver? _parseMinHostVersion(Object? raw, ManifestOptions options) {
    if (raw == null) return null;
    final Semver? v = raw is String ? Semver.tryParse(raw) : null;
    if (v == null) {
      throw ManifestException('minHostVersion', 'expected semver string, got ${_show(raw)}');
    }
    final String? host = options.hostVersion;
    if (host != null) {
      final Semver? current = Semver.tryParse(host);
      if (current != null && v > current) {
        throw ManifestException(
          'minHostVersion',
          'requires host ≥ $v, current host is $current',
        );
      }
    }
    return v;
  }

  static String _requiredString(
    Map<Object?, Object?> map,
    String key, {
    required ManifestOptions options,
    int? maxChars,
  }) {
    final Object? value = map[key];
    if (value is! String) {
      throw ManifestException(key, 'expected string, got ${_typeName(value)}');
    }
    if (value.trim().isEmpty) {
      throw ManifestException(key, 'expected non-empty string');
    }
    if (maxChars != null && value.runes.length > maxChars) {
      throw ManifestException(
        key,
        'expected ≤$maxChars chars, got ${value.runes.length}',
      );
    }
    return value;
  }

  static String _typeName(Object? v) => switch (v) {
        null => 'null',
        String() => 'string',
        int() => 'int',
        double() => 'double',
        bool() => 'bool',
        List() => 'array',
        Map() => 'object',
        _ => v.runtimeType.toString(),
      };

  static String _show(Object? v) {
    if (v == null) return 'null';
    if (v is String) return '"$v"';
    if (v is List) return 'array(${v.length})';
    if (v is Map) return 'object(${v.length})';
    return '$v';
  }
}
