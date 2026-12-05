import 'package:brain_games/engine/match3/difficulty.dart';
import 'package:brain_games/engine/match3/match3_game.dart';
import 'package:flutter_test/flutter_test.dart';

List<Match3Gem?> _baseBoard() => <Match3Gem?>[
  for (var index = 0; index < 64; index++)
    Match3Gem(((index ~/ 8) + (index % 8)) % 3),
];

void main() {
  test('同一個種子會產生相同盤面，且開局沒有現成三連', () {
    final Match3Level level = Match3Campaign.level(1);
    final Match3Game a = Match3Game.newGame(
      level: level,
      difficultyId: 'campaign',
      seed: 20261205,
    );
    final Match3Game b = Match3Game.newGame(
      level: level,
      difficultyId: 'campaign',
      seed: 20261205,
    );
    expect(
      a.board.map((Match3Gem? gem) => gem?.type).toList(),
      b.board.map((Match3Gem? gem) => gem?.type).toList(),
    );
    expect(a.findMatches(), isEmpty);
    expect(a.hasPossibleMove, isTrue);
    expect(a.movesRemaining, level.moves);
  });

  test('無效交換會換回來，也不扣步數', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    game.loadBoardForTesting(_baseBoard());
    final int moves = game.movesRemaining;
    final Match3MoveResult result = game.swap(0, 1);
    expect(result.valid, isFalse);
    expect(game.movesRemaining, moves);
    expect(game.score, 0);
  });

  test('三連消除、扣一步、清掉果凍並得分', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0);
    board[1] = const Match3Gem(0);
    board[2] = const Match3Gem(1);
    board[10] = const Match3Gem(0);
    game.loadBoardForTesting(board, jelly: <int>{0});

    final Match3MoveResult result = game.swap(2, 10);
    expect(result.valid, isTrue);
    expect(result.cascades, greaterThanOrEqualTo(1));
    expect(result.gained, greaterThan(0));
    expect(game.movesRemaining, game.level.moves - 1);
    expect(game.score, greaterThan(0));
    expect(game.jellyAt(0), isFalse);
  });

  test('四顆直線會生成火箭', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 7,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(2);
    board[1] = const Match3Gem(2);
    board[2] = const Match3Gem(0);
    board[3] = const Match3Gem(2);
    board[10] = const Match3Gem(2);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(10, 2);
    expect(result.valid, isTrue);
    expect(game.createdSpecials.contains(Match3Special.rocketH), isTrue);
  });

  test('五顆直線會生成彩虹寶石', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 8,
    );
    final List<Match3Gem?> board = _baseBoard();
    for (var i = 0; i < 4; i++) {
      board[i] = const Match3Gem(3);
    }
    board[4] = const Match3Gem(0);
    board[12] = const Match3Gem(3);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(12, 4);
    expect(result.valid, isTrue);
    expect(game.createdSpecials.contains(Match3Special.rainbow), isTrue);
  });

  test('L 形消除會生成炸彈', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 9,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(4);
    board[1] = const Match3Gem(4);
    board[2] = const Match3Gem(0);
    board[8] = const Match3Gem(4);
    board[16] = const Match3Gem(4);
    board[10] = const Match3Gem(4);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(10, 2);
    expect(result.valid, isTrue);
    expect(game.createdSpecials.contains(Match3Special.bomb), isTrue);
  });

  test('存檔可以完整還原', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(4),
      difficultyId: 'campaign',
      seed: 123,
    );
    game.swap(0, 1);
    final Match3Game restored = Match3Game.fromJson(game.toJson());
    expect(restored.level.number, 4);
    expect(restored.level.collectType, game.level.collectType);
    expect(restored.score, game.score);
    expect(restored.movesRemaining, game.movesRemaining);
    expect(restored.jellyRemaining, game.jellyRemaining);
    expect(
      restored.board.map((Match3Gem? gem) => gem?.type).toList(),
      game.board.map((Match3Gem? gem) => gem?.type).toList(),
    );
  });
}
