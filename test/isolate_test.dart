import 'dart:isolate';

import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';
import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Isolate 產生的數織題目可以傳回主隔離並還原', () async {
    final Map<String, dynamic> data = await Isolate.run(
      () => NonogramGenerator.generateJson(
        difficultyId: 'easy',
        seed: 20261205,
        dailyKey: '2026-12-05',
      ),
    );
    final generated = GeneratedNonogram.fromJson(data);
    expect(generated.size, NonogramDifficulty.easy.size);
    expect(generated.dailyKey, '2026-12-05');
    expect(generated.solutions, 1);
    expect(generated.solution.length, generated.size * generated.size);
  });

  test('Isolate 產生的地雷盤可以傳回主隔離並還原', () async {
    final Map<String, dynamic> data = await Isolate.run(
      () => MinesweeperGenerator.generateJson(
        difficultyId: 'beginner',
        seed: 20261205,
        dailyKey: '2026-12-05',
      ),
    );
    final board = MinesweeperBoard.fromJson(data);
    expect(board.difficulty, MinesweeperDifficulty.beginner);
    expect(board.dailyKey, '2026-12-05');
    expect(board.mines.length, board.cells);
    expect(board.mines.where((bool mine) => mine).length,
        board.mineCount);
    expect(board.counts.length, board.cells);
  });
}
