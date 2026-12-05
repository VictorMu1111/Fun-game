import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_game.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';
import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_game.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:brain_games/ui/widgets/minesweeper_board.dart';
import 'package:brain_games/ui/widgets/nonogram_board.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: <Widget>[
          Expanded(child: child),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('數織盤面在手機與折疊機尺寸都不溢出', (WidgetTester tester) async {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.hard,
      seed: 1,
    );
    final game = NonogramGame(puzzle: generated);

    for (final Size size in <Size>[
      const Size(360, 640),
      const Size(700, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _harness(
          NonogramBoard(
            game: game,
            onTapCell: (_) {},
            onDragCell: (_) {},
            onLongPressCell: (_) {},
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'size=$size');
      expect(find.byType(NonogramBoard), findsOneWidget);
    }
  });

  testWidgets('踩地雷盤面（高級 30 欄）在手機尺寸也不溢出',
      (WidgetTester tester) async {
    final board = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.expert,
      seed: 5,
    );
    final game = MinesweeperGame(board: board);

    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _harness(
        MinesweeperBoardView(
          game: game,
          onTapCell: (_) {},
          onLongPressCell: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(MinesweeperBoardView), findsOneWidget);
  });
}
