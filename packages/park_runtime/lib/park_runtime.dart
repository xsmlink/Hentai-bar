/// 源插件阅读器 · 运行时包（P1）。
///
/// 职责（`SPEC.md` 第 3 章四层里的 Runtime 层）：
/// - [`EngineInstance`] / [`EngineFactory`]：引擎抽象，Node 子进程实现见
///   [`NodeEngineFactory`]；
/// - [`InstancePool`]：≤6 实例、懒启动、LRU、空闲 5 min、软 250 MB / 硬 350 MB；
/// - [`Breaker`]：10 分钟窗口 5 次失败 → 打开 10 分钟；
/// - [`SourceBridge`]：六个白名单 API + `hosts` 校验 + 限速重试 + Cookie 罐；
/// - [`RateLimiter`]：同域并发 ≤4、最小间隔 150 ms、`Retry-After`、5xx 重试；
/// - [`HostRotator`] / [`HostPreference`]：`SPEC.md` 7.2 的域名切换与「当前域」偏好；
/// - [`RuntimeHost`]：`invoke(sourceId, method, params)`，按 `SPEC.md` 5.4 六步。
///
/// 纪律：本包不认识任何站点，也不做媒体类型语义判断；所有时间判断走可注入
/// [`Clock`]，单测可以快进。
library;

export 'src/assembly.dart' show ParkRuntime;
export 'src/breaker.dart'
    show Breaker, BreakerSnapshot, BreakerStatus;
export 'src/bridge.dart'
    show
        AuthLauncher,
        CookieJarFactory,
        SourceBridge,
        kAllowedHttpMethods,
        kBridgeApis;
export 'src/clock.dart' show Clock, FakeClock, SystemClock;
export 'src/cookie_jar.dart'
    show CookieJar, CookiePersistence, MemoryCookieJar, MemoryCookiePersistence;
export 'src/crypto.dart' show Digests, kSupportedDigests, normalizeAlgorithm;
export 'src/engine.dart' show EngineFactory, EngineInstance, SourcePackage;
export 'src/host.dart' show RuntimeHost;
export 'src/host_rotation.dart'
    show
        HostPreference,
        HostPreferencePersistence,
        HostRotator,
        MemoryHostPreference,
        MemoryHostPreferencePersistence,
        kHostFailureCodes,
        kHostFailureThreshold;
export 'src/http.dart'
    show HttpRequestSpec, HttpResponseData, HttpTransport, IoHttpTransport;
export 'src/log_buffer.dart' show SourceLogBuffer, SourceLogEntry;
export 'src/memory.dart'
    show FixedMemoryProbe, MemoryProbe, ZeroMemoryProbe, formatBytes;
export 'src/node_engine.dart'
    show NodeEngineClient, NodeEngineFactory, kDefaultEnginePath;
export 'src/pool.dart'
    show
        EvictionReason,
        InstancePool,
        Pool,
        PoolEvictionHook,
        PoolStats,
        PooledInstance;
export 'src/rate_limiter.dart'
    show
        RetryPolicy,
        RateLimiter,
        blockedRetryDelay,
        isBlockedStatus,
        isRetriableServerError,
        kBlockedBackoff,
        kMaxBlockedRetries,
        kMaxRetryAfterWait,
        kServerErrorRetryDelay,
        kServerErrorRetries,
        parseRetryAfter;
export 'src/registry.dart' show MemorySourceRegistry, SourceRegistry;
export 'src/store.dart'
    show MemoryStorePersistence, SourceStore, StorePersistence;
export 'src/timeouts.dart' show raceTimeout;
