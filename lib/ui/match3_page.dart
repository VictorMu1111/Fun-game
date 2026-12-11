import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/match3/difficulty.dart';
import '../engine/match3/match3_game.dart';
import 'records_page.dart';
import 'rules_page.dart';
import 'widgets/match3_board.dart';

class Match3Page extends StatefulWidget {
  const Match3Page({super.key, required this.storage, required this.game});

  final Storage storage;
  final Match3Game game;

  @override
  State<Match3Page> createState() => _Match3PageState();
}

class _Match3PageState extends State<Match3Page> with WidgetsBindingObserver {
  late Match3Game _game = widget.game;
  Timer? _timer;
  Timer? _saveDebounce;
  bool _sound = true;
  bool _haptics = true;
  bool _resultShown = false;
  int? _selectedIndex;
  int _maxCascades = 0;
  bool _animating = false;
  Match3Turn? _activeTurn;
  bool _resultPending = false;
  int? _shownScore;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sound = widget.storage.sound;
    _haptics = widget.storage.haptics;
    _paused = _game.paused;
    _game.addListener(_onStateChanged);
    // 續玩存檔時不要停在背景自動暫停的遮罩上。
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
    if (_paused != _game.paused) {
      setState(() => _paused = _game.paused);
    }
    if (_game.completed && !_resultShown) {
      if (_animating) {
        _resultPending = true;
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
      return;
    }
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 500), _persistNow);
  }

  void _persistNow() {
    if (_game.completed) {
      widget.storage.clearGame(GameId.match3);
      return;
    }
    widget.storage.saveGame(GameId.match3, _game.toJson());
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
          title: Text('💎 ${_game.level.name}'),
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
              onPressed: _game.completed || _animating ? null : _togglePause,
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
                        builder: (context, _) => Match3BoardView(
                          game: _game,
                          selectedIndex: _selectedIndex,
                          enabled:
                              !_game.paused && !_game.completed && !_animating,
                          onTapCell: _tapCell,
                          turn: _activeTurn,
                          onTurnComplete: _onTurnComplete,
                          onScoreStep: _onScoreStep,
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
        final int shownScore = _shownScore ?? _game.score;
        final double progress = (shownScore / _game.level.targetScore).clamp(
          0.0,
          1.0,
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _stat(
                    theme,
                    '分數',
                    '$shownScore / ${_game.level.targetScore}',
                  ),
                  const SizedBox(width: 18),
                  _stat(theme, '剩餘步數', '${_game.movesRemaining}'),
                  const Spacer(),
                  if (_game.level.hasJelly)
                    _stat(theme, '果凍', '${_game.jellyRemaining}'),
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
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: <Widget>[
                  _goalChip(theme, _game.level.objectiveText),
                  if (_game.level.hasCollection)
                    _goalChip(
                      theme,
                      '收集 ${_gemName(_game.level.collectType)} '
                      '${_game.collected}/${_game.level.collectCount}',
                    ),
                  if (_game.level.hasMonsters)
                    _goalChip(
                      theme,
                      '怪獸 ${_game.monstersRemaining} · '
                      '已擊倒 ${_game.monstersDefeated}',
                    ),
                  if (_game.level.hasRocks)
                    _goalChip(theme, '岩石 ${_game.level.rockCount}'),
                  if (_game.monsterBonus > 0)
                    _goalChip(theme, '怪獸加分 +${_game.monsterBonus}'),
                  if (_game.dailyKey != null)
                    _goalChip(theme, '每日 ${_game.dailyKey}'),
                ],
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
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }

  Widget _goalChip(ThemeData theme, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }

  Widget _toolbar(ThemeData theme) {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        final bool usable = !_game.paused && !_game.completed;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '點選兩顆相鄰寶石交換；4 顆直線生成火箭、5 顆生成彩虹、'
                  'L／T 形生成炸彈。'
                  '${_game.level.hasMonsters ? ' 在怪獸旁邊消除可累積傷害，打倒怪獸拿額外分數。' : ''}'
                  '${_game.shuffles > 0 ? ' 已自動重排 ${_game.shuffles} 次。' : ''}',
                  style: theme.textTheme.labelSmall,
                ),
              ),
              IconButton.filledTonal(
                tooltip: '重新開始',
                onPressed: usable ? _confirmNew : null,
                icon: const Icon(Icons.refresh),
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
    if (_animating || _game.paused || _game.completed) return;
    final int? selected = _selectedIndex;
    if (selected == null) {
      setState(() => _selectedIndex = index);
      _feedback();
      return;
    }
    if (selected == index) {
      setState(() => _selectedIndex = null);
      return;
    }
    final int rowA = selected ~/ Match3Game.size;
    final int colA = selected % Match3Game.size;
    final int rowB = index ~/ Match3Game.size;
    final int colB = index % Match3Game.size;
    final bool adjacent =
        (rowA == rowB && (colA - colB).abs() == 1) ||
        (colA == colB && (rowA - rowB).abs() == 1);
    if (!adjacent) {
      setState(() => _selectedIndex = index);
      _feedback();
      return;
    }
    final int scoreBefore = _game.score;
    setState(() {
      _selectedIndex = null;
      _animating = true;
      _shownScore = scoreBefore;
    });
    final Match3MoveResult result = _game.swap(selected, index);
    setState(() {
      _activeTurn = result.turn;
      if (result.turn == null) {
        _animating = false;
        _shownScore = null;
      }
      if (result.cascades > _maxCascades) _maxCascades = result.cascades;
    });
    if (!result.valid) {
      _snack('這樣交換不會連成三個，換個位置試試。');
      return;
    }
    _feedback(medium: result.gained > 0);
  }

  void _onScoreStep(int score) {
    if (!mounted || !_animating) return;
    setState(() => _shownScore = score);
  }

  void _onTurnComplete() {
    if (!mounted) return;
    setState(() {
      _animating = false;
      _activeTurn = null;
      _shownScore = null;
    });
    if (_resultPending || (_game.completed && !_resultShown)) {
      _resultPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }
  }

  String _gemName(int type) {
    const List<String> names = <String>[
      '紅寶石',
      '藍寶石',
      '綠寶石',
      '黃寶石',
      '紫寶石',
      '橘寶石',
      '青寶石',
    ];
    if (type < 0 || type >= names.length) return '寶石';
    return names[type];
  }

  void _togglePause() {
    if (_animating) return;
    _feedback();
    _game.togglePause();
    if (mounted && _paused != _game.paused) {
      setState(() => _paused = _game.paused);
    }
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
            builder: (_) => const RulesPage(gameId: GameId.match3),
          ),
        );
        return;
      case 'records':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                RecordsPage(storage: widget.storage, gameId: GameId.match3),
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
    if (_animating) return;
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

  Future<void> _startNew({Match3Level? level}) async {
    final Match3Level targetLevel = level ?? _game.level;
    final String difficultyId = _game.dailyKey == null
        ? _game.difficultyId
        : 'daily';
    final int seed = _game.dailyKey == null
        ? Random().nextInt(1 << 31)
        : _game.seed;
    final Match3Game next = Match3Game.newGame(
      level: targetLevel,
      difficultyId: difficultyId,
      seed: seed,
      dailyKey: _game.dailyKey,
    );
    setState(() {
      _game.removeListener(_onStateChanged);
      _game = next;
      _game.addListener(_onStateChanged);
      _resultShown = false;
      _selectedIndex = null;
      _maxCascades = 0;
      _animating = false;
      _activeTurn = null;
      _resultPending = false;
      _shownScore = null;
      _paused = _game.paused;
    });
    _persistNow();
  }

  Future<void> _startNextLevel() async {
    final int nextNumber = _game.level.number + 1;
    if (nextNumber > Match3Campaign.levels.length) return;
    await _startNew(level: Match3Campaign.level(nextNumber));
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    if (_animating) {
      _resultPending = true;
      return;
    }
    _resultShown = true;

    final Profile profile = widget.storage.activeProfile;
    final DateTime now = DateTime.now();
    await widget.storage.recordAttempt(
      GameId.match3,
      _game.difficultyId,
      won: _game.won,
    );
    if (_game.won) {
      if (_game.difficultyId == 'campaign') {
        await widget.storage.completeMatch3Level(_game.level.number);
      }
      final Map<String, dynamic> extra = <String, dynamic>{
        'level': _game.level.number,
        'levelName': _game.level.name,
        'jellyLeft': _game.jellyRemaining,
        'collected': _game.collected,
        'cascades': _maxCascades,
        'monstersDefeated': _game.monstersDefeated,
        'monsterBonus': _game.monsterBonus,
        'rocks': _game.level.rockCount,
      };
      if (_game.dailyKey != null) extra['daily'] = _game.dailyKey;
      await widget.storage.addRecord(
        GameRecord(
          gameId: GameId.match3,
          difficultyId: _game.difficultyId,
          score: _game.score,
          seconds: _game.elapsed,
          finishedAt: now,
          playerId: profile.id,
          playerName: profile.name,
          extra: extra,
        ),
      );
    }
    await widget.storage.clearGame(GameId.match3);

    if (_haptics) {
      if (_game.won) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    }
    if (!mounted) return;
    final bool hasNext =
        _game.difficultyId == 'campaign' &&
        _game.won &&
        _game.level.number < Match3Campaign.levels.length;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _Match3ResultDialog(
          game: _game,
          maxCascades: _maxCascades,
          onNext: hasNext
              ? () {
                  Navigator.of(dialogContext).pop();
                  _startNextLevel();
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

class _Match3ResultDialog extends StatelessWidget {
  const _Match3ResultDialog({
    required this.game,
    required this.maxCascades,
    required this.onNext,
    required this.onAgain,
    required this.onHome,
  });

  final Match3Game game;
  final int maxCascades;
  final VoidCallback? onNext;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(
            game.won ? Icons.celebration : Icons.hourglass_empty,
            color: game.won ? scheme.primary : scheme.error,
          ),
          const SizedBox(width: 8),
          Text(game.won ? '過關！' : '步數用完了'),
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
                '${game.level.name} · ${game.level.objectiveText}',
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
                '剩餘 ${game.movesRemaining} 步 · 連鎖 $maxCascades 次'
                ' · ${Formats.duration(game.elapsed)}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              _row('目標分數', '${game.level.targetScore}'),
              if (game.level.hasCollection)
                _row('收集', '${game.collected}/${game.level.collectCount}'),
              if (game.level.hasJelly) _row('果凍', '剩 ${game.jellyRemaining} 格'),
              if (game.level.obstacleText.isNotEmpty)
                _row('關卡障礙', game.level.obstacleText),
              if (game.level.hasMonsters)
                _row(
                  '怪獸',
                  '已擊倒 ${game.monstersDefeated} · 加分 ${game.monsterBonus}',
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
              if (!game.won) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  '這局的勝率統計已記錄。試著先製造特殊寶石，'
                  '再搭配連鎖消除，分數會衝得更高。',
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
        TextButton(onPressed: onAgain, child: Text(game.won ? '再玩一次' : '再試一次')),
        if (onNext != null)
          FilledButton(onPressed: onNext, child: const Text('下一關')),
      ],
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Text(label),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
