/// 可序列化的簡單隨機數產生器（LCG）。
///
/// 每日挑戰與存檔續玩都需要「同一顆種子 → 同一串結果」，
/// 所以不使用無法保存狀態的 `dart:math` Random。
class SeededRandom {
  SeededRandom(int seed) : _state = _normalize(seed);

  SeededRandom.fromState(int state) : _state = _normalize(state);

  int _state;

  int get state => _state;

  static int _normalize(int seed) {
    final int value = seed & 0xFFFFFFFF;
    return value == 0 ? 0x9E3779B9 : value;
  }

  /// 回傳 0 到 max-1 的整數。
  int nextInt(int max) {
    if (max <= 1) return 0;
    _state = (_state * 1664525 + 1013904223) & 0xFFFFFFFF;
    return (_state >> 8) % max;
  }

  /// 回傳 0.0 到 1.0 之間的小數。
  double nextDouble() => nextInt(1 << 30) / (1 << 30);
}
