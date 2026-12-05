/// 時間與日期的顯示格式（全 App 共用）。
class Formats {
  Formats._();

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// 00:00 或 1:00:00。
  static String duration(int seconds) {
    final total = seconds < 0 ? 0 : seconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final secs = total % 60;
    if (hours > 0) return '$hours:${_two(minutes)}:${_two(secs)}';
    return '${_two(minutes)}:${_two(secs)}';
  }

  /// 2026-12-05（每日挑戰的鍵值）。
  static String dayKey(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)}';

  /// 12月5日。
  static String monthDay(DateTime date) => '${date.month}月${date.day}日';

  /// 2026/12/05 14:30。
  static String dateTime(DateTime date) =>
      '${date.year}/${_two(date.month)}/${_two(date.day)} '
      '${_two(date.hour)}:${_two(date.minute)}';

  /// 2026/12/05。
  static String date(DateTime value) =>
      '${value.year}/${_two(value.month)}/${_two(value.day)}';

  /// 剛剛 / 5 分鐘前 / 昨天 / 2026/12/01。
  static String relative(DateTime value, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(value);
    if (diff.inMinutes < 1) return '剛剛';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分鐘前';
    if (diff.inHours < 24 && current.day == value.day) {
      return '${diff.inHours} 小時前';
    }
    final yesterday = DateTime(current.year, current.month, current.day - 1);
    if (value.year == yesterday.year &&
        value.month == yesterday.month &&
        value.day == yesterday.day) {
      return '昨天';
    }
    if (value.year == current.year) {
      return '${value.month}/${value.day}';
    }
    return date(value);
  }
}
