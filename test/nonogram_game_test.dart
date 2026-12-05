import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_game.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('提示會修正錯誤並累計次數', () {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.beginner,
      seed: 42,
    );
    final game = NonogramGame(puzzle: generated);
    final int emptyIndex =
        generated.solution.indexWhere((bool filled) => !filled);
    expect(emptyIndex, greaterThanOrEqualTo(0));

    game.paint(emptyIndex, cross: false);
    expect(game.check(), 1);
    expect(game.mistakes, 1);

    game.useHint();
    expect(game.hintsUsed, 1);
    expect(game.valueAt(emptyIndex), 2);
    expect(game.isWrong(emptyIndex), isFalse);
  });

  test('完成盤面後計分，且不再接受操作', () {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.beginner,
      seed: 7,
    );
    final game = NonogramGame(puzzle: generated);
    for (var i = 0; i < game.cells; i++) {
      if (generated.solution[i]) game.paint(i, cross: false);
    }
    expect(game.completed, isTrue);
    expect(game.score, isNotNull);
    expect(game.score!.total, greaterThanOrEqualTo(10));

    final int before = game.filledCount;
    game.paint(0, cross: true);
    expect(game.filledCount, before);
  });

  test('復原／重做', () {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.beginner,
      seed: 8,
    );
    final game = NonogramGame(puzzle: generated);
    game.paint(0, cross: false);
    expect(game.valueAt(0), 1);
    game.undo();
    expect(game.valueAt(0), 0);
    game.redo();
    expect(game.valueAt(0), 1);
  });

  test('存檔與讀檔可以接續進度', () {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.beginner,
      seed: 9,
    );
    final game = NonogramGame(puzzle: generated);
    game.paint(0, cross: false);
    game.paint(1, cross: true);
    game.tick();
    game.useHint();

    final restored = NonogramGame.fromJson(game.toJson());
    expect(restored.size, game.size);
    expect(restored.elapsed, 1);
    expect(restored.hintsUsed, 1);
    expect(restored.valueAt(0), game.valueAt(0));
    expect(restored.valueAt(1), game.valueAt(1));
    expect(restored.puzzle.solution, generated.solution);
    expect(restored.dailyKey, isNull);
  });
}
