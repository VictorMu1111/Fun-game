import 'dart:math' as math;

import 'package:brain_games/core/theme.dart';
import 'package:brain_games/data/storage.dart';
import 'package:brain_games/engine/match3/difficulty.dart';
import 'package:brain_games/engine/match3/match3_game.dart';
import 'package:brain_games/ui/match3_page.dart';
import 'package:brain_games/ui/widgets/match3_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Match3Gem?> _board() => <Match3Gem?>[
  for (var index = 0; index < 64; index++)
    Match3Gem(((index ~/ 8) + (index % 8)) % 3),
];

void main() {
  testWidgets('三消頁面會在交換後先播放動畫，再交還輸入', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Match3Game game = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 5,
    );
    final List<Match3Gem?> cells = _board();
    cells[0] = const Match3Gem(0);
    cells[1] = const Match3Gem(0);
    cells[2] = const Match3Gem(1);
    cells[3] = const Match3Gem(1);
    cells[10] = const Match3Gem(0);
    game.loadBoardForTesting(cells);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Match3Page(storage: storage, game: game),
      ),
    );
    await tester.pump();

    final Rect rect = tester.getRect(find.byType(Match3BoardView));
    final double side = math.min(rect.width, rect.height);
    final Offset boardTopLeft = rect.center - Offset(side / 2, side / 2);
    final double cell = (side - 10) / Match3Game.size;
    Offset center(int index) =>
        boardTopLeft +
        Offset(
          5 + (index % Match3Game.size + 0.5) * cell,
          5 + (index ~/ Match3Game.size + 0.5) * cell,
        );

    await tester.tapAt(center(2));
    await tester.pump();
    await tester.tapAt(center(10));
    await tester.pump();

    Match3BoardView view = tester.widget(find.byType(Match3BoardView));
    expect(view.turn, isNotNull);
    expect(game.movesRemaining, game.level.moves - 1);

    await tester.pump(const Duration(seconds: 2));
    for (var i = 0; i < 30; i++) {
      view = tester.widget(find.byType(Match3BoardView));
      if (view.turn == null) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    view = tester.widget(find.byType(Match3BoardView));
    expect(view.turn, isNull);
    expect(game.score, greaterThan(0));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('最後一步過關時，結果對話框會等動畫播完才出現', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final Match3Game game = Match3Game.newGame(
      level: const Match3Level(
        number: 99,
        name: '動畫測試',
        moves: 1,
        targetScore: 1,
      ),
      difficultyId: 'campaign',
      seed: 5,
    );
    final List<Match3Gem?> cells = _board();
    cells[0] = const Match3Gem(0);
    cells[1] = const Match3Gem(0);
    cells[2] = const Match3Gem(1);
    cells[3] = const Match3Gem(1);
    cells[10] = const Match3Gem(0);
    game.loadBoardForTesting(cells);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Match3Page(storage: storage, game: game),
      ),
    );
    await tester.pump();

    final Rect rect = tester.getRect(find.byType(Match3BoardView));
    final double side = math.min(rect.width, rect.height);
    final Offset boardTopLeft = rect.center - Offset(side / 2, side / 2);
    final double cell = (side - 10) / Match3Game.size;
    Offset center(int index) =>
        boardTopLeft +
        Offset(
          5 + (index % Match3Game.size + 0.5) * cell,
          5 + (index ~/ Match3Game.size + 0.5) * cell,
        );

    await tester.tapAt(center(2));
    await tester.pump();
    await tester.tapAt(center(10));
    await tester.pump();

    expect(find.text('過關！'), findsNothing);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('過關！').evaluate().isNotEmpty) break;
    }
    await tester.pump();
    expect(find.text('過關！'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
