import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/daily.dart';
import '../engine/game2048/difficulty.dart';
import '../engine/game2048/game2048_game.dart';
import '../engine/game_catalog.dart';
import '../engine/game_difficulty.dart';
import '../engine/match3/difficulty.dart';
import '../engine/match3/match3_game.dart';
import '../engine/minesweeper/difficulty.dart';
import '../engine/minesweeper/minesweeper_game.dart';
import '../engine/nonogram/difficulty.dart';
import '../engine/nonogram/nonogram_game.dart';
import 'game2048_page.dart';
import 'game_hub_page.dart';
import 'match3_page.dart';
import 'minesweeper_page.dart';
import 'nonogram_page.dart';
import 'profile_sheet.dart';
import 'puzzle_loader.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.storage,
    required this.onThemeModeChanged,
  });

  final Storage storage;
  final Future<void> Function(ThemeMode mode) onThemeModeChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Storage get storage => widget.storage;
  Profile get profile => storage.activeProfile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('益智離線版'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ActionChip(
              avatar: CircleAvatar(
                backgroundColor:
                    profilePalette[profile.colorIndex % profilePalette.length],
                foregroundColor: Colors.white,
                child: Text(
                  profile.name.substring(0, 1),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 78),
                child: Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              onPressed: _changeProfile,
            ),
          ),
          IconButton(
            tooltip: '設定',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: <Widget>[
          _dailyCard(context),
          const SizedBox(height: 22),
          Text(
            '選一款來玩',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _gameCard(GameId.nonogram, theme),
          const SizedBox(height: 12),
          _gameCard(GameId.minesweeper, theme),
          const SizedBox(height: 12),
          _gameCard(GameId.game2048, theme),
          const SizedBox(height: 12),
          _gameCard(GameId.match3, theme),
          const SizedBox(height: 24),
          _aboutCard(theme),
        ],
      ),
    );
  }

  Widget _dailyCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = DateTime.now();
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.family_restroom, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Text(
                  '今日家人挑戰',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const Spacer(),
                Text(
                  Formats.monthDay(today),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '全家同一道題、各自破關，離線也能一起玩。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _dailyTile(GameId.nonogram, theme),
                const SizedBox(width: 10),
                _dailyTile(GameId.minesweeper, theme),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                _dailyTile(GameId.game2048, theme),
                const SizedBox(width: 10),
                _dailyTile(GameId.match3, theme),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showDailyScoresDialog(context, storage, today),
                icon: const Icon(Icons.emoji_events_outlined, size: 18),
                label: const Text('今日成績'),
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dailyTile(GameId game, ThemeData theme) {
    final scheme = theme.colorScheme;
    final String dayKey = Formats.dayKey(DateTime.now());
    final bool done = storage.dailyDone(game, dayKey, profile.id);
    return Expanded(
      child: Card(
        elevation: 0,
        color: scheme.surface,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _startDaily(game),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: <Widget>[
                Text(game.emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 4),
                Text(game.label, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      done ? Icons.check_circle : Icons.play_circle_outline,
                      size: 16,
                      color: done ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      done ? '已完成' : '開始挑戰',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _gameCard(GameId game, ThemeData theme) {
    final scheme = theme.colorScheme;
    final int best = _bestOverall(game);
    final bool saved = storage.hasSavedGame(game);
    return Card(
      child: InkWell(
        onTap: () => _openGameHub(game),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(game.emoji, style: const TextStyle(fontSize: 28)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          game.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (saved) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '進行中',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(game.description, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Text(
                      best > 0 ? '最高 $best 分' : '尚未遊玩',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aboutCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Icon(Icons.wifi_off, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '完全離線 · 沒有廣告 · 不收集任何資料。\n'
                '所有紀錄都只留在這台手機上。',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _bestOverall(GameId game) {
    var best = 0;
    for (final GameDifficulty difficulty in GameCatalog.difficultiesOf(game)) {
      final score = storage.bestScoreOf(game, difficulty.id);
      if (score > best) best = score;
    }
    return best;
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (BuildContext context) => page));
    if (mounted) setState(() {});
  }

  Future<void> _openGameHub(GameId game) =>
      _push(GameHubPage(storage: storage, gameId: game));

  Future<void> _changeProfile() async {
    final changed = await showProfileSheet(context, storage);
    if (changed && mounted) setState(() {});
  }

  Future<void> _openSettings() => _push(
    SettingsPage(
      storage: storage,
      onThemeModeChanged: widget.onThemeModeChanged,
    ),
  );

  Future<void> _startDaily(GameId game) async {
    final now = DateTime.now();
    final key = Formats.dayKey(now);
    Map<String, dynamic>? saved = storage.loadGame(game);

    if (saved != null && saved['dailyKey'] == key) {
      final resumed = _tryResume(game, saved);
      if (resumed != null) {
        await _push(resumed);
        return;
      }
      await storage.clearGame(game);
      saved = null;
    }

    if (saved != null) {
      final overwrite = await _confirmOverwrite(game);
      if (!overwrite) return;
      await storage.clearGame(game);
    }
    if (!mounted) return;

    final seed = DailyChallenge.seedFor(now);
    switch (game) {
      case GameId.nonogram:
        final generated = await generateNonogram(
          context: context,
          difficulty: NonogramDifficulty.daily,
          seed: seed,
          dailyKey: key,
        );
        if (generated == null || !mounted) return;
        await _push(
          NonogramPage(
            storage: storage,
            game: NonogramGame(puzzle: generated),
          ),
        );
      case GameId.minesweeper:
        final board = await generateMinesweeper(
          context: context,
          difficulty: MinesweeperDifficulty.daily,
          seed: seed,
          dailyKey: key,
        );
        if (board == null || !mounted) return;
        await _push(
          MinesweeperPage(
            storage: storage,
            game: MinesweeperGame(board: board),
          ),
        );
      case GameId.game2048:
        await _push(
          Game2048Page(
            storage: storage,
            game: Game2048Game.newGame(
              difficulty: Game2048Difficulty.daily,
              seed: seed,
              dailyKey: key,
            ),
          ),
        );
      case GameId.match3:
        await _push(
          Match3Page(
            storage: storage,
            game: Match3Game.newGame(
              level: Match3Campaign.dailyFor(now),
              difficultyId: Match3Difficulty.daily.id,
              seed: seed,
              dailyKey: key,
            ),
          ),
        );
    }
  }

  Widget? _tryResume(GameId game, Map<String, dynamic> data) {
    try {
      switch (game) {
        case GameId.nonogram:
          return NonogramPage(
            storage: storage,
            game: NonogramGame.fromJson(data),
          );
        case GameId.minesweeper:
          return MinesweeperPage(
            storage: storage,
            game: MinesweeperGame.fromJson(data),
          );
        case GameId.game2048:
          return Game2048Page(
            storage: storage,
            game: Game2048Game.fromJson(data),
          );
        case GameId.match3:
          return Match3Page(storage: storage, game: Match3Game.fromJson(data));
      }
    } catch (_) {
      return null;
    }
  }

  Future<bool> _confirmOverwrite(GameId game) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('覆蓋未完成的遊戲？'),
        content: Text('目前有一局未完成的${game.label}。開始新的一局會覆蓋原本的進度。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('開始新局'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
