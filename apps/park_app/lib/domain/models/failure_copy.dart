/// 给用户看的失败文案（`SPEC.md` 11.2：错误码不直接暴露，显示人话 + 重试）。
///
/// 错误码只留在日志侧（`debugDetail`），UI 只读 [message]。
abstract final class FailureCopy {
  static const String generic = '内容没能加载出来，稍后重试一下。';
  static const String offline = '当前离线，先看看已经缓存的内容。';
  static const String downloadFailed = '下载中断了，可以重新开始。';
  static const String settingsFailed = '设置没能保存，再试一次。';
  static const String backupFailed = '备份没有完成，再试一次。';
  static const String cacheFailed = '缓存没能清理干净，稍后再试。';
  static const String sourcesMissing = '还没有装源，装上之后书架才有内容。';
  static const String emptyShelf = '收藏和最近阅读都还空着。';
  static const String emptyHistory = '还没有阅读记录，打开一本书就会出现在这里。';
  static const String emptyDownloads = '没有下载任务。';
  static const String retry = '重试';
}
