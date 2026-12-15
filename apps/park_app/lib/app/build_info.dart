/// 构建期注入的版本号（CI 用 `--dart-define=PARK_VERSION=<tag>` 传）。
///
/// 与 Android 的 versionName 同源，避免「关于页写的版本」和「安装包里的版本」对不上。
const String kParkVersion = String.fromEnvironment('PARK_VERSION', defaultValue: 'dev');
