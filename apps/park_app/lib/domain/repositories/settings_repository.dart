import '../models/app_settings.dart';

/// 设置仓库。P3 用内存实现；后续换 drift 时接口不变
/// （`AppSettings.toJson/fromJson` 就是适配点）。
abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);

  /// 备份文件所在位置（可读给人看的路径）；没有文件（内存实现）时为 null。
  String? get backupPath;

  /// 上次备份时间，从未备份返回 null。
  Future<DateTime?> lastBackupAt();

  /// 生成备份并返回备份时间。v1.0 先把内容落在应用私有目录。
  Future<DateTime> createBackup();

  /// 从指定文件恢复（用户自己挑的备份文件）；返回恢复后的设置。
  Future<AppSettings> restoreBackupFromFile(String path);

  /// 从最近一次备份恢复（返回恢复后的设置）。
  Future<AppSettings> restoreBackup();

  /// 清理媒体缓存，返回释放的字节数。
  Future<int> clearCache();
}
