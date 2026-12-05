import 'package:brain_games/data/models.dart';
import 'package:brain_games/data/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('首次開啟會建立預設玩家「我」', () async {
    final Storage storage = await Storage.open();
    expect(storage.profiles().length, 1);
    expect(storage.activeProfile.name, '我');
    expect(storage.activeProfile.colorIndex, 0);
    expect(storage.hasSavedGame(GameId.nonogram), isFalse);
    expect(storage.records(), isEmpty);
  });

  test('紀錄排序：分數高者先，同分時間短者先', () async {
    final Storage storage = await Storage.open();
    final Profile profile = storage.activeProfile;
    await storage.addRecord(
      GameRecord(
        gameId: GameId.nonogram,
        difficultyId: 'easy',
        score: 150,
        seconds: 200,
        finishedAt: DateTime(2026, 12, 1),
        playerId: profile.id,
        playerName: profile.name,
      ),
    );
    await storage.addRecord(
      GameRecord(
        gameId: GameId.nonogram,
        difficultyId: 'easy',
        score: 250,
        seconds: 300,
        finishedAt: DateTime(2026, 12, 2),
        playerId: profile.id,
        playerName: profile.name,
      ),
    );
    await storage.addRecord(
      GameRecord(
        gameId: GameId.nonogram,
        difficultyId: 'easy',
        score: 250,
        seconds: 100,
        finishedAt: DateTime(2026, 12, 3),
        playerId: profile.id,
        playerName: profile.name,
      ),
    );

    final top = storage.topRecords(GameId.nonogram, 'easy');
    expect(top.map((GameRecord r) => r.seconds).toList(), <int>[100, 300, 200]);

    final StatsSummary stats = storage.statsOf(GameId.nonogram, 'easy');
    expect(stats.played, 3);
    expect(stats.bestScore, 250);
    expect(stats.bestSeconds, 100);
    expect(stats.averageSeconds, 200);
    expect(stats.totalScore, 650);
    expect(storage.bestScoreOf(GameId.nonogram, 'easy'), 250);
    expect(storage.bestSecondsOf(GameId.nonogram, 'easy'), 100);
  });

  test('每日挑戰完成狀態依玩家分開計算', () async {
    final Storage storage = await Storage.open();
    final Profile me = storage.activeProfile;
    final Profile other = await storage.addProfile('小美', 1);
    const String day = '2026-12-05';

    await storage.addRecord(
      GameRecord(
        gameId: GameId.nonogram,
        difficultyId: 'easy',
        score: 220,
        seconds: 180,
        finishedAt: DateTime(2026, 12, 5, 10),
        playerId: me.id,
        playerName: me.name,
        extra: <String, dynamic>{'daily': day},
      ),
    );

    expect(storage.dailyDone(GameId.nonogram, day, me.id), isTrue);
    expect(storage.dailyDone(GameId.nonogram, day, other.id), isFalse);
    expect(storage.dailyRecords(GameId.nonogram, day).length, 1);
    expect(storage.dailyRecordFor(GameId.nonogram, day, me.id)?.score, 220);
  });

  test('未完成遊戲存檔可以讀回與清除', () async {
    final Storage storage = await Storage.open();
    final Map<String, dynamic> data = <String, dynamic>{
      'size': 5,
      'rows': <List<int>>[],
      'cols': <List<int>>[],
      'values': <int>[1, 0, 2],
      'elapsed': 33,
    };
    await storage.saveGame(GameId.nonogram, data);
    expect(storage.hasSavedGame(GameId.nonogram), isTrue);
    expect(storage.loadGame(GameId.nonogram)?['elapsed'], 33);
    await storage.clearGame(GameId.nonogram);
    expect(storage.hasSavedGame(GameId.nonogram), isFalse);
  });

  test('只有 difficultyId 的新遊戲存檔也能辨識', () async {
    final Storage storage = await Storage.open();
    await storage.saveGame(GameId.match3, <String, dynamic>{
      'difficultyId': 'campaign',
      'movesRemaining': 12,
    });
    expect(storage.hasSavedGame(GameId.match3), isTrue);
    await storage.clearGame(GameId.match3);
    expect(storage.hasSavedGame(GameId.match3), isFalse);
  });

  test('三消戰役進度會依序解鎖', () async {
    final Storage storage = await Storage.open();
    expect(storage.match3LevelUnlocked(1), isTrue);
    expect(storage.match3LevelUnlocked(2), isFalse);
    await storage.completeMatch3Level(1);
    expect(storage.match3LevelUnlocked(2), isTrue);
    expect(storage.match3CompletedLevels(), <int>{1});
    await storage.resetMatch3Progress();
    expect(storage.match3CompletedLevels(), isEmpty);
    expect(storage.match3LevelUnlocked(2), isFalse);
  });

  test('清除統計只會清指定遊戲', () async {
    final Storage storage = await Storage.open();
    await storage.recordAttempt(GameId.minesweeper, 'beginner', won: true);
    await storage.recordAttempt(GameId.game2048, 'classic', won: false);
    await storage.clearAttempts(gameId: GameId.game2048);
    expect(storage.attemptStats(GameId.game2048, 'classic').attempts, 0);
    expect(storage.attemptStats(GameId.minesweeper, 'beginner').attempts, 1);
  });

  test('圖鑑以 bit 壓縮保存並可還原', () async {
    final Storage storage = await Storage.open();
    final List<bool> cells = <bool>[
      true,
      false,
      false,
      true,
      true,
      false,
      false,
      false,
      true,
    ];
    await storage.addGallery(
      GalleryEntry(
        id: 'g1',
        size: 3,
        bitmap: GalleryEntry.encodeCells(cells),
        difficultyId: 'beginner',
        completedAt: DateTime(2026, 12, 5),
      ),
    );
    final entries = storage.gallery();
    expect(entries.length, 1);
    expect(entries.first.decodeCells(), cells);
    await storage.clearGallery();
    expect(storage.gallery(), isEmpty);
  });

  test('踩地雷勝率與連勝統計', () async {
    final Storage storage = await Storage.open();
    await storage.recordAttempt(GameId.minesweeper, 'beginner', won: true);
    await storage.recordAttempt(GameId.minesweeper, 'beginner', won: false);
    await storage.recordAttempt(GameId.minesweeper, 'beginner', won: true);

    final stats = storage.attemptStats(GameId.minesweeper, 'beginner');
    expect(stats.attempts, 3);
    expect(stats.wins, 2);
    expect(stats.losses, 1);
    expect(stats.currentStreak, 1);
    expect(stats.bestStreak, 1);
    expect(stats.winRate, closeTo(2 / 3, 0.0001));
  });

  test('玩家新增、改名、切換與刪除', () async {
    final Storage storage = await Storage.open();
    final Profile dad = await storage.addProfile('爸爸', 2);
    await storage.setActiveProfile(dad.id);
    expect(storage.activeProfile.name, '爸爸');

    await storage.updateProfile(dad.copyWith(name: '把拔'));
    expect(storage.activeProfile.name, '把拔');

    final bool removed = await storage.deleteProfile(dad.id);
    expect(removed, isTrue);
    expect(storage.profiles().length, 1);
    expect(storage.activeProfile.name, '我');

    final bool cannotRemoveLast = await storage.deleteProfile(
      storage.activeProfile.id,
    );
    expect(cannotRemoveLast, isFalse);
  });
}
