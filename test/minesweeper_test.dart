import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_game.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('不用猜驗證：1×5 單雷可以純邏輯解完', () {
    final List<bool> mines = List<bool>.filled(5, false);
    mines[0] = true;
    expect(
      MinesweeperSolver.isNoGuessSolvable(
        mines: mines,
        rows: 1,
        cols: 5,
        start: 4,
      ),
      isTrue,
    );
  });

  test('不用猜驗證：3×3 角落雙雷需要猜', () {
    final List<bool> mines = List<bool>.filled(9, false);
    mines[0] = true;
    mines[8] = true;
    expect(
      MinesweeperSolver.isNoGuessSolvable(
        mines: mines,
        rows: 3,
        cols: 3,
        start: 4,
      ),
      isFalse,
    );
  });

  test('同一個 seed 產生完全相同的地雷盤（每日挑戰）', () {
    final a = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.intermediate,
      seed: 20261205,
    );
    final b = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.intermediate,
      seed: 20261205,
    );
    expect(a.minesBits, b.minesBits);
    expect(a.safeIndex, b.safeIndex);
    expect(a.attempts, b.attempts);
    expect(a.noGuess, b.noGuess);
  });

  test('生成的棋盤：地雷數正確、開局安全區無雷、預設不用猜', () {
    for (final MinesweeperDifficulty difficulty
        in MinesweeperDifficulty.values) {
      final board = MinesweeperGenerator.generate(
        difficulty: difficulty,
        seed: 1,
      );
      expect(board.mines.where((bool mine) => mine).length,
          difficulty.mines);
      final Set<int> safeZone = <int>{
        board.safeIndex,
        ...board.neighborsOf(board.safeIndex),
      };
      for (final int index in safeZone) {
        expect(board.mines[index], isFalse,
            reason: '${difficulty.id} 開局格 $index 不應有雷');
      }
      expect(board.noGuess, isTrue, reason: difficulty.id);
      expect(board.attempts, greaterThanOrEqualTo(1));

      final counts = MinesweeperSolver.mineCounts(
        board.mines,
        board.rows,
        board.cols,
      );
      expect(board.counts, counts);
    }
  });

  test('遊戲：開局自動翻開中央、插旗、全開即勝利', () {
    final board = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.beginner,
      seed: 2,
    );
    final game = MinesweeperGame(board: board);
    expect(game.isRevealed(board.safeIndex), isTrue);
    expect(game.elapsed, 0);
    expect(game.started, isTrue);

    final int hidden = List<int>.generate(board.cells, (int i) => i)
        .firstWhere((int i) => !game.isRevealed(i));
    game.toggleFlag(hidden);
    expect(game.flagsUsed, 1);
    game.toggleFlag(hidden);
    expect(game.flagsUsed, 0);

    for (var i = 0; i < board.cells; i++) {
      if (!board.mines[i]) game.revealAt(i);
    }
    expect(game.won, isTrue);
    expect(game.completed, isTrue);
    expect(game.score, isNotNull);
    expect(game.score!.total, greaterThanOrEqualTo(10));
  });

  test('遊戲：踩到地雷即失敗，所有地雷會顯示', () {
    final board = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.beginner,
      seed: 3,
    );
    final game = MinesweeperGame(board: board);
    final int mine = List<int>.generate(board.cells, (int i) => i)
        .firstWhere((int i) => board.mines[i]);
    game.revealAt(mine);
    expect(game.lost, isTrue);
    expect(game.won, isFalse);
    expect(game.score, isNull);
    for (var i = 0; i < board.cells; i++) {
      if (board.mines[i]) expect(game.isRevealed(i), isTrue);
    }
  });

  test('遊戲存檔與讀檔可以接續', () {
    final board = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.beginner,
      seed: 4,
    );
    final game = MinesweeperGame(board: board);
    final int hidden = List<int>.generate(board.cells, (int i) => i)
        .firstWhere((int i) => !game.isRevealed(i));
    game.toggleFlag(hidden);
    game.tick();
    game.tick();

    final restored = MinesweeperGame.fromJson(game.toJson());
    expect(restored.elapsed, 2);
    expect(restored.flagsUsed, 1);
    expect(restored.isFlagged(hidden), isTrue);
    expect(restored.revealedSafeCount, game.revealedSafeCount);
    expect(restored.board.minesBits, game.board.minesBits);
  });
}
