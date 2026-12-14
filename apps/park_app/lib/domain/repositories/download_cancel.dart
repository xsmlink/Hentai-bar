import 'downloads_repository.dart';

/// 「取消下载」的补充接口（P3-c 新增）。
///
/// [DownloadsRepository] 的既有方法只覆盖 入队 / 暂停 / 继续 / 重试 / 清理，
/// 没有取消——但状态机需要「把任务连同临时文件一起扔掉」。新增独立接口而不是
/// 往旧接口塞方法，是为了不改既有签名（既有假仓库与页面测试都不受影响）。
abstract interface class CancellableDownloads {
  /// 取消任务：删任务行、删临时文件；已完成产物与收藏不动。
  Future<void> cancel(String taskId);
}
