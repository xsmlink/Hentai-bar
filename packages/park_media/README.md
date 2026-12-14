# park_media

阅读器媒体管线的**纯函数层**。只依赖 Dart SDK：没有 Flutter、没有 IO、没有第三方包
（`dev_dependencies` 只有 `test`）。

> 定位：渲染层 / 缓存层**只调用**这里的函数取结果，不在别处重算同一份判定。
> 这样「裁多少、分几页、叫什么名、怎么切词」都可单测、可复现，换 UI 不动逻辑。

## 规格出处

| 能力 | 文件 | `SPEC.md` 出处 |
|---|---|---|
| FTS5 中文 bigram 切分 | `lib/src/bigram.dart` | 16 章「FTS5 中文」（unicode61 + 写入前 bigram，查询同样切分）、9.2 `works_fts`、17 章 D8 |
| 漫画裁白边判定 | `lib/src/crop.dart` | 8.1 第 7 条（默认开、阈值 0.92 亮度、连续 3% 边宽才裁、设置可关） |
| 小说排版与分页 | `lib/src/pagination.dart` | 8.2「排版」（字号 14–26、行距 1.4–2.0、段距 0.6em）、「分页」（按章节 + 排版参数缓存）、「进度」（`chapterId + charOffset`） |
| CBZ 文件名 | `lib/src/naming.dart` | 8.1 第 8 条（`作品名 - 章节名.cbz`） |
| 图片缓存路径 | `lib/src/naming.dart` | 8.1 第 6 条（`sourceId/workId/chapterId/page`） |

## 用法

```dart
import 'package:park_media/park_media.dart';

// FTS5：写索引与查索引用同一套切分
bigrams('深空拾荒者');        // [深空, 空拾, 拾荒, 荒者]
ftsQuery('深空拾荒');         // "深空" AND "空拾" AND "拾荒"

// 裁白边：输入是亮度采样，不是图片
final insets = detectInsets(
  BorderScan(rows: rowLuma, cols: colLuma, width: w, height: h),
);                             // CropInsets(top:…, bottom:…, left:…, right:…)

// 分页
final layout = NovelLayout.clamped(fontSize: 18, pageWidth: 360, pageHeight: 640);
final pages = paginate(text, layout);          // [PageSlice(0, 812), …]
final page = pageOfOffset(pages, charOffset);  // 进度 → 页序
final offset = clampOffset(text, saved);       // 外部偏移 → 安全偏移

// 命名
cbzFileName('深空拾荒者', '第1章 启程');  // 深空拾荒者 - 第1章 启程.cbz
cachePath(sourceId: 'com.demo.comic', workId: 'comic-1', chapterId: 'comic-1-c1', page: 3);
// com.demo.comic/comic-1/comic-1-c1/3
```

## 近似假设（工程取舍，均写死在代码注释里）

1. **字符宽度**：汉字 = `1.0 × fontSize`，ASCII = `0.5 × fontSize`，其余（emoji、全角符号、其它文字）
   = `1.0 × fontSize`。不量字体、不做 kern/shaping —— 分页只求「稳定且可测」，
   真机若偏移一两行，属于预期误差，靠滚动兜住，不回头改这里的算法。
2. **行高**：`行距 × 字号`；**段间距**：`段距(em) × 字号`，只在页内非首行前加。
3. **分段**：只按 `\n` 切（`\r\n` 的 `\r` 归上一页）；空行（只有空白）不单独成行，也不占页高。
4. **裁白边输入**：一维亮度采样（每行/每列一个 0–1 均值）。采样数可以少于像素数（下采样），
   判定按 `min(采样数, 像素数)` 扫描，多出的像素不动。
5. **bigram 的取舍**：孤立单字整字入索引；查询里的单字走**前缀匹配**（`"深"*`），
   这样 `深空` 能被 `深` 命中。代价：查单字**不命中**以它结尾的 bigram
   （`者` 命不中 `荒者`）——这是 FTS5 bigram 的固有取舍，查询通常两字以上。
6. **全角数字/全角字母**（`１２３`、`ＡＢＣ`）不算 ASCII，按分隔符处理；ASCII 字母数字整体
   保留并小写（`Hello` → `hello`）。

## 边界与保证

- **bigrams / ftsQuery**：任意 Unicode 输入不抛异常；emoji、全角标点、空白都是分隔符，
  不会跨它们造词；`ftsQuery` 去重保序，词数上限 `kMaxFtsTerms = 64`。
- **detectInsets**：`enabled: false` → 全 0；全白图至少保留 1 行/1 列（不裁成 0 尺寸）；
  全黑图不裁；亮度 `< 0.92` 不算白；行/列采样长度与像素数不一致时按最小长度处理。
- **paginate**：页区间左闭右开、相邻页首尾相接、末页 `endChar == text.length`（任意偏移都能落到一页）；
  不拆代理对、不拆 ZWJ 组合与组合附加符；页尾优先回退到段落边界（至少保留 1 行，不会死循环）；
  空文本 / 纯空白 → 0 页；超长单段自动分页；越界排版参数自动夹取，不抛异常。
- **cbzFileName / cachePath**：去掉 `/\:*?"<>|` 与全部控制字符，折叠连续空白，去首尾点与空格，
  单段 ≤ 80 码位（截断不拆代理对，扩展名不受影响），空段回退 `未命名`；
  `cachePath` 的段清洗保证不会出现 `..` 穿越或隐藏目录。

## 与渲染层的分工

| 这里（纯函数） | 渲染层（Flutter / IO） |
|---|---|
| 判定该裁哪几条边、裁几像素 | 解码图片、缩出亮度采样、套用 `CropInsets` |
| 文本 → 页区间 | 造 `TextPainter`、真正折行与绘制 |
| 分页缓存 key 的字符串格式 | 按 key 存 map / LRU，改字号只重排当前章 |
| 文件名与缓存相对路径 | 拼 SAF / 缓存根目录、落盘、打包 CBZ |
| bigram 词表与查询串 | 建 FTS5 表、执行 SQL |

## 开发

```bash
cd packages/park_media
dart pub get
dart analyze
dart test
```

零第三方依赖：除 `test` 外不许加依赖。代理对只用 `runes` / 手写码位运算处理，
不引入 `characters`（ZWJ 序列的「簇」在这里按 `组合符 + 变体选择符 + ZWJ` 自实现，够排版用）。
