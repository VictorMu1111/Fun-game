import 'package:brain_games/engine/scoring.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('計分公式：基礎分＋時間獎勵－提示－錯誤', () {
    final ScoreBreakdown score = Scoring.compute(
      base: 200,
      targetSeconds: 300,
      seconds: 150,
      assists: 1,
      mistakes: 2,
    );
    expect(score.base, 200);
    expect(score.timeBonus, 50);
    expect(score.assistPenalty, 50);
    expect(score.mistakePenalty, 40);
    expect(score.total, 160);
  });

  test('時間獎勵最多為基礎分的一半', () {
    final ScoreBreakdown score = Scoring.compute(
      base: 200,
      targetSeconds: 300,
      seconds: 0,
    );
    expect(score.timeBonus, 100);
    expect(score.total, 300);
  });

  test('超過目標時間沒有時間獎勵', () {
    final ScoreBreakdown score = Scoring.compute(
      base: 350,
      targetSeconds: 600,
      seconds: 900,
    );
    expect(score.timeBonus, 0);
    expect(score.total, 350);
  });

  test('扣分再多也不會低於 10 分', () {
    final ScoreBreakdown score = Scoring.compute(
      base: 100,
      targetSeconds: 120,
      seconds: 500,
      assists: 3,
      mistakes: 20,
    );
    expect(score.total, Scoring.minScore);
  });
}
