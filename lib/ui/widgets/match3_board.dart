import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/match3/match3_game.dart';

const List<Color> _match3Colors = <Color>[
  Color(0xFFE53935),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF8E24AA),
  Color(0xFFFB8C00),
  Color(0xFF00ACC1),
];

const List<IconData> _match3Icons = <IconData>[
  Icons.favorite,
  Icons.water_drop,
  Icons.eco,
  Icons.star,
  Icons.hexagon,
  Icons.local_fire_department,
  Icons.bolt,
];

Color _match3Color(Match3Gem gem, ColorScheme scheme) {
  if (gem.type < 0) return scheme.surface;
  return _match3Colors[gem.type % _match3Colors.length];
}

/// 三消盤面：以程式繪製的寶石、特殊寶石與果凍格。
///
/// 引擎一次會把整輪結算完，這裡用 [Match3Turn] 的逐格快照把交換、消除、
/// 四消光束、特殊寶石效果與掉落重播成動畫。
class Match3BoardView extends StatefulWidget {
  const Match3BoardView({
    super.key,
    required this.game,
    required this.selectedIndex,
    required this.onTapCell,
    this.enabled = true,
    this.turn,
    this.onTurnComplete,
    this.onScoreStep,
  });

  final Match3Game game;
  final int? selectedIndex;
  final ValueChanged<int> onTapCell;
  final bool enabled;
  final Match3Turn? turn;
  final VoidCallback? onTurnComplete;
  final ValueChanged<int>? onScoreStep;

  @override
  State<Match3BoardView> createState() => _Match3BoardViewState();
}

enum _BoardPhase { idle, swap, clear, fall, shuffle }

class _GemVisual {
  const _GemVisual({
    required this.gem,
    required this.row,
    required this.col,
    required this.scale,
    required this.opacity,
    required this.selected,
  });

  final Match3Gem gem;
  final double row;
  final double col;
  final double scale;
  final double opacity;
  final bool selected;
}

class _RunCellLookup {
  const _RunCellLookup(this.run, this.position);

  final Match3RunSnapshot run;
  final int position;
}

class _Match3BoardViewState extends State<Match3BoardView>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _glowController;
  List<Match3Gem?> _displayBoard = const <Match3Gem?>[];
  List<Match3Gem?> _fallBoard = const <Match3Gem?>[];
  Set<int> _clearing = <int>{};
  Set<int> _jelly = <int>{};
  Set<int> _jellyCleared = <int>{};
  Map<int, Match3Monster> _monsters = const <int, Match3Monster>{};
  Set<int> _hitMonsters = <int>{};
  Map<int, Match3Gem> _createdSpecials = <int, Match3Gem>{};
  List<Match3RunSnapshot> _runs = const <Match3RunSnapshot>[];
  List<Match3Blast> _blasts = const <Match3Blast>[];
  List<Match3Fall> _falls = const <Match3Fall>[];
  int? _swapFirst;
  int? _swapSecond;
  bool _swapInvalid = false;
  int? _superRainbowOrigin;
  _BoardPhase _phase = _BoardPhase.idle;
  int _token = 0;
  bool _animating = false;
  int _combo = 0;

  @override
  void initState() {
    super.initState();
    _displayBoard = widget.game.board;
    _fallBoard = _displayBoard;
    _syncJelly();
    _syncMonsters();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat(reverse: true);
    final Match3Turn? initialTurn = widget.turn;
    if (initialTurn != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.turn == initialTurn) {
          _startTurn(initialTurn);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant Match3BoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.game, oldWidget.game)) {
      _token++;
      _controller.stop();
      _animating = false;
      _resetVisuals();
      _displayBoard = widget.game.board;
      _fallBoard = _displayBoard;
      _syncJelly();
      _syncMonsters();
      return;
    }
    final Match3Turn? turn = widget.turn;
    if (turn != null && !identical(turn, oldWidget.turn)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(widget.turn, turn)) {
          _startTurn(turn);
        }
      });
    }
  }

  @override
  void dispose() {
    _token++;
    _controller.dispose();
    _glowController.dispose();
    super.dispose();
  }

  void _syncJelly() {
    _jelly = <int>{
      for (var index = 0; index < Match3Game.size * Match3Game.size; index++)
        if (widget.game.jellyAt(index)) index,
    };
  }

  void _syncMonsters() {
    _monsters = <int, Match3Monster>{
      for (final Match3Monster monster in widget.game.monsters)
        monster.index: monster,
    };
  }

  void _resetVisuals() {
    _phase = _BoardPhase.idle;
    _clearing = <int>{};
    _jellyCleared = <int>{};
    _hitMonsters = <int>{};
    _createdSpecials = <int, Match3Gem>{};
    _runs = const <Match3RunSnapshot>[];
    _blasts = const <Match3Blast>[];
    _falls = const <Match3Fall>[];
    _swapFirst = null;
    _swapSecond = null;
    _swapInvalid = false;
    _superRainbowOrigin = null;
    _combo = 0;
  }

  bool _alive(int token) => mounted && token == _token;

  Future<bool> _play(Duration duration, Curve curve) async {
    if (!mounted) return false;
    _controller.stop();
    _controller.duration = duration;
    _controller.value = 0;
    try {
      await _controller.animateTo(1, duration: duration, curve: curve).orCancel;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _startTurn(Match3Turn turn) async {
    final int token = ++_token;
    _controller.stop();
    setState(() {
      _animating = true;
      _phase = _BoardPhase.swap;
      _displayBoard = List<Match3Gem?>.of(turn.before);
      _fallBoard = _displayBoard;
      _swapFirst = turn.first;
      _swapSecond = turn.second;
      _swapInvalid = !turn.valid;
      _superRainbowOrigin = null;
      _clearing = <int>{};
      _jellyCleared = <int>{};
      _createdSpecials = <int, Match3Gem>{};
      _runs = const <Match3RunSnapshot>[];
      _blasts = const <Match3Blast>[];
      _falls = const <Match3Fall>[];
      _combo = 0;
      _jelly = Set<int>.of(turn.jellyBefore);
      _monsters = Map<int, Match3Monster>.of(turn.monstersBefore);
      _hitMonsters = <int>{};
    });

    if (!turn.valid) {
      if (!await _play(const Duration(milliseconds: 220), Curves.easeInOut) ||
          !_alive(token)) {
        return;
      }
      _finishTurn();
      return;
    }

    if (!await _play(const Duration(milliseconds: 140), Curves.easeOutCubic) ||
        !_alive(token)) {
      return;
    }
    setState(() {
      _displayBoard = List<Match3Gem?>.of(turn.afterSwap);
      _fallBoard = _displayBoard;
      _phase = _BoardPhase.clear;
      _swapFirst = null;
      _swapSecond = null;
      _swapInvalid = false;
    });

    for (final Match3TurnStep step in turn.steps) {
      if (!_alive(token)) return;
      final int? superOrigin = _rainbowRainbowOrigin(step);
      final Duration clearDuration = _clearDuration(step);
      setState(() {
        _phase = _BoardPhase.clear;
        _combo = step.combo;
        _displayBoard = List<Match3Gem?>.of(step.beforeClear);
        _fallBoard = _displayBoard;
        _jelly = Set<int>.of(step.jellyBefore);
        _monsters = Map<int, Match3Monster>.of(step.monstersBefore);
        _hitMonsters = <int>{};
        _clearing = Set<int>.of(step.cleared);
        _jellyCleared = Set<int>.of(step.jellyCleared);
        _createdSpecials = Map<int, Match3Gem>.of(step.createdSpecials);
        _runs = step.runs;
        _blasts = step.blasts;
        _superRainbowOrigin = superOrigin;
        _falls = const <Match3Fall>[];
      });
      if (!await _play(
            clearDuration,
            superOrigin != null ? Curves.easeInOut : Curves.easeIn,
          ) ||
          !_alive(token)) {
        return;
      }

      setState(() {
        _phase = _BoardPhase.fall;
        _displayBoard = List<Match3Gem?>.of(step.afterClear);
        _fallBoard = List<Match3Gem?>.of(step.afterFall);
        _jelly = Set<int>.of(step.jellyAfter);
        _monsters = Map<int, Match3Monster>.of(step.monstersAfter);
        _hitMonsters = Set<int>.of(step.monsterHits.keys);
        _falls = step.falls;
        _clearing = <int>{};
        _jellyCleared = <int>{};
        _createdSpecials = <int, Match3Gem>{};
        _runs = const <Match3RunSnapshot>[];
        _blasts = const <Match3Blast>[];
        _superRainbowOrigin = null;
      });
      if (!await _play(const Duration(milliseconds: 260), Curves.easeInCubic) ||
          !_alive(token)) {
        return;
      }

      setState(() {
        _phase = _BoardPhase.idle;
        _displayBoard = List<Match3Gem?>.of(step.afterFall);
        _fallBoard = _displayBoard;
        _falls = const <Match3Fall>[];
        _combo = 0;
      });
      widget.onScoreStep?.call(step.scoreAfter);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (!_alive(token)) return;
    }

    if (turn.shuffled) {
      _syncJelly();
      setState(() {
        _phase = _BoardPhase.shuffle;
        _displayBoard = List<Match3Gem?>.of(widget.game.board);
        _fallBoard = _displayBoard;
      });
      if (!await _play(const Duration(milliseconds: 240), Curves.easeOut) ||
          !_alive(token)) {
        return;
      }
    }

    _finishTurn();
  }

  void _finishTurn() {
    if (!mounted) return;
    _syncJelly();
    _syncMonsters();
    setState(() {
      _animating = false;
      _phase = _BoardPhase.idle;
      _displayBoard = widget.game.board;
      _fallBoard = _displayBoard;
      _clearing = <int>{};
      _jellyCleared = <int>{};
      _hitMonsters = <int>{};
      _createdSpecials = <int, Match3Gem>{};
      _runs = const <Match3RunSnapshot>[];
      _blasts = const <Match3Blast>[];
      _falls = const <Match3Fall>[];
      _swapFirst = null;
      _swapSecond = null;
      _swapInvalid = false;
      _superRainbowOrigin = null;
      _combo = 0;
    });
    widget.onTurnComplete?.call();
  }

  int? _rainbowRainbowOrigin(Match3TurnStep step) {
    for (final Match3Blast blast in step.blasts) {
      if (blast.kind == Match3BlastKind.rainbowRainbow) return blast.origin;
    }
    return null;
  }

  Duration _clearDuration(Match3TurnStep step) {
    if (step.blasts.any(
      (Match3Blast blast) => blast.kind == Match3BlastKind.rainbowRainbow,
    )) {
      return const Duration(milliseconds: 680);
    }
    if (step.blasts.any(
      (Match3Blast blast) => blast.kind == Match3BlastKind.rainbow,
    )) {
      return const Duration(milliseconds: 420);
    }
    if (step.runs.any((Match3RunSnapshot run) => run.cells.length >= 4)) {
      return const Duration(milliseconds: 360);
    }
    return const Duration(milliseconds: 230);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = math.min(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 360,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 360,
        );
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: scheme.surfaceContainerHighest,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (BuildContext context, Widget? child) {
                      const double padding = 5;
                      final double cell =
                          (side - padding * 2) / Match3Game.size;
                      return Stack(
                        clipBehavior: Clip.hardEdge,
                        children: <Widget>[
                          Positioned.fill(
                            child: _backgroundLayer(cell, padding, scheme),
                          ),
                          ..._gemWidgets(cell, padding, scheme),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _Match3EffectsPainter(
                                  phase: _phase,
                                  progress: _controller.value,
                                  cell: cell,
                                  padding: padding,
                                  runs: _runs,
                                  blasts: _blasts,
                                  clearing: _clearing,
                                  createdSpecials: _createdSpecials,
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(child: _inputLayer(cell, padding)),
                          if (_combo > 1 &&
                              (_phase == _BoardPhase.clear ||
                                  _phase == _BoardPhase.fall))
                            _comboBadge(cell, padding, scheme),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _backgroundLayer(double cell, double padding, ColorScheme scheme) {
    return Stack(
      children: <Widget>[
        for (var index = 0; index < Match3Game.size * Match3Game.size; index++)
          _backgroundCell(index, cell, padding, scheme),
      ],
    );
  }

  Widget _backgroundCell(
    int index,
    double cell,
    double padding,
    ColorScheme scheme,
  ) {
    final bool selected = widget.selectedIndex == index;
    final bool rock = widget.game.isRockAt(index);
    final Match3Monster? monster = _monsters[index];
    final bool monsterHit = _hitMonsters.contains(index);
    final bool jellyCleared =
        _phase == _BoardPhase.clear && _jellyCleared.contains(index);
    final double jellyFade = jellyCleared
        ? (1 - _controller.value).clamp(0.0, 1.0)
        : 1.0;
    final bool hasJelly = _jelly.contains(index) && jellyFade > 0.01;
    return Positioned(
      left: padding + (index % Match3Game.size) * cell,
      top: padding + (index ~/ Match3Game.size) * cell,
      width: cell,
      height: cell,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: monster != null
                ? (monsterHit
                      ? scheme.error.withValues(alpha: 0.32)
                      : scheme.errorContainer.withValues(alpha: 0.78))
                : rock
                ? scheme.surfaceContainerHighest
                : hasJelly
                ? const Color(0xFF81D4FA).withValues(alpha: 0.45 * jellyFade)
                : scheme.surface.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(9),
            border: selected
                ? Border.all(color: scheme.primary, width: 2.5)
                : null,
          ),
          child: monster != null
              ? _monsterBody(monster, cell, scheme)
              : rock
              ? Center(
                  child: Text(
                    '🪨',
                    style: TextStyle(fontSize: cell * 0.32),
                    textAlign: TextAlign.center,
                  ),
                )
              : hasJelly
              ? Center(
                  child: Icon(
                    Icons.water_drop,
                    size: 12,
                    color: Colors.blue.shade700.withValues(
                      alpha: 0.35 * jellyFade,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _monsterBody(Match3Monster monster, double cell, ColorScheme scheme) {
    final double pipSize = math.max(3.0, cell * 0.06);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          monster.emoji,
          style: TextStyle(fontSize: cell * 0.34),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: math.max(1.0, cell * 0.02)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < monster.maxHits; i++)
              Container(
                width: pipSize,
                height: pipSize,
                margin: EdgeInsets.symmetric(
                  horizontal: math.max(0.5, cell * 0.01),
                ),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < monster.hitsRemaining
                      ? scheme.error
                      : scheme.outlineVariant,
                ),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _gemWidgets(double cell, double padding, ColorScheme scheme) {
    return <Widget>[
      for (final _GemVisual visual in _gemVisuals())
        Positioned(
          left: padding + visual.col * cell,
          top: padding + visual.row * cell,
          width: cell,
          height: cell,
          child: IgnorePointer(
            child: Opacity(
              opacity: visual.opacity.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: visual.scale,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: visual.selected
                          ? Border.all(color: scheme.primary, width: 2.5)
                          : null,
                    ),
                    child: visual.gem.special == Match3Special.none
                        ? _gemBody(visual.gem, _match3Color(visual.gem, scheme))
                        : AnimatedBuilder(
                            animation: _glowController,
                            builder: (BuildContext context, Widget? child) {
                              return _gemBody(
                                visual.gem,
                                _match3Color(visual.gem, scheme),
                                glow: _glowController.value,
                              );
                            },
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  List<_GemVisual> _gemVisuals() {
    final double t = _controller.value;
    final List<_GemVisual> visuals = <_GemVisual>[];
    if (_phase == _BoardPhase.fall) {
      for (final Match3Fall fall in _falls) {
        final int destinationRow = fall.to ~/ Match3Game.size;
        final int destinationCol = fall.to % Match3Game.size;
        if (fall.from != null) {
          final int from = fall.from!;
          final Match3Gem? gem = _displayBoard[from];
          if (gem == null) continue;
          visuals.add(
            _GemVisual(
              gem: gem,
              row: _lerp(
                (from ~/ Match3Game.size).toDouble(),
                destinationRow.toDouble(),
                t,
              ),
              col: _lerp(
                (from % Match3Game.size).toDouble(),
                destinationCol.toDouble(),
                t,
              ),
              scale: 1,
              opacity: 1,
              selected: false,
            ),
          );
        } else {
          final Match3Gem? gem = _fallBoard[fall.to];
          if (gem == null) continue;
          visuals.add(
            _GemVisual(
              gem: gem,
              row: _lerp(-1.0 - fall.spawnDepth, destinationRow.toDouble(), t),
              col: destinationCol.toDouble(),
              scale: 1 + 0.05 * (1 - t),
              opacity: 1,
              selected: false,
            ),
          );
        }
      }
      return visuals;
    }

    for (var index = 0; index < Match3Game.size * Match3Game.size; index++) {
      Match3Gem? gem = _displayBoard[index];
      if (gem == null) continue;
      double row = (index ~/ Match3Game.size).toDouble();
      double col = (index % Match3Game.size).toDouble();
      double scale = 1;
      double opacity = 1;
      bool selected = widget.selectedIndex == index;

      if (_phase == _BoardPhase.swap &&
          _swapFirst != null &&
          _swapSecond != null) {
        final bool isFirst = index == _swapFirst;
        final bool isSecond = index == _swapSecond;
        if (isFirst || isSecond) {
          final int other = isFirst ? _swapSecond! : _swapFirst!;
          final double progress = _swapInvalid ? math.sin(math.pi * t) : t;
          row = _lerp(row, (other ~/ Match3Game.size).toDouble(), progress);
          col = _lerp(col, (other % Match3Game.size).toDouble(), progress);
          scale = 1 - 0.06 * math.sin(math.pi * progress);
        }
      }

      if (_phase == _BoardPhase.clear) {
        final Match3Gem? created = _createdSpecials[index];
        final bool willVanish = _clearing.contains(index) || created != null;
        if (willVanish) {
          final _RunCellLookup? runCell = _runCellFor(index);
          double start;
          double end;
          if (_superRainbowOrigin != null) {
            // 彩虹＋彩虹：由交換點向外擴散，讓 64 格依序被彩虹波掃掉。
            final int origin = _superRainbowOrigin!;
            final int rowDistance =
                ((index ~/ Match3Game.size) - (origin ~/ Match3Game.size))
                    .abs();
            final int colDistance =
                ((index % Match3Game.size) - (origin % Match3Game.size)).abs();
            final double distance =
                (rowDistance + colDistance) / (2 * (Match3Game.size - 1));
            start = 0.03 + 0.34 * Curves.easeOut.transform(distance);
            end = 1.0;
          } else if (runCell != null) {
            // 四消／五消：從連線一端依序縮小消失，整條都清空後才彈出特殊寶石。
            final double position =
                runCell.position / math.max(1, runCell.run.length - 1);
            start = 0.04 + 0.10 * position;
            end = 0.62;
          } else if (created != null) {
            start = 0.10;
            end = 0.60;
          } else {
            start = 0.10;
            end = 0.86;
          }
          final double p = ((t - start) / (end - start)).clamp(0.0, 1.0);
          final double pulse = 1 + 0.18 * math.sin(math.pi * p);
          scale = math.max(0.04, pulse - 1.05 * Curves.easeIn.transform(p));
          opacity = (1 - p).clamp(0.0, 1.0);
          selected = false;
        }
        if (created != null) {
          final double pop = ((t - 0.64) / 0.36).clamp(0.0, 1.0);
          if (pop > 0) {
            gem = created;
            scale = 0.35 + 0.65 * Curves.easeOutBack.transform(pop);
            opacity = 1;
            selected = false;
          }
        }
      }

      if (_phase == _BoardPhase.shuffle) {
        scale = 0.96 + 0.04 * t;
        opacity = 0.55 + 0.45 * t;
      }

      if (selected) scale *= 0.9;
      visuals.add(
        _GemVisual(
          gem: gem,
          row: row,
          col: col,
          scale: scale,
          opacity: opacity,
          selected: selected,
        ),
      );
    }
    return visuals;
  }

  _RunCellLookup? _runCellFor(int index) {
    for (final Match3RunSnapshot run in _runs) {
      if (run.cells.length < 4) continue;
      final int position = run.cells.indexOf(index);
      if (position >= 0) return _RunCellLookup(run, position);
    }
    return null;
  }

  Widget _inputLayer(double cell, double padding) {
    return Stack(
      children: <Widget>[
        for (var index = 0; index < Match3Game.size * Match3Game.size; index++)
          Positioned(
            left: padding + (index % Match3Game.size) * cell,
            top: padding + (index ~/ Match3Game.size) * cell,
            width: cell,
            height: cell,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap:
                  widget.enabled && !_animating && !widget.game.isBlocked(index)
                  ? () => widget.onTapCell(index)
                  : null,
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }

  Widget _comboBadge(double cell, double padding, ColorScheme scheme) {
    final double fade = _phase == _BoardPhase.fall
        ? (1 - _controller.value).clamp(0.0, 1.0)
        : 1.0;
    return Positioned(
      top: padding + cell * 0.35,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Opacity(
            opacity: fade,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Text(
                '連鎖 ×$_combo',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  Widget _gemBody(Match3Gem gem, Color color, {double glow = 0.0}) {
    if (gem.isRainbow) {
      final double pulse = 0.55 + 0.45 * glow;
      return Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            transform: GradientRotation(glow * math.pi * 2),
            colors: const <Color>[
              Color(0xFFE53935),
              Color(0xFFFDD835),
              Color(0xFF43A047),
              Color(0xFF1E88E5),
              Color(0xFF8E24AA),
              Color(0xFFE53935),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.75 + 0.25 * glow),
            width: 1.6,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.32 + 0.38 * glow),
              blurRadius: 12 + 10 * glow,
              spreadRadius: 1.5 + 2.5 * glow,
            ),
            BoxShadow(
              color: _match3Colors[4].withValues(alpha: 0.42 * pulse),
              blurRadius: 18 + 8 * glow,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: _match3Colors[3].withValues(alpha: 0.30 * pulse),
              blurRadius: 16 + 8 * glow,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Center(
              child: Transform.rotate(
                angle: -glow * math.pi * 0.8,
                child: Icon(
                  Icons.auto_awesome,
                  color: Colors.white.withValues(alpha: 0.95),
                  size: 22,
                  shadows: const <Shadow>[
                    Shadow(color: Colors.white, blurRadius: 9),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 5,
              top: 5 + 3 * math.sin(glow * math.pi * 2),
              child: _sparkleDot(0.9 * pulse),
            ),
            Positioned(
              right: 5,
              bottom: 5 + 3 * math.cos(glow * math.pi * 2),
              child: _sparkleDot(0.75 * pulse),
            ),
          ],
        ),
      );
    }

    if (gem.special != Match3Special.none) {
      return _specialGemBody(gem, color, glow);
    }

    final IconData icon = _match3Icons[gem.type % _match3Icons.length];
    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color,
        shape: gem.type.isEven ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: gem.type.isEven ? null : BorderRadius.circular(8),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Center(
        child: Icon(icon, color: Colors.white.withValues(alpha: 0.9), size: 18),
      ),
    );
  }

  Widget _specialGemBody(Match3Gem gem, Color color, double glow) {
    final bool circle = gem.type.isEven;
    final Color aura = _specialAura(gem.special);
    final double pulse = 0.4 + 0.6 * glow;
    final Color arrow = Colors.white.withValues(alpha: 0.55 + 0.4 * glow);
    return Container(
      margin: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(color, Colors.white, 0.35)!,
            color,
            Color.lerp(color, Colors.black, 0.22)!,
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.62 + 0.33 * glow),
          width: 1.8,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: aura.withValues(alpha: 0.45 * pulse),
            blurRadius: 12 + 12 * glow,
            spreadRadius: 1.5 + 2.5 * glow,
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.18 + 0.32 * glow),
            blurRadius: 5 + 5 * glow,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: Icon(
              _match3Icons[gem.type % _match3Icons.length],
              color: Colors.white.withValues(alpha: 0.20),
              size: 25,
            ),
          ),
          Center(
            child: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.2),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.4 + 0.3 * glow),
                ),
              ),
              child: Icon(
                _specialIcon(gem.special),
                color: Colors.white,
                size: 20,
                shadows: <Shadow>[
                  Shadow(color: aura, blurRadius: 10 + 6 * glow),
                ],
              ),
            ),
          ),
          if (gem.special == Match3Special.rocketH)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Icon(Icons.chevron_left, size: 12, color: arrow),
                  Icon(Icons.chevron_right, size: 12, color: arrow),
                ],
              ),
            ),
          if (gem.special == Match3Special.rocketV)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Icon(Icons.keyboard_arrow_up, size: 12, color: arrow),
                  Icon(Icons.keyboard_arrow_down, size: 12, color: arrow),
                ],
              ),
            ),
          if (gem.special == Match3Special.bomb)
            Positioned(
              top: 3,
              right: 3,
              child: Icon(
                Icons.flare,
                size: 9,
                color: Colors.white.withValues(alpha: 0.45 + 0.45 * glow),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sparkleDot(double opacity) {
    return Container(
      width: 3,
      height: 3,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.75 * opacity),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }

  Color _specialAura(Match3Special special) => switch (special) {
    Match3Special.none => Colors.transparent,
    Match3Special.rocketH || Match3Special.rocketV => const Color(0xFFFFD54F),
    Match3Special.bomb => const Color(0xFFFF7043),
    Match3Special.rainbow => Colors.white,
  };

  IconData _specialIcon(Match3Special special) => switch (special) {
    Match3Special.none => Icons.circle,
    Match3Special.rocketH => Icons.arrow_forward,
    Match3Special.rocketV => Icons.arrow_upward,
    Match3Special.bomb => Icons.brightness_7,
    Match3Special.rainbow => Icons.auto_awesome,
  };
}

class _Match3EffectsPainter extends CustomPainter {
  _Match3EffectsPainter({
    required this.phase,
    required this.progress,
    required this.cell,
    required this.padding,
    required this.runs,
    required this.blasts,
    required this.clearing,
    required this.createdSpecials,
  });

  final _BoardPhase phase;
  final double progress;
  final double cell;
  final double padding;
  final List<Match3RunSnapshot> runs;
  final List<Match3Blast> blasts;
  final Set<int> clearing;
  final Map<int, Match3Gem> createdSpecials;

  Offset _center(int index) {
    return Offset(
      padding + (index % Match3Game.size + 0.5) * cell,
      padding + (index ~/ Match3Game.size + 0.5) * cell,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (phase != _BoardPhase.clear) return;
    final double t = progress.clamp(0.0, 1.0);
    _paintRuns(canvas, t);
    _paintBlasts(canvas, size, t);
    _paintSpecialBirths(canvas, t);
    _paintFlash(canvas, t);
  }

  void _paintRuns(Canvas canvas, double t) {
    for (final Match3RunSnapshot run in runs) {
      if (run.cells.length < 3) continue;
      final bool big = run.cells.length >= 4;
      final double sweep = (t / (big ? 0.55 : 0.62)).clamp(0.0, 1.0);
      final Color color = _match3Colors[run.type % _match3Colors.length];
      final Offset start = _center(run.cells.first);
      final Offset end = _center(run.cells.last);
      final Offset current = Offset.lerp(start, end, sweep)!;

      if (big) {
        // 四消／五消先鋪一條較寬的底色光帶，讓「整排」在視覺上先亮起來。
        final Rect band = Rect.fromPoints(start, end).inflate(cell * 0.38);
        canvas.drawRRect(
          RRect.fromRectAndRadius(band, Radius.circular(cell * 0.42)),
          Paint()
            ..color = color.withValues(alpha: 0.16)
            ..blendMode = BlendMode.plus,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(band, Radius.circular(cell * 0.42)),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.30 * (1 - t))
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.07
            ..blendMode = BlendMode.plus,
        );
        _paintFireBand(canvas, start, end, t);
      }

      // 光束頭掃過整條連線：外層彩色光暈＋內層白色核心。
      canvas.drawLine(
        start,
        current,
        Paint()
          ..color = color.withValues(alpha: big ? 0.42 : 0.62)
          ..strokeWidth = cell * (big ? 0.72 : 0.34)
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..blendMode = BlendMode.plus,
      );
      canvas.drawLine(
        start,
        current,
        Paint()
          ..color = Colors.white.withValues(alpha: big ? 0.92 : 0.55)
          ..strokeWidth = cell * (big ? 0.17 : 0.08)
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..blendMode = BlendMode.plus,
      );

      if (sweep >= 0.98) {
        final double after = big
            ? (1 - ((t - 0.55) / 0.45).clamp(0.0, 1.0))
            : (1 - ((t - 0.62) / 0.38).clamp(0.0, 1.0));
        final double glow = after.clamp(0.0, 1.0);
        canvas.drawLine(
          start,
          end,
          Paint()
            ..color = color.withValues(alpha: 0.44 * glow)
            ..strokeWidth = cell * 0.82
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus,
        );
        canvas.drawLine(
          start,
          end,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.86 * glow)
            ..strokeWidth = cell * 0.14
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus,
        );
      }

      final Paint head = Paint()
        ..color = Colors.white.withValues(alpha: 0.92 * (1 - sweep))
        ..blendMode = BlendMode.plus;
      canvas.drawCircle(current, cell * (big ? 0.24 : 0.16), head);
      if (big) {
        canvas.drawCircle(
          current,
          cell * 0.44,
          Paint()
            ..color = color.withValues(alpha: 0.32 * (1 - sweep))
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.08
            ..blendMode = BlendMode.plus,
        );
      }

      if (big) {
        _paintBurstRays(
          canvas,
          current,
          t,
          color: const Color(0xFFFFB74D),
          strength: 1,
        );
        final double after = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
        final double fireFade = 1 - after * 0.72;
        for (var index = 0; index < run.cells.length; index++) {
          final double hit = (sweep * run.cells.length - index).clamp(0.0, 1.0);
          if (hit <= 0) continue;
          final Offset center = _center(run.cells[index]);
          _paintFireAt(
            canvas,
            center,
            intensity: hit * fireFade,
            phase: t * 7 + index * 1.7 + run.type * 0.3,
          );
          final double alpha = (1 - hit) * 0.8;
          for (var spark = 0; spark < 6; spark++) {
            final double angle =
                spark * math.pi / 3 + index * 0.71 + run.type * 0.3;
            final double distance = cell * (0.18 + 0.55 * hit);
            canvas.drawCircle(
              center + Offset(math.cos(angle), math.sin(angle)) * distance,
              cell * 0.055,
              Paint()
                ..color = Colors.white.withValues(alpha: alpha)
                ..blendMode = BlendMode.plus,
            );
          }
        }
      }
    }
  }

  void _paintBlasts(Canvas canvas, Size canvasSize, double t) {
    final double reveal = Curves.easeOut.transform(t);
    for (final Match3Blast blast in blasts) {
      final Offset origin = _center(blast.origin);
      switch (blast.kind) {
        case Match3BlastKind.rocketH:
          final Offset left = Offset(padding + cell * 0.5, origin.dy);
          final Offset right = Offset(
            padding + cell * (Match3Game.size - 0.5),
            origin.dy,
          );
          final Offset from = Offset.lerp(origin, left, reveal)!;
          final Offset to = Offset.lerp(origin, right, reveal)!;
          _paintRocketFire(canvas, origin, from, to, blast, t);
        case Match3BlastKind.rocketV:
          final Offset top = Offset(origin.dx, padding + cell * 0.5);
          final Offset bottom = Offset(
            origin.dx,
            padding + cell * (Match3Game.size - 0.5),
          );
          final Offset from = Offset.lerp(origin, top, reveal)!;
          final Offset to = Offset.lerp(origin, bottom, reveal)!;
          _paintRocketFire(canvas, origin, from, to, blast, t);
        case Match3BlastKind.bomb:
          final Paint ring = Paint()
            ..color = const Color(0xFFFFB74D).withValues(alpha: 0.8 * (1 - t))
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.22
            ..blendMode = BlendMode.plus;
          canvas.drawCircle(origin, cell * 1.7 * reveal, ring);
          final Paint core = Paint()
            ..color = Colors.white.withValues(alpha: 0.35 * (1 - t))
            ..style = PaintingStyle.fill
            ..blendMode = BlendMode.plus;
          canvas.drawCircle(origin, cell * 1.1 * reveal, core);
          _paintBurstRays(
            canvas,
            origin,
            t,
            color: const Color(0xFFFF7043),
            strength: 1.3,
          );
          _paintFireAt(canvas, origin, intensity: (1 - t) * 1.1, phase: t * 9);
        case Match3BlastKind.rainbow:
          _paintRainbowLightning(canvas, blast, origin, t, reveal);
        case Match3BlastKind.rainbowRainbow:
          _paintRainbowRainbow(canvas, canvasSize, origin, t);
      }
    }
  }

  void _paintFireBand(Canvas canvas, Offset start, Offset end, double t) {
    final double fade = (1 - t).clamp(0.0, 1.0);
    if (fade <= 0) return;
    final bool horizontal =
        (end.dx - start.dx).abs() >= (end.dy - start.dy).abs();
    final Rect lineRect = Rect.fromPoints(start, end);
    final Rect band = horizontal
        ? Rect.fromLTRB(
            lineRect.left,
            lineRect.center.dy - cell * 0.42,
            lineRect.right,
            lineRect.center.dy + cell * 0.42,
          )
        : Rect.fromLTRB(
            lineRect.center.dx - cell * 0.42,
            lineRect.top,
            lineRect.center.dx + cell * 0.42,
            lineRect.bottom,
          );
    canvas.drawRRect(
      RRect.fromRectAndRadius(band, Radius.circular(cell * 0.35)),
      Paint()
        ..color = const Color(0xFFFF6D00).withValues(alpha: 0.22 * fade)
        ..blendMode = BlendMode.plus,
    );
    final Rect hot = horizontal
        ? Rect.fromLTRB(
            lineRect.left,
            lineRect.center.dy - cell * 0.16,
            lineRect.right,
            lineRect.center.dy + cell * 0.16,
          )
        : Rect.fromLTRB(
            lineRect.center.dx - cell * 0.16,
            lineRect.top,
            lineRect.center.dx + cell * 0.16,
            lineRect.bottom,
          );
    canvas.drawRRect(
      RRect.fromRectAndRadius(hot, Radius.circular(cell * 0.14)),
      Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.30 * fade)
        ..blendMode = BlendMode.plus,
    );
  }

  void _paintRocketFire(
    Canvas canvas,
    Offset origin,
    Offset from,
    Offset to,
    Match3Blast blast,
    double t,
  ) {
    final double fade = (1 - t).clamp(0.0, 1.0);
    if (fade <= 0) return;
    final bool horizontal = blast.kind == Match3BlastKind.rocketH;
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xFFFF6D00).withValues(alpha: 0.30 * fade)
        ..strokeWidth = cell * 0.92
        ..strokeCap = StrokeCap.round
        ..blendMode = BlendMode.plus,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xFFFFB74D).withValues(alpha: 0.52 * fade)
        ..strokeWidth = cell * 0.44
        ..strokeCap = StrokeCap.round
        ..blendMode = BlendMode.plus,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92 * fade)
        ..strokeWidth = cell * 0.13
        ..strokeCap = StrokeCap.round
        ..blendMode = BlendMode.plus,
    );

    final double reach = horizontal
        ? (to.dx - from.dx).abs() / 2
        : (to.dy - from.dy).abs() / 2;
    for (final int index in blast.cells) {
      final Offset center = _center(index);
      final double distance = horizontal
          ? (center.dx - origin.dx).abs()
          : (center.dy - origin.dy).abs();
      if (distance > reach + cell * 0.15) continue;
      _paintFireAt(
        canvas,
        center,
        intensity: fade * 1.15,
        phase: t * 8 + index * 1.3,
      );
    }
    _paintBurstRays(
      canvas,
      from,
      t,
      color: const Color(0xFFFFD54F),
      strength: 0.9,
    );
    _paintBurstRays(
      canvas,
      to,
      t,
      color: const Color(0xFFFFD54F),
      strength: 0.9,
    );
    canvas.drawCircle(
      origin,
      cell * 0.34 * fade,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8 * fade)
        ..blendMode = BlendMode.plus,
    );
  }

  void _paintFireAt(
    Canvas canvas,
    Offset center, {
    required double intensity,
    required double phase,
  }) {
    if (intensity <= 0.02) return;
    final double bounded = intensity.clamp(0.0, 1.5);
    final double baseY = center.dy + cell * 0.24;
    for (var tongue = 0; tongue < 3; tongue++) {
      final double offset = (tongue - 1) * cell * 0.16;
      final double sway = math.sin(phase + tongue * 1.9) * cell * 0.06;
      final double flicker =
          0.55 + 0.45 * ((math.sin(phase * 1.7 + tongue * 2.1) + 1) / 2);
      final double height = cell * 0.72 * flicker * bounded;
      final double width = cell * 0.115;
      final Path flame = Path()
        ..moveTo(center.dx + offset - width, baseY)
        ..quadraticBezierTo(
          center.dx + offset - width * 0.8 + sway,
          baseY - height * 0.45,
          center.dx + offset + sway,
          baseY - height,
        )
        ..quadraticBezierTo(
          center.dx + offset + width * 0.8 + sway,
          baseY - height * 0.32,
          center.dx + offset + width,
          baseY,
        )
        ..close();
      canvas.drawPath(
        flame,
        Paint()
          ..color = const Color(0xFFFF6D00)
              .withValues(alpha: (0.28 + 0.22 * bounded).clamp(0.0, 0.7))
          ..blendMode = BlendMode.plus,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            center.dx + offset + sway * 0.5,
            baseY - height * 0.36,
          ),
          width: width * 1.7,
          height: height * 0.58,
        ),
        Paint()
          ..color = const Color(0xFFFFD54F)
              .withValues(alpha: (0.30 + 0.25 * bounded).clamp(0.0, 0.8))
          ..blendMode = BlendMode.plus,
      );
    }
    for (var ember = 0; ember < 4; ember++) {
      final double rise = (phase * 0.65 + ember * 0.27) % 1;
      final double dx = center.dx + math.sin(phase + ember * 2.4) * cell * 0.22;
      final double dy = baseY - rise * cell * 0.95;
      canvas.drawCircle(
        Offset(dx, dy),
        cell * (0.035 + 0.02 * (1 - rise)),
        Paint()
          ..color = const Color(0xFFFFC107)
              .withValues(alpha: (1 - rise) * 0.75 * bounded.clamp(0.0, 1.0))
          ..blendMode = BlendMode.plus,
      );
    }
  }

  void _paintBurstRays(
    Canvas canvas,
    Offset center,
    double t, {
    required Color color,
    required double strength,
  }) {
    final double fade = (1 - t).clamp(0.0, 1.0);
    if (fade <= 0) return;
    final double pulse = 0.45 + 0.55 * math.sin(math.pi * t);
    for (var ray = 0; ray < 12; ray++) {
      final double angle =
          ray * math.pi * 2 / 12 + t * math.pi * 0.45 + (ray.isEven ? 0 : 0.1);
      final double length =
          cell * (0.35 + 0.5 * (ray % 3) / 2) * strength * pulse;
      final Offset direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * cell * 0.16,
        center + direction * length,
        Paint()
          ..color = color.withValues(alpha: 0.55 * fade)
          ..strokeWidth = cell * (ray.isEven ? 0.075 : 0.045)
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus,
      );
    }
  }

  Color _blastColor(int type) {
    if (type < 0 || type >= _match3Colors.length) return Colors.white;
    return _match3Colors[type];
  }

  void _paintRainbowLightning(
    Canvas canvas,
    Match3Blast blast,
    Offset origin,
    double t,
    double reveal,
  ) {
    final double fade = (1 - t).clamp(0.0, 1.0);
    canvas.drawRect(
      canvas.getLocalClipBounds(),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14 * fade)
        ..blendMode = BlendMode.plus,
    );
    final Color color = _blastColor(blast.type);
    final List<int> targets =
        blast.cells.where((int index) => index != blast.origin).toList()
          ..sort((int a, int b) {
            final double da = (_center(a) - origin).distanceSquared;
            final double db = (_center(b) - origin).distanceSquared;
            return da.compareTo(db);
          });

    _paintBurstRays(canvas, origin, t, color: color, strength: 1.5);
    canvas.drawCircle(
      origin,
      cell * (0.3 + 0.55 * reveal),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72 * fade)
        ..blendMode = BlendMode.plus,
    );
    canvas.drawCircle(
      origin,
      cell * (0.55 + 1.4 * reveal),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.14
        ..blendMode = BlendMode.plus,
    );

    for (var index = 0; index < targets.length; index++) {
      final int cellIndex = targets[index];
      final Offset target = _center(cellIndex);
      final double delay = (index * 0.022).clamp(0.0, 0.34);
      final double local = ((reveal - delay) / 0.62).clamp(0.0, 1.0);
      if (local <= 0) continue;
      _drawLightning(
        canvas,
        origin,
        target,
        local,
        color,
        seed: cellIndex,
        flicker: t,
      );
      final double flash = math.sin(math.pi * local);
      canvas.drawCircle(
        target,
        cell * (0.12 + 0.22 * local),
        Paint()
          ..color = color.withValues(alpha: 0.38 * flash)
          ..blendMode = BlendMode.plus,
      );
      canvas.drawCircle(
        target,
        cell * (0.2 + 0.3 * local),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.7 * flash)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.1
          ..blendMode = BlendMode.plus,
      );
      for (var ray = 0; ray < 4; ray++) {
        final double angle = ray * math.pi / 2 + local * math.pi * 0.3;
        final Offset direction = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(
          target + direction * cell * 0.18,
          target + direction * cell * (0.34 + 0.24 * flash),
          Paint()
            ..color = color.withValues(alpha: 0.6 * flash)
            ..strokeWidth = cell * 0.065
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus,
        );
      }
    }
  }

  void _drawLightning(
    Canvas canvas,
    Offset start,
    Offset end,
    double progress,
    Color color, {
    required int seed,
    required double flicker,
  }) {
    if (progress <= 0) return;
    final double p = progress.clamp(0.0, 1.0);
    final Offset delta = end - start;
    final double length = delta.distance;
    if (length < 0.01) return;
    final Offset normal = Offset(-delta.dy, delta.dx) / length;
    const int segments = 7;
    final int visible = math.max(2, (segments * p).ceil());
    final Path path = Path()..moveTo(start.dx, start.dy);
    for (var i = 1; i <= visible; i++) {
      final double f = (i / visible) * p;
      final Offset base = Offset.lerp(start, end, f)!;
      final double taper = math.sin(math.pi * (i / visible));
      final double jitter =
          math.sin(seed * 1.73 + i * 2.41 + flicker * 11) * cell * 0.13 * taper;
      final Offset point = base + normal * jitter;
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.26 * (1 - flicker * 0.4))
        ..strokeWidth = cell * 0.28
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..blendMode = BlendMode.plus,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.9 * (1 - flicker * 0.35))
        ..strokeWidth = cell * 0.105
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..blendMode = BlendMode.plus,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.95 * (1 - flicker * 0.3))
        ..strokeWidth = cell * 0.036
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..blendMode = BlendMode.plus,
    );
  }

  void _paintRainbowRainbow(
    Canvas canvas,
    Size canvasSize,
    Offset origin,
    double t,
  ) {
    final double fade = (1 - t).clamp(0.0, 1.0);
    if (fade <= 0) return;
    final Rect bounds = Offset.zero & canvasSize;
    final double maxRadius = canvasSize.longestSide * 1.15;

    // 第一拍：整盤白閃，明確告訴玩家「這次是全盤事件」。
    final double flash = (1 - t / 0.16).clamp(0.0, 1.0);
    if (flash > 0) {
      canvas.drawRect(
        bounds,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.56 * flash)
          ..blendMode = BlendMode.plus,
      );
    }

    // 第二拍：旋轉的彩虹洗屏，顏色會隨時間流動。
    final List<Color> washColors = <Color>[
      for (final Color color in _match3Colors)
        color.withValues(alpha: 0.30 * fade),
      _match3Colors.first.withValues(alpha: 0.30 * fade),
    ];
    final SweepGradient washGradient = SweepGradient(
      colors: washColors,
      transform: GradientRotation(t * math.pi * 2),
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = washGradient.createShader(bounds)
        ..blendMode = BlendMode.plus,
    );

    // 第三拍：四層不同顏色的衝擊環，從交換點往外擴散。
    for (var ringIndex = 0; ringIndex < 4; ringIndex++) {
      final double local = ((t - ringIndex * 0.07) / 0.72).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final double radius = maxRadius * Curves.easeOutCubic.transform(local);
      final Color color = _match3Colors[ringIndex % _match3Colors.length];
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..color = color.withValues(alpha: 0.85 * (1 - local))
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * (0.52 - ringIndex * 0.07) * (1 - local * 0.55)
          ..blendMode = BlendMode.plus,
      );
    }

    // 第四拍：放射光束與盤面星塵。
    final double star = Curves.easeOut.transform(t.clamp(0.0, 1.0));
    for (var ray = 0; ray < 20; ray++) {
      final double angle =
          ray * math.pi * 2 / 20 + t * math.pi * 0.7 + (ray.isEven ? 0 : 0.08);
      final double length = maxRadius * 0.92 * star;
      final Color color = _match3Colors[ray % _match3Colors.length];
      canvas.drawLine(
        origin + Offset(math.cos(angle), math.sin(angle)) * cell * 0.24,
        origin + Offset(math.cos(angle), math.sin(angle)) * length,
        Paint()
          ..color = color.withValues(alpha: 0.52 * fade)
          ..strokeWidth = cell * (ray.isEven ? 0.09 : 0.05)
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.plus,
      );
    }

    for (var row = 0; row < Match3Game.size; row++) {
      for (var col = 0; col < Match3Game.size; col++) {
        final double seedPhase = row * 1.73 + col * 2.31;
        final double delay = (row + col) / (2 * (Match3Game.size - 1)) * 0.28;
        final double local = ((t - delay) / 0.62).clamp(0.0, 1.0);
        if (local <= 0) continue;
        final double jitterX = math.sin(seedPhase + t * 8) * cell * 0.22;
        final double jitterY = math.cos(seedPhase * 1.4 + t * 7) * cell * 0.22;
        final Offset starCenter = Offset(
          padding + (col + 0.5) * cell + jitterX,
          padding + (row + 0.5) * cell + jitterY,
        );
        final Color color =
            _match3Colors[(row * 3 + col) % _match3Colors.length];
        canvas.drawCircle(
          starCenter,
          cell * (0.035 + 0.08 * (1 - local)),
          Paint()
            ..color = color.withValues(alpha: 0.8 * (1 - local))
            ..blendMode = BlendMode.plus,
        );
      }
    }
  }

  void _paintSpecialBirths(Canvas canvas, double t) {
    if (createdSpecials.isEmpty) return;
    final double local = ((t - 0.56) / 0.44).clamp(0.0, 1.0);
    if (local <= 0) return;
    final double fade = 1 - local;
    for (final MapEntry<int, Match3Gem> entry in createdSpecials.entries) {
      final Match3Gem gem = entry.value;
      final Offset center = _center(entry.key);
      final Color color = gem.isRainbow
          ? Colors.white
          : _match3Colors[gem.type % _match3Colors.length];
      final double radius = cell * (0.25 + 0.9 * local);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color.withValues(alpha: 0.7 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.11
          ..blendMode = BlendMode.plus,
      );
      canvas.drawCircle(
        center,
        cell * 0.28 * fade,
        Paint()
          ..color = color.withValues(alpha: 0.35 * fade)
          ..blendMode = BlendMode.plus,
      );
      for (var ray = 0; ray < 8; ray++) {
        final double angle =
            ray * math.pi / 4 + local * math.pi * 0.5 + entry.key * 0.4;
        final Offset direction = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(
          center + direction * cell * 0.3,
          center + direction * radius * (0.75 + 0.25 * fade),
          Paint()
            ..color = color.withValues(alpha: 0.65 * fade)
            ..strokeWidth = cell * 0.07
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus,
        );
      }
    }
  }

  void _paintFlash(Canvas canvas, double t) {
    final bool hasBigRun = runs.any(
      (Match3RunSnapshot run) => run.cells.length >= 4,
    );
    final bool hasRainbow = blasts.any(
      (Match3Blast blast) =>
          blast.kind == Match3BlastKind.rainbow ||
          blast.kind == Match3BlastKind.rainbowRainbow,
    );
    final double baseAlpha = hasRainbow ? 0.08 : (hasBigRun ? 0.34 : 0.2);
    final double alpha = baseAlpha * (1 - t);
    if (alpha <= 0) return;
    final Paint paint = Paint()..color = Colors.white.withValues(alpha: alpha);
    final Set<int> flashCells = <int>{...clearing};
    for (final Match3RunSnapshot run in runs) {
      if (run.cells.length >= 4) flashCells.addAll(run.cells);
    }
    for (final int index in flashCells) {
      final double row = (index ~/ Match3Game.size).toDouble();
      final double col = (index % Match3Game.size).toDouble();
      final Rect rect = Rect.fromLTWH(
        padding + col * cell + 3,
        padding + row * cell + 3,
        cell - 6,
        cell - 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.18)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Match3EffectsPainter oldDelegate) => true;
}
