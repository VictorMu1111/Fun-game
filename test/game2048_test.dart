import 'package:brain_games/engine/game2048/difficulty.dart';
import 'package:brain_games/engine/game2048/game2048_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('新局有兩個方塊，且同一個種子會產生相同盤面', () {
    final Game2048Game a = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 20261205,
    );
    final Game2048Game b = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 20261205,
    );
    expect(a.emptyCount, a.size * a.size - 2);
    expect(a.cells, b.cells);
  });

  test('向左合併：相同數字合併一次、分數正確', () {
    final Game2048Game game = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 1,
    );
    game.loadBoardForTesting(<int>[
      2,
      2,
      4,
      4,
      8,
      8,
      8,
      8,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    final Game2048MoveResult result = game.move(MoveDirection.left);
    expect(result.moved, isTrue);
    expect(result.gained, 12 + 32);
    expect(game.cellAt(0), 4);
    expect(game.cellAt(1), 8);
    expect(game.cellAt(4), 16);
    expect(game.cellAt(5), 16);
  });

  test('每個方塊一次移動只能合併一次', () {
    final Game2048Game game = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 1,
    );
    game.loadBoardForTesting(<int>[
      2,
      2,
      2,
      2,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    game.move(MoveDirection.left);
    expect(game.cellAt(0), 4);
    expect(game.cellAt(1), 4);
    expect(game.cells.where((int value) => value == 8), isEmpty);
  });

  test('無效移動不生成方塊、不增加步數', () {
    final Game2048Game game = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 1,
    );
    game.loadBoardForTesting(<int>[
      2,
      4,
      8,
      16,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    final int beforeEmpty = game.emptyCount;
    final Game2048MoveResult result = game.move(MoveDirection.left);
    expect(result.moved, isFalse);
    expect(game.moves, 0);
    expect(game.emptyCount, beforeEmpty);
  });

  test('合出目標方塊即過關', () {
    final Game2048Game game = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 1,
    );
    game.loadBoardForTesting(<int>[
      1024,
      1024,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    final Game2048MoveResult result = game.move(MoveDirection.left);
    expect(result.won, isTrue);
    expect(game.won, isTrue);
    expect(game.completed, isTrue);
    expect(game.bestTile, 2048);

    game.continueAfterWin();
    expect(game.won, isTrue);
    expect(game.completed, isFalse);
    expect(game.continuedAfterWin, isTrue);
  });

  test('存檔可以完整還原', () {
    final Game2048Game game = Game2048Game.newGame(
      difficulty: Game2048Difficulty.expert,
      seed: 99,
      dailyKey: '2026-12-05',
    );
    game.move(MoveDirection.left);
    final Game2048Game restored = Game2048Game.fromJson(game.toJson());
    expect(restored.difficulty, Game2048Difficulty.expert);
    expect(restored.cells, game.cells);
    expect(restored.score, game.score);
    expect(restored.moves, game.moves);
    expect(restored.dailyKey, '2026-12-05');
  });
}
