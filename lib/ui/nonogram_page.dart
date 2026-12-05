import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/nonogram/difficulty.dart';
import '../engine/nonogram/nonogram_game.dart';
import '../engine/scoring.dart';
import 'puzzle_loader.dart';
import 'records_page.dart';
import 'rules_page.dart';
import 'widgets/nonogram_board.dart';
import 'widgets/picture_thumbnail.dart';

class NonogramPage extends StatefulWidget {
  const NonogramPage({
    super.key,
    required this.storage,
    required this.game,
  });

  final Storage storage;
  final NonogramGame game;

  @override
  State<NonogramPage> createState() => _NonogramPageState();
}

class _NonogramPageState extends State<NonogramPage>
    with WidgetsBindingObserver {
  late NonogramGame _game = widget.game;
  Timer? _timer;
  Timer? _saveDebounce;
  bool _sound = true;
  bool _haptics = true;
  bool _crossTool = false;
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
      widget.storage.clearGame(GameId.nonogram);
      return;
    }
    widget.storage.saveGame(GameId.nonogram, _game.toJson());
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
          title: Text('數織 · ${_game.difficulty.label}'),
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
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: AnimatedBuilder(
                        animation: _game,
                        builder: (context, _) => NonogramBoard(
                          game: _game,
                          enabled: !_game.paused && !_game.completed,
                          onTapCell: (int index) =>
                              _paintCell(index, drag: false),
                          onDragCell: (int index) =>
                              _paintCell(index, drag: true),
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
        final int total = _game.totalToFill;
        final int filled = _game.filledCount;
        final double ratio =
            total == 0 ? 0 : (filled / total).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${_game.difficulty.size}×${_game.difficulty.size}'
                      ' · ${_game.puzzle.techniqueLabel} ${_game.puzzle.stars}',
                      style: theme.textTheme.labelMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_game.dailyKey != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '每日',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    '提示 ${_game.hintsRemaining}/3',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '錯誤 ${_game.mistakes}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _game.mistakes > 0
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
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
              ChoiceChip(
                avatar: const Icon(Icons.edit, size: 18),
                label: const Text('填色'),
                selected: !_crossTool,
                onSelected: usable
                    ? (bool selected) => setState(() => _crossTool = false)
                    : null,
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                avatar: const Icon(Icons.close, size: 18),
                label: const Text('打叉'),
                selected: _crossTool,
                onSelected: usable
                    ? (bool selected) => setState(() => _crossTool = true)
                    : null,
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                tooltip: '復原',
                onPressed: usable && _game.canUndo ? _undo : null,
                icon: const Icon(Icons.undo),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: '重做',
                onPressed: usable && _game.canRedo ? _redo : null,
                icon: const Icon(Icons.redo),
              ),
              const SizedBox(width: 4),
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
                tooltip: '檢查錯誤',
                onPressed: usable ? _check : null,
                icon: const Icon(Icons.fact_check_outlined),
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

  void _paintCell(int index, {required bool drag}) {
    if (_game.paused || _game.completed) return;
    _feedback();
    _game.paint(index, cross: _crossTool, toggle: !drag);
  }

  void _longPressCell(int index) {
    if (_game.paused || _game.completed) return;
    _feedback();
    _game.paint(index, cross: true, toggle: true);
  }

  void _undo() {
    _feedback();
    _game.undo();
  }

  void _redo() {
    _feedback();
    _game.redo();
  }

  void _hint() {
    if (_game.hintsRemaining <= 0) {
      _snack('提示次數已用完，先靠自己推理吧！');
      return;
    }
    _feedback();
    _game.useHint();
  }

  void _check() {
    final int wrong = _game.check();
    _feedback();
    if (wrong == 0) {
      _snack('目前塗黑的格子都正確 👍');
    } else {
      _snack('發現 $wrong 格錯誤，已用紅色標出');
    }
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
      case 'rules':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const RulesPage(gameId: GameId.nonogram),
          ),
        );
      case 'records':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RecordsPage(
              storage: widget.storage,
              gameId: GameId.nonogram,
            ),
          ),
        );
      case 'home':
        _persistNow();
        Navigator.of(context).popUntil((Route<dynamic> route) {
          return route.isFirst;
        });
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
    final NonogramDifficulty difficulty = _game.difficulty;
    final String? dailyKey = _game.dailyKey;
    final int seed = dailyKey == null
        ? Random().nextInt(1 << 31)
        : _game.puzzle.seed;
    final generated = await generateNonogram(
      context: context,
      difficulty: difficulty,
      seed: seed,
      dailyKey: dailyKey,
    );
    if (generated == null || !mounted) return;
    setState(() {
      _game.removeListener(_onStateChanged);
      _game = NonogramGame(puzzle: generated);
      _game.addListener(_onStateChanged);
      _resultShown = false;
      _crossTool = false;
    });
    _persistNow();
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    _resultShown = true;

    final ScoreBreakdown score = _game.score ??
        Scoring.compute(
          base: _game.difficulty.baseScore,
          targetSeconds: _game.difficulty.targetSeconds,
          seconds: _game.elapsed,
          assists: _game.hintsUsed,
          mistakes: _game.mistakes,
        );
    final Profile profile = widget.storage.activeProfile;
    final DateTime now = DateTime.now();
    final Map<String, dynamic> extra = <String, dynamic>{
      'size': _game.size,
      'technique': _game.puzzle.techniqueLevel,
    };
    if (_game.dailyKey != null) extra['daily'] = _game.dailyKey;

    await widget.storage.addRecord(
      GameRecord(
        gameId: GameId.nonogram,
        difficultyId: _game.difficulty.id,
        score: score.total,
        seconds: _game.elapsed,
        assists: _game.hintsUsed,
        mistakes: _game.mistakes,
        finishedAt: now,
        playerId: profile.id,
        playerName: profile.name,
        extra: extra,
      ),
    );
    await widget.storage.addGallery(
      GalleryEntry(
        id: 'g${DateTime.now().microsecondsSinceEpoch}',
        size: _game.size,
        bitmap: GalleryEntry.encodeCells(_game.puzzle.solution),
        difficultyId: _game.difficulty.id,
        completedAt: now,
        playerId: profile.id,
        playerName: profile.name,
        seconds: _game.elapsed,
      ),
    );
    await widget.storage.clearGame(GameId.nonogram);

    if (!mounted) return;
    if (_haptics) HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _ResultDialog(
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

class _ResultDialog extends StatelessWidget {
  const _ResultDialog({
    required this.game,
    required this.score,
    required this.onAgain,
    required this.onHome,
  });

  final NonogramGame game;
  final ScoreBreakdown score;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return AlertDialog(
      title: Row(
        children: <Widget>[
          const Text('完成！'),
          const Spacer(),
          if (game.dailyKey != null)
            Text(
              '每日挑戰',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: PictureThumbnail(
                  cells: game.puzzle.solution,
                  gridSize: game.size,
                  dimension: 170,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${game.difficulty.label} ${game.size}×${game.size}'
                ' · ${game.puzzle.techniqueLabel}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
              Text(
                '時間 ${Formats.duration(game.elapsed)}'
                ' · 提示 ${game.hintsUsed}'
                ' · 錯誤 ${game.mistakes}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              if (game.dailyKey != null)
                Text(
                  '今日家人挑戰 ${game.dailyKey}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              const Divider(height: 22),
              _scoreRow('基礎分', '+${score.base}'),
              _scoreRow('時間獎勵', '+${score.timeBonus}'),
              if (score.assistPenalty > 0)
                _scoreRow('提示扣分', '-${score.assistPenalty}'),
              if (score.mistakePenalty > 0)
                _scoreRow('錯誤扣分', '-${score.mistakePenalty}'),
              const Divider(height: 22),
              _scoreRow('總分', '${score.total}', bold: true),
              const SizedBox(height: 8),
              Text(
                '完成圖已收藏到圖鑑，可隨時回顧。',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: onHome, child: const Text('回主頁')),
        FilledButton(onPressed: onAgain, child: const Text('再玩一次')),
      ],
    );
  }

  Widget _scoreRow(String label, String value, {bool bold = false}) {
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
