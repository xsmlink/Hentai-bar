/// 统一错误码（`SPEC.md` 4.4，字符串冻结，只增不改）。
library;

/// 冻结的错误码集合。
///
/// `wire` 是对外字符串，**不可改**；`retryable` 由宿主按码判定，UI 只读这个布尔值
/// 决定是否显示「重试」，不解析 `message`。
enum ErrorCode {
  network('E_NETWORK', retryable: true),
  timeout('E_TIMEOUT', retryable: true),
  blocked('E_BLOCKED', retryable: true),
  auth('E_AUTH', retryable: false),
  notfound('E_NOTFOUND', retryable: false),
  parse('E_PARSE', retryable: false),
  limit('E_LIMIT', retryable: false),
  host('E_HOST', retryable: false),
  unsupported('E_UNSUPPORTED', retryable: false),
  internal('E_INTERNAL', retryable: false);

  const ErrorCode(this.wire, {required this.retryable});

  /// 对外字符串，冻结。
  final String wire;

  /// 是否允许用户点「重试」。由宿主写入错误对象，UI 只读它。
  final bool retryable;

  static final Map<String, ErrorCode> _byWire = <String, ErrorCode>{
    for (final ErrorCode c in ErrorCode.values) c.wire: c,
  };

  /// 按冻结字符串取码；未知码返回 `null`（宿主不得自造码）。
  static ErrorCode? byWire(String? wire) => wire == null ? null : _byWire[wire];

  /// 宽松解析：未知码视为 `E_INTERNAL`（宿主不得自造码，但仍要能显示错误）。
  static ErrorCode coerce(String? wire) => byWire(wire) ?? ErrorCode.internal;
}

/// 冻结表里的全部错误码字符串（CI 用它校验代码里出现的码）。
final Set<String> kFrozenErrorCodes = <String>{
  for (final ErrorCode c in ErrorCode.values) c.wire,
};

/// 协议错误对象：`{code, sourceKey, method, message, retryable}`（`SPEC.md` 4.4）。
///
/// 插件抛错时只给 `code` 与 `message`，其余由宿主补齐；`retryable` 永远由宿主按错
/// 误码写成，**插件传什么都会被覆盖**。
class ParkError implements Exception {
  ParkError(
    this.code,
    String message, {
    this.sourceKey,
    this.method,
    bool? retryable,
    this.cause,
  })  : message = _humanize(message),
        _retryableOverride = retryable;

  /// 从宿主侧异常构造（网络、超时等）。
  factory ParkError.host(
    ErrorCode code,
    String message, {
    String? sourceKey,
    String? method,
    Object? cause,
  }) =>
      ParkError(code, message, sourceKey: sourceKey, method: method, cause: cause);

  /// 从引擎返回的 `{code, message}` 对象构造。
  factory ParkError.fromJson(
    Object? json, {
    String? sourceKey,
    String? method,
    Object? cause,
  }) {
    if (json is! Map) {
      return ParkError(
        ErrorCode.internal,
        'source returned a malformed error object',
        sourceKey: sourceKey,
        method: method,
        cause: cause,
      );
    }
    final ErrorCode code = ErrorCode.coerce(json['code'] as String?);
    final Object? rawMessage = json['message'];
    return ParkError(
      code,
      rawMessage is String && rawMessage.isNotEmpty ? rawMessage : code.wire,
      sourceKey: sourceKey,
      method: method,
      cause: cause,
    );
  }

  final ErrorCode code;
  final String? sourceKey;
  final String? method;

  /// 给用户看的人话，≤ 120 字。
  final String message;

  /// 原始异常，仅用于日志，不进 `toJson`。
  final Object? cause;

  final bool? _retryableOverride;

  /// `retryable` 默认由错误码决定；只有宿主显式覆盖时才不同（例如 `E_BLOCKED`
  /// 已经自动重试过一次，宿主可以把它标成不可重试）。
  bool get retryable => _retryableOverride ?? code.retryable;

  /// 是否会触发熔断计数。`E_INTERNAL` 与网络/超时类算「源自身出了问题」。
  bool get countsTowardBreaker =>
      code == ErrorCode.internal ||
      code == ErrorCode.network ||
      code == ErrorCode.timeout ||
      code == ErrorCode.blocked ||
      code == ErrorCode.parse;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code.wire,
        'sourceKey': sourceKey,
        'method': method,
        'message': message,
        'retryable': retryable,
      };

  @override
  String toString() =>
      'ParkError(${code.wire}${method == null ? '' : ' $method'}'
      '${sourceKey == null ? '' : ' @$sourceKey'}): $message';

  static String _humanize(String message) {
    final String flat = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.isEmpty) return '未知错误';
    final List<int> runes = flat.runes.toList();
    if (runes.length <= 120) return flat;
    return '${String.fromCharCodes(runes.take(119))}…';
  }
}
