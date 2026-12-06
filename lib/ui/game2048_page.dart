import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/game2048/difficulty.dart';
import '../engine/game2048/game2048_game.dart';
import 'records_page.dart';
import 'rules_page.dart';
import 'widgets/game2048_board.dart';

class Game2048Page extends StatefulWidget {
  const Game2048Page({super.key, required this.storage, required this.game});

  final Storage storage;
  final Game2048Game game;

  @override
  State<Game2048Page> createState() => _Game2048PageState();
}

class _Game2048PageState extends State<Game2048Page>
    with WidgetsBindingObserver {
  late Game2048Game _game = widget.game;
  Timer? _timer;
  Timer? _saveDebounce;
  bool _sound = true;
  bool _haptics = true;
  bool _resultShown = false;
  bool _winRecorded = false;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sound = widget.storage.sound;
    _haptics = widget.storage.haptics;
    _winRecorded = _game.continuedAfterWin;
    _paused = _game.paused;
    _game.addListener(_onStateChanged);
    // 從存檔續玩時，存檔可能停在背景自動暫停的狀態。直接恢復遊戲，
    // 不要讓玩家進到頁面後還被暫停遮罩擋住。
    if (_paused && !_game.completed) {
      _paused = false;
      _game.togglePause();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _game.tick();
    });
    if (_game.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _saveDebounce?.cancel();
    _game.removeListener(_onStateChanged);
    _persistNow();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (!_game.paused && !_game.completed) _game.togglePause();
      _persistNow();
    }
  }

  void _onStateChanged() {
    if (!mounted) return;
    // 暫停遮罩是頁面頂層 build 的內容，必須同步 setState 才會出現／消失。
    if (_paused != _game.paused) {
      setState(() => _paused = _game.paused);
    }
    if (_game.completed && !_resultShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
      return;
    }
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 500), _persistNow);
  }

  void _persistNow() {
    if (_game.completed) {
      widget.storage.clearGame(GameId.game2048);
      return;
    }
    widget.storage.saveGame(GameId.game2048, _game.toJson());
  }

  void _feedback({bool medium = false}) {
    if (_haptics) {
      if (medium) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
    if (_sound) SystemSound.play(SystemSoundType.click);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) _persistNow();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('2048 · ${_game.difficulty.label}'),
          actions: <Widget>[
            AnimatedBuilder(
              animation: _game,
              builder: (context, _) => Center(
                child: Text(
                  _game.paused ? '已暫停' : Formats.duration(_game.elapsed),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: _game.paused ? '繼續' : '暫停',
              icon: Icon(_game.paused ? Icons.play_arrow : Icons.pause),
              onPressed: _game.completed ? null : _togglePause,
            ),
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: _onMenu,
              itemBuilder: (BuildContext context) =>
                  const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'new', child: Text('重新開始')),
                    PopupMenuItem<String>(value: 'rules', child: Text('玩法說明')),
                    PopupMenuItem<String>(value: 'records', child: Text('紀錄板')),
                    PopupMenuItem<String>(value: 'home', child: Text('回到主頁')),
                  ],
            ),
          ],
        ),
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  _statusBar(theme),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: AnimatedBuilder(
                        animation: _game,
                        builder: (context, _) => Game2048BoardView(
                          game: _game,
                          enabled: !_game.paused && !_game.completed,
                          onMove: _move,
                        ),
                      ),
                    ),
                  ),
                  _toolbar(theme),
                ],
              ),
              if (_paused) _pauseOverlay(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBar(ThemeData theme) {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        final ColorScheme scheme = theme.colorScheme;
        final double progress = (_game.bestTile / _game.difficulty.targetTile)
            .clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  _stat(theme, '分數', '${_game.score}'),
                  const SizedBox(width: 18),
                  _stat(theme, '最大', '${_game.bestTile}'),
                  const Spacer(),
                  _stat(theme, '步數', '${_game.moves}'),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '目標：合出 ${_game.difficulty.targetTile}'
                  '${_game.dailyKey == null ? '' : ' · 每日 ${_game.dailyKey}'}',
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stat(ThemeData theme, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }

  Widget _toolbar(ThemeData theme) {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        final bool usable = !_game.paused && !_game.completed;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  IconButton.filledTonal(
                    tooltip: '往上',
                    onPressed: usable ? () => _move(MoveDirection.up) : null,
                    icon: const Icon(Icons.keyboard_arrow_up),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: '往下',
                    onPressed: usable ? () => _move(MoveDirection.down) : null,
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: '往左',
                    onPressed: usable ? () => _move(MoveDirection.left) : null,
                    icon: const Icon(Icons.keyboard_arrow_left),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: '往右',
                    onPressed: usable ? () => _move(MoveDirection.right) : null,
                    icon: const Icon(Icons.keyboard_arrow_right),
                  ),
                  const SizedBox(width: 14),
                  IconButton.filledTonal(
                    tooltip: '重新開始',
                    onPressed: usable ? _confirmNew : null,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text('在盤面上滑動，或使用方向鍵', style: theme.textTheme.labelSmall),
            ],
          ),
        );
      },
    );
  }

  Widget _pauseOverlay(ThemeData theme) {
    final ColorScheme scheme = theme.colorScheme;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: scheme.surface.withValues(alpha: 0.94),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.pause_circle_outline,
                  size: 64,
                  color: scheme.primary,
                ),
                const SizedBox(height: 8),
                Text('已暫停', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _togglePause,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('繼續'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _move(MoveDirection direction) {
    if (_game.paused || _game.completed) return;
    final Game2048MoveResult result = _game.move(direction);
    if (result.moved) {
      _feedback(medium: result.gained > 0);
    }
  }

  void _togglePause() {
    _feedback();
    _game.togglePause();
    if (mounted && _paused != _game.paused) {
      setState(() => _paused = _game.paused);
    }
  }

  void _onMenu(String value) {
    switch (value) {
      case 'new':
        _confirmNew();
        return;
      case 'rules':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const RulesPage(gameId: GameId.game2048),
          ),
        );
        return;
      case 'records':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                RecordsPage(storage: widget.storage, gameId: GameId.game2048),
          ),
        );
        return;
      case 'home':
        _persistNow();
        Navigator.of(context).popUntil((Route<dynamic> route) {
          return route.isFirst;
        });
        return;
    }
  }

  Future<void> _confirmNew() async {
    if (_game.completed) {
      await _startNew();
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('重新開始？'),
        content: const Text('目前這一局的進度會消失。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('重新開始'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _startNew();
  }

  Future<void> _startNew() async {
    final Game2048Difficulty difficulty = _game.difficulty;
    final String? dailyKey = _game.dailyKey;
    final int seed = dailyKey == null ? Random().nextInt(1 << 31) : _game.seed;
    final Game2048Game next = Game2048Game.newGame(
      difficulty: difficulty,
      seed: seed,
      dailyKey: dailyKey,
    );
    setState(() {
      _game.removeListener(_onStateChanged);
      _game = next;
      _game.addListener(_onStateChanged);
      _paused = _game.paused;
      _resultShown = false;
      _winRecorded = false;
    });
    _persistNow();
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    _resultShown = true;

    final Profile profile = widget.storage.activeProfile;
    final DateTime now = DateTime.now();
    if (!_winRecorded) {
      await widget.storage.recordAttempt(
        GameId.game2048,
        _game.difficulty.id,
        won: _game.won,
      );
    }
    if (_game.won && !_winRecorded) {
      final Map<String, dynamic> extra = <String, dynamic>{
        'bestTile': _game.bestTile,
        'moves': _game.moves,
      };
      if (_game.dailyKey != null) extra['daily'] = _game.dailyKey;
      await widget.storage.addRecord(
        GameRecord(
          gameId: GameId.game2048,
          difficultyId: _game.difficulty.id,
          score: _game.score,
          seconds: _game.elapsed,
          finishedAt: now,
          playerId: profile.id,
          playerName: profile.name,
          extra: extra,
        ),
      );
      _winRecorded = true;
    }
    await widget.storage.clearGame(GameId.game2048);

    if (_haptics) {
      if (_game.won) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _Game2048ResultDialog(
          game: _game,
          onContinue: _game.won && !_game.lost
              ? () {
                  Navigator.of(dialogContext).pop();
                  setState(() => _resultShown = false);
                  _game.continueAfterWin();
                  _persistNow();
                }
              : null,
          onAgain: () {
            Navigator.of(dialogContext).pop();
            _startNew();
          },
          onHome: () {
            Navigator.of(dialogContext).pop();
            Navigator.of(context).popUntil((Route<dynamic> route) {
              return route.isFirst;
            });
          },
        ),
      ),
    );
  }
}

class _Game2048ResultDialog extends StatelessWidget {
  const _Game2048ResultDialog({
    required this.game,
    required this.onContinue,
    required this.onAgain,
    required this.onHome,
  });

  final Game2048Game game;
  final VoidCallback? onContinue;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool boardFull = game.lost;
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(
            boardFull ? Icons.grid_off : Icons.celebration,
            color: boardFull ? scheme.error : scheme.primary,
          ),
          const SizedBox(width: 8),
          Text(boardFull ? '盤面滿了' : '達標！'),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '${game.difficulty.label} · ${game.size}×${game.size}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              '${game.score} 分',
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '最大方塊 ${game.bestTile} · ${game.moves} 步'
              ' · ${Formats.duration(game.elapsed)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            if (game.dailyKey != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                game.won
                    ? '今日家人挑戰 ${game.dailyKey} 完成！'
                    : '今日家人挑戰 ${game.dailyKey}（再試一次）',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.primary,
                ),
              ),
            ],
            if (game.won && game.lost) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                '已達成目標，盤面也剛好滿了。',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (!game.won) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                '這局的勝率統計已記錄。試著把大數字集中在角落，會更容易合出目標！',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: onHome, child: const Text('回主頁')),
        TextButton(onPressed: onAgain, child: Text(game.won ? '再玩一次' : '再試一次')),
        if (onContinue != null)
          FilledButton(onPressed: onContinue, child: const Text('繼續玩')),
      ],
    );
  }
}
