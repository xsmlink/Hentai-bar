/// 媒体管线（P3-c）：图片管线、漫画预加载策略、小说分页、播放器抽象。
///
/// 这一层不认识站点、不认识 drift：调用方给协议实体与解码器，这里只做判定与编排
/// （`SPEC.md` 3.1：Runtime 不做业务判断，UI 不直接解码）。
library;

export 'comic/comic_models.dart';
export 'image/image_cache.dart';
export 'image/image_decoder.dart';
export 'image/image_limits.dart';
export 'image/image_pipeline.dart';
export 'image/image_slicer.dart';
export 'novel/novel_models.dart';
export 'video/player_controller.dart';
export 'video/video_player_adapter.dart';
