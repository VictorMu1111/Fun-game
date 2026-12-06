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

  test('動畫腳本包含交換、整條消除、掉落與逐步分數', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0);
    board[1] = const Match3Gem(0);
    board[2] = const Match3Gem(1);
    board[3] = const Match3Gem(1);
    board[10] = const Match3Gem(0);
    game.loadBoardForTesting(board, jelly: <int>{0});

    final Match3MoveResult result = game.swap(2, 10);
    final Match3Turn? turn = result.turn;
    expect(turn, isNotNull);
    expect(turn!.valid, isTrue);
    expect(turn.first, 2);
    expect(turn.second, 10);
    expect(turn.before[0]?.type, 0);
    expect(turn.afterSwap[0]?.type, 0);
    expect(turn.afterSwap[2]?.type, 0);
    expect(turn.jellyBefore, contains(0));
    expect(turn.steps, isNotEmpty);
    expect(turn.steps.length, result.cascades);

    final Match3TurnStep step = turn.steps.first;
    expect(step.combo, 1);
    expect(step.cleared, containsAll(<int>[0, 1, 2]));
    expect(step.jellyCleared, contains(0));
    expect(step.beforeClear[0]?.type, 0);
    expect(step.afterClear[0], isNull);
    expect(step.falls, isNotEmpty);
    expect(step.falls.where((Match3Fall fall) => fall.isSpawn), isNotEmpty);
    expect(
      step.runs.any(
        (Match3RunSnapshot run) =>
            run.horizontal && run.cells.toSet().containsAll(<int>[0, 1, 2]),
      ),
      isTrue,
    );
    expect(step.scoreAfter, greaterThan(0));
    expect(turn.steps.last.scoreAfter, game.score);
    expect(game.jellyAt(0), isFalse);
  });

  test('四消動畫會保留整條四格連線，三格消失並在獎勵格生成火箭', () {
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

    final Match3Turn turn = game.swap(10, 2).turn!;
    final Match3TurnStep step = turn.steps.first;
    final Match3RunSnapshot run = step.runs.firstWhere(
      (Match3RunSnapshot item) => item.horizontal && item.cells.length == 4,
    );
    expect(run.cells, <int>[0, 1, 2, 3]);
    expect(step.cleared, containsAll(<int>[0, 1, 3]));
    expect(step.cleared, isNot(contains(2)));
    expect(step.createdSpecials[2]?.special, Match3Special.rocketH);
    expect(step.createdSpecials[2]?.type, 2);
  });

  test('五消動畫會保留整條五格連線並在獎勵格生成彩虹', () {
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

    final Match3Turn turn = game.swap(12, 4).turn!;
    final Match3TurnStep step = turn.steps.first;
    final Match3RunSnapshot run = step.runs.firstWhere(
      (Match3RunSnapshot item) => item.horizontal && item.cells.length == 5,
    );
    expect(run.cells, <int>[0, 1, 2, 3, 4]);
    expect(step.cleared, isNot(contains(4)));
    expect(step.createdSpecials[4]?.special, Match3Special.rainbow);
  });

  test('L 形動畫保留兩條三格連線，並在交會格生成炸彈', () {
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

    final Match3Turn turn = game.swap(10, 2).turn!;
    final Match3TurnStep step = turn.steps.first;
    expect(
      step.runs.where((Match3RunSnapshot run) => run.cells.length == 3).length,
      greaterThanOrEqualTo(2),
    );
    expect(step.createdSpecials[0]?.special, Match3Special.bomb);
    expect(step.cleared, isNot(contains(0)));
  });

  test('無效交換也會留下回彈動畫腳本，但不扣步數', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    game.loadBoardForTesting(_baseBoard());
    final int moves = game.movesRemaining;
    final Match3MoveResult result = game.swap(0, 1);
    final Match3Turn turn = result.turn!;
    expect(turn.valid, isFalse);
    expect(turn.steps, isEmpty);
    expect(turn.before[0]?.type, turn.afterSwap[1]?.type);
    expect(turn.before[1]?.type, turn.afterSwap[0]?.type);
    expect(game.board[0]?.type, turn.before[0]?.type);
    expect(game.movesRemaining, moves);
    expect(game.score, 0);
  });

  test('動畫事件不會改變種子結果或存檔格式', () {
    final Match3Game a = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 20261205,
    );
    final Match3Game b = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 20261205,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0);
    board[1] = const Match3Gem(0);
    board[2] = const Match3Gem(1);
    board[10] = const Match3Gem(0);
    a.loadBoardForTesting(board);
    b.loadBoardForTesting(board);

    final Match3MoveResult resultA = a.swap(2, 10);
    final Match3MoveResult resultB = b.swap(2, 10);
    expect(resultA.gained, resultB.gained);
    expect(resultA.cascades, resultB.cascades);
    expect(a.score, b.score);
    expect(a.toJson(), b.toJson());
    expect(a.toJson().containsKey('turn'), isFalse);
  });

  test('特殊寶石交換會產生可播放的爆炸效果事件', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 11,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0, special: Match3Special.rocketH);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(0, 1);
    expect(result.valid, isTrue);
    final Match3TurnStep step = result.turn!.steps.first;
    expect(
      step.blasts.any(
        (Match3Blast blast) => blast.kind == Match3BlastKind.rocketH,
      ),
      isTrue,
    );
    expect(step.falls, isNotEmpty);
  });

  test('特殊火箭會真的消除整條連線，不只播放動畫', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 13,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0, special: Match3Special.rocketH);
    game.loadBoardForTesting(board);

    final Match3Turn turn = game.swap(0, 1).turn!;
    final Match3TurnStep step = turn.steps.first;
    expect(step.cleared, containsAll(<int>[for (var i = 0; i < 8; i++) i]));
    expect(step.blasts.single.kind, Match3BlastKind.rocketH);
    expect(step.blasts.single.origin, 1);
    expect(step.blasts.single.cells.length, 8);
  });

  test('彩虹交換只清除選定顏色，且光束顏色與目標一致', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 14,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(-1, special: Match3Special.rainbow);
    board[20] = const Match3Gem(-1, special: Match3Special.rainbow);
    game.loadBoardForTesting(board);

    final Match3Turn turn = game.swap(0, 1).turn!;
    final Match3TurnStep step = turn.steps.first;
    final Set<int> expected = <int>{
      for (var i = 0; i < 64; i++)
        if (turn.afterSwap[i]?.type == 1 ||
            (turn.afterSwap[i]?.isRainbow ?? false))
          i,
    };
    expect(expected.length, greaterThan(1));
    expect(step.cleared, expected);

    final List<Match3Blast> rainbows = step.blasts
        .where((Match3Blast blast) => blast.kind == Match3BlastKind.rainbow)
        .toList();
    expect(rainbows, hasLength(2));
    for (final Match3Blast blast in rainbows) {
      expect(blast.type, 1);
      expect(blast.cells, expected);
    }
  });

  test('彩虹＋彩虹交換會產生全盤衝擊波事件', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 12,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(-1, special: Match3Special.rainbow);
    board[1] = const Match3Gem(-1, special: Match3Special.rainbow);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(0, 1);
    expect(result.valid, isTrue);
    final Match3TurnStep step = result.turn!.steps.first;
    expect(step.cleared.length, 64);
    expect(
      step.blasts.where(
        (Match3Blast blast) => blast.kind == Match3BlastKind.rainbowRainbow,
      ),
      hasLength(1),
    );
    expect(
      step.blasts.any(
        (Match3Blast blast) => blast.kind == Match3BlastKind.rainbow,
      ),
      isFalse,
    );
    final Match3Blast superBlast = step.blasts.singleWhere(
      (Match3Blast blast) => blast.kind == Match3BlastKind.rainbowRainbow,
    );
    expect(superBlast.cells.length, 64);
  });
}
