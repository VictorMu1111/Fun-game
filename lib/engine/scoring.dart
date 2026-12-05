/// 計分結果明細（數織與踩地雷共用同一套公式）。
class ScoreBreakdown {
  const ScoreBreakdown({
    required this.base,
    required this.timeBonus,
    required this.assistPenalty,
    required this.mistakePenalty,
    required this.total,
  });

  final int base;
  final int timeBonus;
  final int assistPenalty;
  final int mistakePenalty;
  final int total;

  @override
  String toString() =>
      'ScoreBreakdown(base: $base, timeBonus: $timeBonus, '
      'assistPenalty: $assistPenalty, mistakePenalty: $mistakePenalty, '
      'total: $total)';
}

/// 計分公式：基礎分（依難度）＋ 時間獎勵 － 提示扣分 － 錯誤扣分，最低 10 分。
class Scoring {
  Scoring._();

  static const int minScore = 10;
  static const int assistPenalty = 50;
  static const int mistakePenalty = 20;

  static ScoreBreakdown compute({
    required int base,
    required int targetSeconds,
    required int seconds,
    int assists = 0,
    int mistakes = 0,
    int assistCost = assistPenalty,
    int mistakeCost = mistakePenalty,
  }) {
    final target = targetSeconds <= 0 ? 1 : targetSeconds;
    final ratio = ((target - seconds) / target).clamp(0.0, 1.0);
    final timeBonus = (base * 0.5 * ratio).round();
    final hintCost = assists * assistCost;
    final errorCost = mistakes * mistakeCost;

    var total = base + timeBonus - hintCost - errorCost;
    if (total < minScore) total = minScore;

    return ScoreBreakdown(
      base: base,
      timeBonus: timeBonus,
      assistPenalty: hintCost,
      mistakePenalty: errorCost,
      total: total,
    );
  }
}
