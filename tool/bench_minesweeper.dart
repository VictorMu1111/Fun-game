// ignore_for_file: avoid_print

import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';

void main() {
  for (final difficulty in MinesweeperDifficulty.values) {
    for (var seed = 1; seed <= 3; seed++) {
      final stopwatch = Stopwatch()..start();
      final board = MinesweeperGenerator.generate(
        difficulty: difficulty,
        seed: seed,
      );
      stopwatch.stop();
      print(
        '${difficulty.id} seed=$seed '
        'time=${stopwatch.elapsedMilliseconds}ms '
        'attempts=${board.attempts} '
        'noGuess=${board.noGuess}',
      );
    }
  }
}
