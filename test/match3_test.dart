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

  test('既有火箭被湊進四消時仍會觸發整條消除', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 21,
    );
    final List<Match3Gem?> board = _baseBoard();
    // 火箭在 (0,1)，先選火箭再和 (1,1) 的普通寶石交換。
    // 交換後火箭落在 (1,1)，並和右側三顆同色形成四消；舊版會把獎勵
    // 蓋在火箭上，導致整條效果沒有觸發。
    board[1] = const Match3Gem(2, special: Match3Special.rocketH);
    board[8] = const Match3Gem(2);
    board[9] = const Match3Gem(0);
    board[10] = const Match3Gem(2);
    board[11] = const Match3Gem(2);
    board[12] = const Match3Gem(0);
    game.loadBoardForTesting(board);

    final Match3MoveResult result = game.swap(1, 9);
    expect(result.valid, isTrue);
    final Match3TurnStep step = result.turn!.steps.first;
    final Match3Blast rocket = step.blasts.singleWhere(
      (Match3Blast blast) =>
          blast.kind == Match3BlastKind.rocketH && blast.origin == 9,
    );
    expect(rocket.cells, containsAll(<int>[8, 9, 10, 11, 12, 13, 14, 15]));
    expect(step.cleared, containsAll(<int>[8, 9, 11, 12, 13, 14, 15]));
    expect(step.cleared, isNot(contains(10)));
    expect(step.createdSpecials[10]?.special, Match3Special.rocketH);
  });

  test('怪獸在旁邊消除三顆寶石後會被擊倒並獲得額外分數', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 22,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0);
    board[1] = const Match3Gem(0);
    board[2] = const Match3Gem(1);
    board[3] = const Match3Gem(2);
    board[10] = const Match3Gem(0);
    board[9] = null;
    game.loadBoardForTesting(
      board,
      monsters: const <Match3Monster>[
        Match3Monster(index: 9, maxHits: 3, hitsRemaining: 3, bonus: 250),
      ],
    );

    final Match3MoveResult result = game.swap(2, 10);
    expect(result.valid, isTrue);
    expect(result.gained, greaterThanOrEqualTo(250));
    expect(game.monstersRemaining, 0);
    expect(game.monstersDefeated, 1);
    expect(game.monsterBonus, 250);
    expect(game.monsterAt(9), isNull);
    final Match3TurnStep step = result.turn!.steps.first;
    expect(step.monsterHits[9], 3);
    expect(step.monstersDefeated, contains(9));
    expect(step.monsterBonus, 250);
    expect(step.monstersAfter.containsKey(9), isFalse);
  });

  test('五擊怪獸會跨回合累積傷害，第二次命中才擊倒', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 23,
    );
    final List<Match3Gem?> first = _baseBoard();
    first[0] = const Match3Gem(0);
    first[1] = const Match3Gem(0);
    first[2] = const Match3Gem(1);
    first[3] = const Match3Gem(2);
    first[10] = const Match3Gem(0);
    first[9] = null;
    game.loadBoardForTesting(
      first,
      monsters: const <Match3Monster>[
        Match3Monster(index: 9, maxHits: 5, hitsRemaining: 5, bonus: 400),
      ],
    );

    final Match3MoveResult firstMove = game.swap(2, 10);
    expect(firstMove.valid, isTrue);
    expect(game.monstersRemaining, 1);
    expect(game.monsterAt(9)?.hitsRemaining, 2);
    expect(game.monsterBonus, 0);

    final List<Match3Gem?> second = _baseBoard();
    second[0] = const Match3Gem(0);
    second[1] = const Match3Gem(0);
    second[2] = const Match3Gem(1);
    second[3] = const Match3Gem(2);
    second[10] = const Match3Gem(0);
    second[9] = null;
    game.loadBoardForTesting(second);

    final Match3MoveResult secondMove = game.swap(2, 10);
    expect(secondMove.valid, isTrue);
    expect(game.monstersRemaining, 0);
    expect(game.monstersDefeated, 1);
    expect(game.monsterBonus, 400);
    expect(secondMove.gained, greaterThanOrEqualTo(400));
  });

  test('岩石不會被消除或掉落覆蓋', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 24,
    );
    final List<Match3Gem?> board = _baseBoard();
    board[0] = const Match3Gem(0);
    board[1] = const Match3Gem(0);
    board[2] = const Match3Gem(1);
    board[3] = const Match3Gem(2);
    board[10] = const Match3Gem(0);
    game.loadBoardForTesting(board, rocks: <int>{9});

    expect(game.gemAt(9), isNull);
    expect(game.isRockAt(9), isTrue);
    expect(game.isBlocked(9), isTrue);
    final int moves = game.movesRemaining;
    final Match3MoveResult blockedSwap = game.swap(9, 10);
    expect(blockedSwap.valid, isFalse);
    expect(game.movesRemaining, moves);

    final Match3MoveResult result = game.swap(2, 10);
    expect(result.valid, isTrue);
    expect(game.gemAt(9), isNull);
    expect(game.isRockAt(9), isTrue);
  });

  test('困難模式會生成岩石與怪獸，且存檔可還原', () {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.classicFor(Match3Difficulty.classicHard),
      difficultyId: Match3Difficulty.classicHard.id,
      seed: 25,
    );
    expect(game.rocks, hasLength(4));
    expect(game.monsters, hasLength(2));
    for (final int index in game.rocks) {
      expect(game.isBlocked(index), isTrue);
      expect(game.gemAt(index), isNull);
    }
    for (final Match3Monster monster in game.monsters) {
      expect(monster.maxHits, 3);
      expect(game.isBlocked(monster.index), isTrue);
      expect(game.gemAt(monster.index), isNull);
    }

    final Match3Game restored = Match3Game.fromJson(game.toJson());
    expect(restored.rocks, game.rocks);
    expect(
      restored.monsters
          .map((Match3Monster monster) => monster.toJson())
          .toList(),
      game.monsters.map((Match3Monster monster) => monster.toJson()).toList(),
    );
  });
}
