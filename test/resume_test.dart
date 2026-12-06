import 'package:brain_games/core/theme.dart';
import 'package:brain_games/data/models.dart';
import 'package:brain_games/data/storage.dart';
import 'package:brain_games/engine/game2048/difficulty.dart';
import 'package:brain_games/engine/game2048/game2048_game.dart';
import 'package:brain_games/engine/match3/difficulty.dart';
import 'package:brain_games/engine/match3/match3_game.dart';
import 'package:brain_games/ui/game2048_page.dart';
import 'package:brain_games/ui/game_hub_page.dart';
import 'package:brain_games/ui/match3_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _openSavedGame(
  WidgetTester tester,
  Storage storage,
  GameId gameId,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: GameHubPage(storage: storage, gameId: gameId),
    ),
  );
  await tester.pump();
  expect(find.text('繼續上一局'), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, '繼續'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('從大廳續玩 2048 不會停在暫停遮罩', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();
    final Game2048Game savedGame = Game2048Game.newGame(
      difficulty: Game2048Difficulty.classic,
      seed: 42,
    );
    savedGame.move(MoveDirection.left);
    savedGame.togglePause();
    await storage.saveGame(GameId.game2048, savedGame.toJson());
    final int savedMoves = savedGame.moves;

    await _openSavedGame(tester, storage, GameId.game2048);

    final Game2048Page page = tester.widget<Game2048Page>(
      find.byType(Game2048Page),
    );
    expect(page.game.paused, isFalse);
    expect(find.text('已暫停'), findsNothing);

    await tester.tap(find.byTooltip('往左'));
    await tester.pump();
    expect(page.game.moves, greaterThan(savedMoves));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('從大廳續玩三消不會停在暫停遮罩，暫停按鈕可正常開關', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();
    final Match3Game savedGame = Match3Game.newGame(
      level: Match3Campaign.level(1),
      difficultyId: 'campaign',
      seed: 43,
    );
    savedGame.togglePause();
    await storage.saveGame(GameId.match3, savedGame.toJson());

    await _openSavedGame(tester, storage, GameId.match3);

    final Match3Page page = tester.widget<Match3Page>(find.byType(Match3Page));
    expect(page.game.paused, isFalse);
    expect(find.text('已暫停'), findsNothing);

    await tester.tap(find.byTooltip('暫停'));
    await tester.pump();
    expect(page.game.paused, isTrue);
    expect(find.text('已暫停'), findsWidgets);

    await tester.tap(find.byTooltip('繼續'));
    await tester.pump();
    expect(page.game.paused, isFalse);
    expect(find.text('已暫停'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
