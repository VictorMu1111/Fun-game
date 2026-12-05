import '../data/models.dart';
import 'game_difficulty.dart';
import 'game2048/difficulty.dart';
import 'match3/difficulty.dart';
import 'minesweeper/difficulty.dart';
import 'nonogram/difficulty.dart';

/// 遊戲 → 難度清單的唯一來源，避免每個頁面各寫一份 if/else。
class GameCatalog {
  GameCatalog._();

  static List<GameDifficulty> difficultiesOf(GameId game) => switch (game) {
    GameId.nonogram => NonogramDifficulty.values,
    GameId.minesweeper => MinesweeperDifficulty.values,
    GameId.game2048 => Game2048Difficulty.values,
    GameId.match3 => Match3Difficulty.values,
  };

  static GameDifficulty? findDifficulty(GameId game, String? id) {
    for (final GameDifficulty difficulty in difficultiesOf(game)) {
      if (difficulty.id == id) return difficulty;
    }
    return null;
  }

  static bool tracksAttempts(GameId game) => game.tracksAttempts;

  static bool hasGallery(GameId game) => game.hasGallery;
}
