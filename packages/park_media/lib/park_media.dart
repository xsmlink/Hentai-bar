/// `park_media` —— 阅读器媒体管线的**纯函数**层。
///
/// 只依赖 Dart SDK：不碰 Flutter、不碰 IO、不用第三方包（`SPEC.md` 8.1 / 8.2 / 16）。
/// 渲染层与缓存层只调用这里的函数取结果，不重算同一份判定。
library;

export 'src/bigram.dart';
export 'src/crop.dart';
export 'src/naming.dart';
export 'src/pagination.dart';
