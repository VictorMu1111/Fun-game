import '../core/formats.dart';

/// 每日挑戰：用「日期」當亂數種子，家人各自的手機會產生同一道題目。
/// 完全離線，不需要任何伺服器；只要日期相同、App 版本相同即可同題。
class DailyChallenge {
  DailyChallenge._();

  /// 2026-12-05 → 20261205。
  static int seedFor(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

  static String keyFor(DateTime date) => Formats.dayKey(date);

  static DateTime today() => DateTime.now();
}
