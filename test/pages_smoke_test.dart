import 'package:brain_games/core/theme.dart';
import 'package:brain_games/data/models.dart';
import 'package:brain_games/data/storage.dart';
import 'package:brain_games/engine/minesweeper/difficulty.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_game.dart';
import 'package:brain_games/engine/minesweeper/minesweeper_generator.dart';
import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_game.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:brain_games/ui/game_hub_page.dart';
import 'package:brain_games/ui/minesweeper_page.dart';
import 'package:brain_games/ui/nonogram_page.dart';
import 'package:brain_games/ui/records_page.dart';
import 'package:brain_games/ui/rules_page.dart';
import 'package:brain_games/ui/settings_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('遊戲頁、大廳、紀錄與設定在手機尺寸可正常渲染',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.beginner,
      seed: 11,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: NonogramPage(
          storage: storage,
          game: NonogramGame(puzzle: generated),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('填色'), findsOneWidget);
    expect(find.text('打叉'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    final board = MinesweeperGenerator.generate(
      difficulty: MinesweeperDifficulty.beginner,
      seed: 12,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MinesweeperPage(
          storage: storage,
          game: MinesweeperGame(board: board),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('插旗模式'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: GameHubPage(storage: storage, gameId: GameId.nonogram),
      ),
    );
    await tester.pump();
    expect(find.text('選擇難度'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: RecordsPage(storage: storage, gameId: GameId.minesweeper),
      ),
    );
    await tester.pump();
    expect(find.text('勝率'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SettingsPage(
          storage: storage,
          onThemeModeChanged: (ThemeMode mode) async {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('主題'), findsOneWidget);
    expect(find.text('新增家人'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const RulesPage(gameId: GameId.nonogram),
      ),
    );
    await tester.pump();
    expect(find.text('🧩 怎麼玩數織'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
