import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/minesweeper/difficulty.dart';
import '../engine/minesweeper/minesweeper_game.dart';
import '../engine/scoring.dart';
import 'puzzle_loader.dart';
import 'records_page.dart';
import 'rules_page.dart';
import 'widgets/minesweeper_board.dart';

class MinesweeperPage extends StatefulWidget {
  const MinesweeperPage({
    super.key,
    required this.storage,
    required this.game,
  });

  final Storage storage;
  final MinesweeperGame game;

  @override
  State<MinesweeperPage> createState() => _MinesweeperPageState();
}

class _MinesweeperPageState extends State<MinesweeperPage>
    with WidgetsBindingObserver {
  late MinesweeperGame _game = widget.game;
  Timer? _timer;
  Timer? _saveDebounce;
  bool _sound = true;
  bool _haptics = true;
  bool _flagMode = false;
  bool _resultShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sound = widget.storage.sound;
    _haptics = widget.storage.haptics;
    _game.addListener(_onStateChanged);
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
      if (!_game.paused && !_game.completed) {
        _game.togglePause();
      }
      _persistNow();
    }
  }

  void _onStateChanged() {
    if (_game.completed && !_resultShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
      return;
    }
    _saveDebounce?.cancel();
    _saveDebounce =
        Timer(const Duration(milliseconds: 600), _persistNow);
  }

  void _persistNow() {
    if (_game.completed) {
      widget.storage.clearGame(GameId.minesweeper);
      return;
    }
    widget.storage.saveGame(GameId.minesweeper, _game.toJson());
  }

  void _feedback({bool medium = false}) {
    if (_haptics) {
      if (medium) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
    if (_sound) {
      SystemSound.play(SystemSoundType.click);
    }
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
          title: Text('踩地雷 · ${_game.difficulty.label}'),
          actions: <Widget>[
            AnimatedBuilder(
              animation: _game,
              builder: (context, _) => Center(
                child: Text(
                  _game.paused ? '已暫停' : Formats.duration(_game.elapsed),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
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
                      padding: const EdgeInsets.all(6),
                      child: AnimatedBuilder(
                        animation: _game,
                        builder: (context, _) => MinesweeperBoardView(
                          game: _game,
                          enabled: !_game.paused && !_game.completed,
                          onTapCell: _tapCell,
                          onLongPressCell: _longPressCell,
                        ),
                      ),
                    ),
                  ),
                  _toolbar(theme),
                ],
              ),
              if (_game.paused) _pauseOverlay(theme),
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
        final double ratio = _game.safeCellCount == 0
            ? 0
            : (_game.revealedSafeCount / _game.safeCellCount)
                .clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.flag_outlined, size: 18, color: scheme.error),
                  const SizedBox(width: 4),
                  Text(
                    '${_game.minesRemaining}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '已翻開 ${_game.revealedSafeCount}/${_game.safeCellCount}',
                      style: theme.textTheme.labelSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '提示 ${_game.hintsRemaining}/3',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              if (!_game.noGuess)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '此局未通過「不用猜」驗證，卡住時可用提示。',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _toolbar(ThemeData theme) {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        final bool usable = !_game.paused && !_game.completed;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Row(
            children: <Widget>[
              FilterChip(
                avatar: const Icon(Icons.flag, size: 18),
                label: const Text('插旗模式'),
                selected: _flagMode,
                onSelected: usable
                    ? (bool selected) =>
                        setState(() => _flagMode = selected)
                    : null,
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                tooltip: '提示（剩 ${_game.hintsRemaining} 次）',
                onPressed:
                    usable && _game.hintsRemaining > 0 ? _hint : null,
                icon: Badge(
                  label: Text('${_game.hintsRemaining}'),
                  child: const Icon(Icons.lightbulb_outline),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: '重新開始',
                onPressed: usable ? _confirmNew : null,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 12),
              Text(
                _flagMode ? '點格子＝插旗／取消' : '點擊翻開 · 長按插旗 · 點數字連開',
                style: theme.textTheme.labelSmall,
              ),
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

  void _tapCell(int index) {
    if (_game.paused || _game.completed) return;
    _feedback();
    if (_flagMode && !_game.isRevealed(index)) {
      _game.toggleFlag(index);
      return;
    }
    if (_game.isRevealed(index)) {
      _game.chordAt(index);
      return;
    }
    _game.revealAt(index);
  }

  void _longPressCell(int index) {
    if (_game.paused || _game.completed) return;
    _feedback();
    _game.toggleFlag(index);
  }

  void _hint() {
    final int? target = _game.useHint();
    if (target == null) {
      _snack('提示次數已用完，用數字推理看看吧！');
      return;
    }
    _feedback();
  }

  void _togglePause() {
    _feedback();
    _game.togglePause();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _onMenu(String value) {
    switch (value) {
      case 'new':
        _confirmNew();
        return;
      case 'rules':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const RulesPage(gameId: GameId.minesweeper),
          ),
        );
        return;
      case 'records':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RecordsPage(
              storage: widget.storage,
              gameId: GameId.minesweeper,
            ),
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
    final MinesweeperDifficulty difficulty = _game.difficulty;
    final String? dailyKey = _game.dailyKey;
    final int seed = dailyKey == null
        ? Random().nextInt(1 << 31)
        : _game.board.seed;
    final board = await generateMinesweeper(
      context: context,
      difficulty: difficulty,
      seed: seed,
      dailyKey: dailyKey,
    );
    if (board == null || !mounted) return;
    setState(() {
      _game.removeListener(_onStateChanged);
      _game = MinesweeperGame(board: board);
      _game.addListener(_onStateChanged);
      _resultShown = false;
      _flagMode = false;
    });
    _persistNow();
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    _resultShown = true;

    final Profile profile = widget.storage.activeProfile;
    final DateTime now = DateTime.now();
    ScoreBreakdown? score = _game.score;
    if (_game.won && score == null) {
      score = Scoring.compute(
        base: _game.difficulty.baseScore,
        targetSeconds: _game.difficulty.targetSeconds,
        seconds: _game.elapsed,
        assists: _game.hintsUsed,
      );
    }

    await widget.storage.recordAttempt(
      GameId.minesweeper,
      _game.difficulty.id,
      won: _game.won,
    );

    if (_game.won && score != null) {
      final Map<String, dynamic> extra = <String, dynamic>{
        'noGuess': _game.noGuess,
        'mines': _game.board.mineCount,
      };
      if (_game.dailyKey != null) extra['daily'] = _game.dailyKey;
      await widget.storage.addRecord(
        GameRecord(
          gameId: GameId.minesweeper,
          difficultyId: _game.difficulty.id,
          score: score.total,
          seconds: _game.elapsed,
          assists: _game.hintsUsed,
          finishedAt: now,
          playerId: profile.id,
          playerName: profile.name,
          extra: extra,
        ),
      );
    }
    await widget.storage.clearGame(GameId.minesweeper);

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
        child: _MinesweeperResultDialog(
          game: _game,
          score: score,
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

class _MinesweeperResultDialog extends StatelessWidget {
  const _MinesweeperResultDialog({
    required this.game,
    required this.score,
    required this.onAgain,
    required this.onHome,
  });

  final MinesweeperGame game;
  final ScoreBreakdown? score;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool won = game.won;
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(
            won ? Icons.celebration : Icons.sentiment_dissatisfied,
            color: won ? scheme.primary : scheme.error,
          ),
          const SizedBox(width: 8),
          Text(won ? '排雷成功！' : '踩到地雷了'),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '${game.difficulty.label} · '
                '${game.difficulty.cols}×${game.difficulty.rows} · '
                '${game.board.mineCount} 顆地雷',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(
                '時間 ${Formats.duration(game.elapsed)}'
                ' · 提示 ${game.hintsUsed}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              if (game.dailyKey != null)
                Text(
                  won
                      ? '今日家人挑戰 ${game.dailyKey} 完成！'
                      : '今日家人挑戰 ${game.dailyKey}（未完成，可再試一次）',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              if (won && score != null) ...<Widget>[
                const Divider(height: 22),
                _row('基礎分', '+${score!.base}'),
                _row('時間獎勵', '+${score!.timeBonus}'),
                if (score!.assistPenalty > 0)
                  _row('提示扣分', '-${score!.assistPenalty}'),
                const Divider(height: 22),
                _row('總分', '${score!.total}', bold: true),
                const SizedBox(height: 6),
                Text(
                  '勝率與連勝已更新，可到紀錄板查看。',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (!won) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  '已翻開 ${game.revealedSafeCount}/${game.safeCellCount} 格。'
                  '這局的勝率統計已記錄，再挑戰一次吧！',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: onHome, child: const Text('回主頁')),
        FilledButton(
          onPressed: onAgain,
          child: Text(won ? '再玩一次' : '再試一次'),
        ),
      ],
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Text(label),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 18 : null,
            ),
          ),
        ],
      ),
    );
  }
}
