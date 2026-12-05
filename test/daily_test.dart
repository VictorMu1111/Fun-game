import 'package:brain_games/engine/daily.dart';
import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';
import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('日期轉成每日挑戰種子與鍵值', () {
    final DateTime date = DateTime(2026, 12, 5);
    expect(DailyChallenge.seedFor(date), 20261205);
    expect(DailyChallenge.keyFor(date), '2026-12-05');
  });

  test('家人同一天會拿到同一道數織與同一盤地雷', () {
    final DateTime date = DateTime(2026, 12, 5);
    final int seed = DailyChallenge.seedFor(date);
    final String key = DailyChallenge.keyFor(date);

    final firstNonogram = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.daily,
      seed: seed,
      dailyKey: key,
    );
    final secondNonogram = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.daily,
      seed: seed,
      dailyKey: key,
    );
    expect(firstNonogram.solution, secondNonogram.solution);
    expect(firstNonogram.clues.rows, secondNonogram.clues.rows);
    expect(firstNonogram.clues.cols, secondNonogram.clues.cols);

    final firstBoard = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.daily,
      seed: seed,
      dailyKey: key,
    );
    final secondBoard = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.daily,
      seed: seed,
      dailyKey: key,
    );
    expect(firstBoard.minesBits, secondBoard.minesBits);
    expect(firstBoard.safeIndex, secondBoard.safeIndex);
    expect(firstBoard.dailyKey, '2026-12-05');
  });
}
