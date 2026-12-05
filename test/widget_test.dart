import 'package:brain_games/data/storage.dart';
import 'package:brain_games/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('首頁顯示每日挑戰與四款遊戲', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Storage storage = await Storage.open();

    await tester.pumpWidget(BrainGamesApp(storage: storage));
    await tester.pump();

    expect(find.text('益智離線版'), findsOneWidget);
    expect(find.text('今日家人挑戰'), findsOneWidget);
    expect(find.text('開始挑戰'), findsNWidgets(4));
    expect(find.text('數織'), findsWidgets);
    expect(find.text('踩地雷'), findsWidgets);
    expect(find.text('2048'), findsWidgets);
    expect(find.text('寶石消消樂'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
