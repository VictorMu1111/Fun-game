import 'package:brain_games/engine/match3/difficulty.dart';
import 'package:brain_games/engine/match3/match3_game.dart';
import 'package:brain_games/ui/widgets/match3_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<Match3Gem?> _board() => <Match3Gem?>[
  for (var index = 0; index < 64; index++)
    Match3Gem(((index ~/ 8) + (index % 8)) % 3),
];

void main() {
  testWidgets('三消盤面會播放四消、掉落並在完成後回呼', (WidgetTester tester) async {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 7,
    );
    final List<Match3Gem?> cells = _board();
    cells[0] = const Match3Gem(2);
    cells[1] = const Match3Gem(2);
    cells[2] = const Match3Gem(0);
    cells[3] = const Match3Gem(2);
    cells[10] = const Match3Gem(2);
    game.loadBoardForTesting(cells);
    final Match3Turn turn = game.swap(10, 2).turn!;
    addTearDown(game.dispose);

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: Match3BoardView(
                game: game,
                selectedIndex: null,
                onTapCell: (_) {},
                turn: turn,
                onTurnComplete: () => completed = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(completed, isFalse);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (completed) break;
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('無效交換會回彈，完成後不會留下例外', (WidgetTester tester) async {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    game.loadBoardForTesting(_board());
    final Match3Turn turn = game.swap(0, 1).turn!;
    addTearDown(game.dispose);

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: Match3BoardView(
                game: game,
                selectedIndex: null,
                onTapCell: (_) {},
                turn: turn,
                onTurnComplete: () => completed = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 100));
    expect(completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('特殊寶石的交換爆炸效果可以播放', (WidgetTester tester) async {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 11,
    );
    final List<Match3Gem?> cells = _board();
    cells[0] = const Match3Gem(0, special: Match3Special.rocketH);
    game.loadBoardForTesting(cells);
    final Match3Turn turn = game.swap(0, 1).turn!;
    addTearDown(game.dispose);

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: Match3BoardView(
                game: game,
                selectedIndex: null,
                onTapCell: (_) {},
                turn: turn,
                onTurnComplete: () => completed = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (completed) break;
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('彩虹＋彩虹互換會播放全盤衝擊波並完成', (WidgetTester tester) async {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 12,
    );
    final List<Match3Gem?> cells = _board();
    cells[0] = const Match3Gem(-1, special: Match3Special.rainbow);
    cells[1] = const Match3Gem(-1, special: Match3Special.rainbow);
    game.loadBoardForTesting(cells);
    final Match3Turn turn = game.swap(0, 1).turn!;
    addTearDown(game.dispose);

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: Match3BoardView(
                game: game,
                selectedIndex: null,
                onTapCell: (_) {},
                turn: turn,
                onTurnComplete: () => completed = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (completed) break;
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('困難盤面會顯示岩石與怪獸', (WidgetTester tester) async {
    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.classicFor(Match3Difficulty.classicHard),
      difficultyId: Match3Difficulty.classicHard.id,
      seed: 25,
    );
    addTearDown(game.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: Match3BoardView(
                game: game,
                selectedIndex: null,
                onTapCell: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('🪨'), findsNWidgets(4));
    expect(find.text('👾'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
