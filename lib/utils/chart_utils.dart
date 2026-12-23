// lib/src/core/chart_utils.dart
class ChartUtils {
  ChartUtils._();

  /// Format Y-axis label dynamically based on max value.
  /// Shows plain numbers, k (thousands), or L (lakhs).
  static String yLabel(double value, double maxVal) {
    if (value == 0) return '0';
    if (maxVal >= 100000) {
      final v = value / 100000;
      return '${v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1)}L';
    } else if (maxVal >= 1000) {
      final v = value / 1000;
      return '${v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1)}k';
    } else {
      return value.toStringAsFixed(0);
    }
  }

  /// Round up to a nice number with 25% headroom for chart top padding.
  static double niceMax(double rawMax) {
    if (rawMax <= 0) return 1000;
    final padded = rawMax * 1.25;
    if (padded <= 100) return (_ceil(padded, 10)).toDouble();
    if (padded <= 1000) return (_ceil(padded, 100)).toDouble();
    if (padded <= 10000) return (_ceil(padded, 1000)).toDouble();
    if (padded <= 100000) return (_ceil(padded, 10000)).toDouble();
    if (padded <= 1000000) return (_ceil(padded, 100000)).toDouble();
    return (_ceil(padded, 1000000)).toDouble();
  }

  static int _ceil(double value, int step) => ((value / step).ceil()) * step;

  /// Interval between Y grid lines (5 steps).
  static double niceStep(double maxY) => maxY / 5;

  /// Reserved width for Y-axis labels — adapts to number length.
  static double reservedSize(double maxVal) {
    if (maxVal >= 1000000) return 54;
    if (maxVal >= 100000) return 44;
    if (maxVal >= 10000) return 38;
    return 34;
  }
}
