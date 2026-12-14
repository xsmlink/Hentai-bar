import 'package:park_media/park_media.dart';
import 'package:test/test.dart';

/// 造一组行亮度：开头 [whiteTop] 行白、末尾 [whiteBottom] 行白、其余 [dark]。
List<double> _rows({
  required int length,
  required int whiteTop,
  required int whiteBottom,
  double dark = 0.2,
  double white = 1.0,
}) {
  return List<double>.generate(length, (int i) {
    if (i < whiteTop || i >= length - whiteBottom) return white;
    return dark;
  });
}

List<double> _flat(int length, double value) =>
    List<double>.filled(length, value, growable: false);

void main() {
  group('detectInsets', () {
    test('上边 5% 白 + 下边 2% 白 → 只裁上（2% 不满足 3% 最小带）', () {
      final scan = BorderScan(
        rows: _rows(length: 100, whiteTop: 5, whiteBottom: 2),
        cols: _flat(200, 0.2),
        width: 200,
        height: 100,
      );
      expect(
        detectInsets(scan),
        const CropInsets(top: 5, bottom: 0, left: 0, right: 0),
      );
    });

    test('四条边都够宽时四边都裁', () {
      final scan = BorderScan(
        rows: _rows(length: 100, whiteTop: 10, whiteBottom: 8),
        cols: _rows(length: 200, whiteTop: 12, whiteBottom: 20),
        width: 200,
        height: 100,
      );
      expect(
        detectInsets(scan),
        const CropInsets(top: 10, bottom: 8, left: 12, right: 20),
      );
    });

    test('全白图不裁到 0 尺寸，至少保留 1 行 1 列', () {
      final scan = BorderScan(
        rows: _flat(100, 1.0),
        cols: _flat(200, 1.0),
        width: 200,
        height: 100,
      );
      final insets = detectInsets(scan);
      expect(insets.cropHeight(100), 1);
      expect(insets.cropWidth(200), 1);
      expect(insets.top + insets.bottom, 99);
      expect(insets.left + insets.right, 199);
    });

    test('全黑图不裁', () {
      final scan = BorderScan(
        rows: _flat(100, 0.0),
        cols: _flat(200, 0.0),
        width: 200,
        height: 100,
      );
      expect(detectInsets(scan), CropInsets.zero);
    });

    test('enabled: false 时一律不裁', () {
      final scan = BorderScan(
        rows: _rows(length: 100, whiteTop: 30, whiteBottom: 30),
        cols: _rows(length: 200, whiteTop: 40, whiteBottom: 40),
        width: 200,
        height: 100,
      );
      expect(detectInsets(scan, enabled: false), CropInsets.zero);
    });

    test('阈值 0.92 以下的白不算白', () {
      final scan = BorderScan(
        rows: _rows(length: 100, whiteTop: 10, whiteBottom: 10, white: 0.9),
        cols: _flat(200, 0.9),
        width: 200,
        height: 100,
      );
      expect(detectInsets(scan), CropInsets.zero);
      // 阈值可调：降到 0.9 就裁了。
      expect(detectInsets(scan, threshold: 0.9).top, 10);
    });

    test('采样长度与像素数不匹配时按最小长度处理', () {
      // 只有 100 个行采样，但声称 40 px 高：按 40 行算，全白也只剩 1 行。
      final scan = BorderScan(
        rows: _flat(100, 1.0),
        cols: _flat(200, 1.0),
        width: 200,
        height: 40,
      );
      final insets = detectInsets(scan);
      expect(insets.cropHeight(40), 1);
      expect(insets.top + insets.bottom, 39);
    });

    test('minStillRows 可关掉噪点误判', () {
      // 60 行图：3% ≈ 2 行，上边只有 2 行白 → 默认 3 行门槛不裁，降到 2 才裁。
      final scan = BorderScan(
        rows: _rows(length: 60, whiteTop: 2, whiteBottom: 0),
        cols: _flat(200, 0.2),
        width: 200,
        height: 60,
      );
      expect(detectInsets(scan).top, 0);
      expect(detectInsets(scan, minStillRows: 2).top, 2);
    });

    test('空采样不抛异常', () {
      final scan = BorderScan(
        rows: const <double>[],
        cols: const <double>[],
        width: 0,
        height: 0,
      );
      expect(detectInsets(scan), CropInsets.zero);
    });
  });
}
