import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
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
import 'gallery_page.dart';
import 'match3_level_map_page.dart';
import 'match3_page.dart';
import 'minesweeper_page.dart';
import 'nonogram_page.dart';
import 'puzzle_loader.dart';
import 'records_page.dart';
import 'rules_page.dart';

class GameHubPage extends StatefulWidget {
  const GameHubPage({super.key, required this.storage, required this.gameId});

  final Storage storage;
  final GameId gameId;

  @override
  State<GameHubPage> createState() => _GameHubPageState();
}

class _GameHubPageState extends State<GameHubPage> {
  Storage get storage => widget.storage;
  GameId get game => widget.gameId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Map<String, dynamic>? saved = storage.loadGame(game);
    return Scaffold(
      appBar: AppBar(title: Text('${game.emoji} ${game.label}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          _header(theme),
          if (saved != null) ...<Widget>[
            const SizedBox(height: 12),
            _continueCard(saved, theme),
          ],
          const SizedBox(height: 20),
          Text(
            '選擇難度',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ..._difficultyTiles(theme),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () =>
                    _push(RecordsPage(storage: storage, gameId: game)),
                icon: const Icon(Icons.leaderboard_outlined, size: 18),
                label: const Text('紀錄板'),
              ),
              OutlinedButton.icon(
                onPressed: () => _push(RulesPage(gameId: game)),
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('玩法'),
              ),
              if (GameCatalog.hasGallery(game))
                OutlinedButton.icon(
                  onPressed: () => _push(GalleryPage(storage: storage)),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text('圖鑑 (${storage.gallery().length})'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _header(ThemeData theme) {
    final scheme = theme.colorScheme;
    final int best = _bestOverall();
    final int played = storage.recordsOf(game).length;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Text(game.emoji, style: const TextStyle(fontSize: 38)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    game.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    best > 0 ? '最高 $best 分 · 已完成 $played 局' : '還沒有紀錄，選一個難度開始吧',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _continueCard(Map<String, dynamic> saved, ThemeData theme) {
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.play_circle_fill,
                color: scheme.onTertiaryContainer,
                size: 32,
              ),
              title: Text(
                '繼續上一局',
                style: TextStyle(
                  color: scheme.onTertiaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                _savedSummary(saved),
                style: TextStyle(color: scheme.onTertiaryContainer),
              ),
              trailing: FilledButton(
                onPressed: _resumeSaved,
                child: const Text('繼續'),
              ),
              onTap: _resumeSaved,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _discardSaved,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onTertiaryContainer,
                ),
                child: const Text('放棄這局'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _savedSummary(Map<String, dynamic> data) {
    final int elapsed = (data['elapsed'] as num?)?.toInt() ?? 0;
    final String? daily = data['dailyKey'] as String?;
    final String dailyText = daily == null ? '' : ' · 每日 $daily';
    final int score = (data['score'] as num?)?.toInt() ?? 0;
    switch (game) {
      case GameId.nonogram:
        final difficulty = NonogramDifficulty.fromId(
          data['difficultyId'] as String?,
        );
        return '${difficulty.label} ${difficulty.size}×${difficulty.size}'
            ' · ${Formats.duration(elapsed)}$dailyText';
      case GameId.minesweeper:
        final difficulty = MinesweeperDifficulty.fromId(
          data['difficultyId'] as String?,
        );
        return '${difficulty.label} · ${Formats.duration(elapsed)}$dailyText';
      case GameId.game2048:
        final difficulty = Game2048Difficulty.fromId(
          data['difficultyId'] as String?,
        );
        return '${difficulty.label} · $score 分'
            ' · ${Formats.duration(elapsed)}$dailyText';
      case GameId.match3:
        final rawLevel = data['level'];
        final Match3Level? level = rawLevel is Map<String, dynamic>
            ? Match3Level.tryFromJson(rawLevel)
            : null;
        final int moves = (data['movesRemaining'] as num?)?.toInt() ?? 0;
        return '${level?.name ?? '三消'} · $score 分'
            ' · 剩 $moves 步$dailyText';
    }
  }

  List<Widget> _difficultyTiles(ThemeData theme) {
    final List<GameDifficulty> difficulties = GameCatalog.difficultiesOf(game);
    final bool showFastest =
        game == GameId.nonogram || game == GameId.minesweeper;
    return <Widget>[
      for (final GameDifficulty difficulty in difficulties)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _difficultyTile(
            theme: theme,
            emoji: difficulty.emoji,
            label: difficulty.label,
            size: difficulty.detail,
            description: difficulty.description,
            goalLabel: difficulty.goalLabel,
            bestScore: storage.bestScoreOf(game, difficulty.id),
            bestSeconds: showFastest
                ? storage.bestSecondsOf(game, difficulty.id)
                : 0,
            onStart: () => _startDifficulty(difficulty),
          ),
        ),
    ];
  }

  void _startDifficulty(GameDifficulty difficulty) {
    switch (game) {
      case GameId.nonogram:
        _startNonogram(difficulty as NonogramDifficulty);
      case GameId.minesweeper:
        _startMinesweeper(difficulty as MinesweeperDifficulty);
      case GameId.game2048:
        _start2048(difficulty as Game2048Difficulty);
      case GameId.match3:
        final Match3Difficulty mode = difficulty as Match3Difficulty;
        if (mode == Match3Difficulty.campaign) {
          _openCampaign();
        } else {
          _startMatch3(mode);
        }
    }
  }

  Widget _difficultyTile({
    required ThemeData theme,
    required String emoji,
    required String label,
    required String size,
    required String description,
    required String goalLabel,
    required int bestScore,
    required int bestSeconds,
    required VoidCallback onStart,
  }) {
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onStart,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          label,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          size,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(description, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      bestScore > 0
                          ? '最高 $bestScore 分'
                                '${bestSeconds > 0 ? ' · 最快 ${Formats.duration(bestSeconds)}' : ''}'
                          : goalLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(onPressed: onStart, child: const Text('開始')),
            ],
          ),
        ),
      ),
    );
  }

  int _bestOverall() {
    var best = 0;
    for (final GameDifficulty difficulty in GameCatalog.difficultiesOf(game)) {
      final int score = storage.bestScoreOf(game, difficulty.id);
      if (score > best) best = score;
    }
    return best;
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (BuildContext context) => page));
    if (mounted) setState(() {});
  }

  Future<void> _startNonogram(NonogramDifficulty difficulty) async {
    if (!await _confirmNewGame() || !mounted) return;
    final int seed = Random().nextInt(1 << 31);
    final generated = await generateNonogram(
      context: context,
      difficulty: difficulty,
      seed: seed,
    );
    if (generated == null || !mounted) return;
    await _push(
      NonogramPage(
        storage: storage,
        game: NonogramGame(puzzle: generated),
      ),
    );
  }

  Future<void> _startMinesweeper(MinesweeperDifficulty difficulty) async {
    if (!await _confirmNewGame() || !mounted) return;
    final int seed = Random().nextInt(1 << 31);
    final board = await generateMinesweeper(
      context: context,
      difficulty: difficulty,
      seed: seed,
    );
    if (board == null || !mounted) return;
    await _push(
      MinesweeperPage(
        storage: storage,
        game: MinesweeperGame(board: board),
      ),
    );
  }

  Future<void> _start2048(Game2048Difficulty difficulty) async {
    if (!await _confirmNewGame() || !mounted) return;
    final Game2048Game game = Game2048Game.newGame(
      difficulty: difficulty,
      seed: Random().nextInt(1 << 31),
    );
    await _push(Game2048Page(storage: storage, game: game));
  }

  Future<void> _startMatch3(Match3Difficulty mode) async {
    if (!await _confirmNewGame() || !mounted) return;
    final DateTime now = DateTime.now();
    final bool daily = mode == Match3Difficulty.daily;
    final Match3Level level = daily
        ? Match3Campaign.dailyFor(now)
        : Match3Campaign.classicFor(mode);
    final String? dailyKey = daily ? Formats.dayKey(now) : null;
    final int seed = daily
        ? DailyChallenge.seedFor(now)
        : Random().nextInt(1 << 31);
    final Match3Game game = Match3Game.newGame(
      level: level,
      difficultyId: mode.id,
      seed: seed,
      dailyKey: dailyKey,
    );
    await _push(Match3Page(storage: storage, game: game));
  }

  Future<void> _openCampaign() => _push(Match3LevelMapPage(storage: storage));

  Future<void> _resumeSaved() async {
    final saved = storage.loadGame(game);
    if (saved == null) return;
    try {
      final Widget page;
      switch (game) {
        case GameId.nonogram:
          page = NonogramPage(
            storage: storage,
            game: NonogramGame.fromJson(saved),
          );
        case GameId.minesweeper:
          page = MinesweeperPage(
            storage: storage,
            game: MinesweeperGame.fromJson(saved),
          );
        case GameId.game2048:
          page = Game2048Page(
            storage: storage,
            game: Game2048Game.fromJson(saved),
          );
        case GameId.match3:
          page = Match3Page(storage: storage, game: Match3Game.fromJson(saved));
      }
      await _push(page);
    } catch (_) {
      await storage.clearGame(game);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('存檔已損毀，已清除。')));
        setState(() {});
      }
    }
  }

  Future<void> _discardSaved() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('放棄這一局？'),
        content: const Text('目前進度會被刪除，無法復原。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('放棄'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await storage.clearGame(game);
    if (mounted) setState(() {});
  }

  Future<bool> _confirmNewGame() async {
    if (!storage.hasSavedGame(game)) return true;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('有一局還沒完成'),
        content: Text(
          '要先繼續上一局，還是直接開始新的${game.label}？\n'
          '（開始新局會覆蓋原本進度）',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('continue'),
            child: const Text('繼續舊局'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('new'),
            child: const Text('開始新局'),
          ),
        ],
      ),
    );
    if (action == 'continue') {
      await _resumeSaved();
      return false;
    }
    if (action != 'new') return false;
    await storage.clearGame(game);
    return true;
  }
}
