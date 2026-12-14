/// 池内存观测（`SPEC.md` 5.2 软线 250 MB / 硬线 350 MB）。
library;

/// 读取「池当前占用字节数」的最小接口。
///
/// 生产实现后续接平台 API（`ActivityManager.MemoryInfo` / 进程 RSS 采样）；
/// 单测传假值，池的软硬线判断因此完全可测。
abstract interface class MemoryProbe {
  Future<int> currentBytes();
}

/// 永远返回常量（单测最常用）。
class FixedMemoryProbe implements MemoryProbe {
  const FixedMemoryProbe(this.bytes);

  final int bytes;

  @override
  Future<int> currentBytes() async => bytes;
}

/// 占位：生产尚未接平台 API 时返回 0，池据此认为「内存充裕」。
class ZeroMemoryProbe implements MemoryProbe {
  const ZeroMemoryProbe();

  @override
  Future<int> currentBytes() async => 0;
}

/// 把字节数格式化成日志可读的 MB/GB。
String formatBytes(int bytes) {
  const int mb = 1024 * 1024;
  if (bytes >= 1024 * mb) return '${(bytes / (1024 * mb)).toStringAsFixed(2)} GB';
  return '${(bytes / mb).toStringAsFixed(1)} MB';
}
