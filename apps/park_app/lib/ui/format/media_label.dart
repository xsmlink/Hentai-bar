import 'package:park_protocol/park_protocol.dart';

/// 媒体类型的中文名（壳只做展示翻译，不推断媒体语义）。
String mediaKindLabel(MediaKind kind) => switch (kind) {
      MediaKind.comic => '漫画',
      MediaKind.novel => '小说',
      MediaKind.video => '视频',
    };
