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
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  List<Match3Gem?> _displayBoard = const <Match3Gem?>[];
  List<Match3Gem?> _fallBoard = const <Match3Gem?>[];
  Set<int> _clearing = <int>{};
  Set<int> _jelly = <int>{};
  Set<int> _jellyCleared = <int>{};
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
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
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
    super.dispose();
  }

  void _syncJelly() {
    _jelly = <int>{
      for (var index = 0; index < Match3Game.size * Match3Game.size; index++)
        if (widget.game.jellyAt(index)) index,
    };
  }

  void _resetVisuals() {
    _phase = _BoardPhase.idle;
    _clearing = <int>{};
    _jellyCleared = <int>{};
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
    setState(() {
      _animating = false;
      _phase = _BoardPhase.idle;
      _displayBoard = widget.game.board;
      _fallBoard = _displayBoard;
      _clearing = <int>{};
      _jellyCleared = <int>{};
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
            color: hasJelly
                ? const Color(0xFF81D4FA).withValues(alpha: 0.45 * jellyFade)
                : scheme.surface.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(9),
            border: selected
                ? Border.all(color: scheme.primary, width: 2.5)
                : null,
          ),
          child: hasJelly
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
                    child: _gemBody(
                      visual.gem,
                      _match3Color(visual.gem, scheme),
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
              onTap: widget.enabled && !_animating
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

  Widget _gemBody(Match3Gem gem, Color color) {
    if (gem.isRainbow) {
      return Container(
        margin: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: <Color>[
              Color(0xFFE53935),
              Color(0xFFFDD835),
              Color(0xFF43A047),
              Color(0xFF1E88E5),
              Color(0xFF8E24AA),
              Color(0xFFE53935),
            ],
          ),
        ),
        child: const Center(
          child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
        ),
      );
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
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: Icon(
              icon,
              color: Colors.white.withValues(alpha: 0.9),
              size: 18,
            ),
          ),
          if (gem.special != Match3Special.none)
            Center(
              child: Icon(
                _specialIcon(gem.special),
                color: Colors.white,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  IconData _specialIcon(Match3Special special) => switch (special) {
    Match3Special.none => Icons.circle,
    Match3Special.rocketH => Icons.swap_horiz,
    Match3Special.rocketV => Icons.swap_vert,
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
  });

  final _BoardPhase phase;
  final double progress;
  final double cell;
  final double padding;
  final List<Match3RunSnapshot> runs;
  final List<Match3Blast> blasts;
  final Set<int> clearing;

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
        for (var index = 0; index < run.cells.length; index++) {
          final double hit = (sweep * run.cells.length - index).clamp(0.0, 1.0);
          if (hit <= 0) continue;
          final Offset center = _center(run.cells[index]);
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
          final Paint beam = Paint()
            ..color = Colors.white.withValues(alpha: 0.75 * (1 - t))
            ..strokeWidth = cell * 0.34
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus;
          final Offset left = Offset(padding + cell * 0.5, origin.dy);
          final Offset right = Offset(
            padding + cell * (Match3Game.size - 0.5),
            origin.dy,
          );
          canvas.drawLine(
            Offset.lerp(origin, left, reveal)!,
            Offset.lerp(origin, right, reveal)!,
            beam,
          );
        case Match3BlastKind.rocketV:
          final Paint beam = Paint()
            ..color = Colors.white.withValues(alpha: 0.75 * (1 - t))
            ..strokeWidth = cell * 0.34
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.plus;
          final Offset top = Offset(origin.dx, padding + cell * 0.5);
          final Offset bottom = Offset(
            origin.dx,
            padding + cell * (Match3Game.size - 0.5),
          );
          canvas.drawLine(
            Offset.lerp(origin, top, reveal)!,
            Offset.lerp(origin, bottom, reveal)!,
            beam,
          );
        case Match3BlastKind.bomb:
          final Paint ring = Paint()
            ..color = const Color(0xFFFFB74D).withValues(alpha: 0.8 * (1 - t))
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.22;
          canvas.drawCircle(origin, cell * 1.7 * reveal, ring);
          final Paint core = Paint()
            ..color = Colors.white.withValues(alpha: 0.35 * (1 - t))
            ..style = PaintingStyle.fill;
          canvas.drawCircle(origin, cell * 1.1 * reveal, core);
        case Match3BlastKind.rainbow:
          final Paint flash = Paint()
            ..color = Colors.white.withValues(alpha: 0.26 * (1 - t))
            ..style = PaintingStyle.fill;
          canvas.drawRect(canvas.getLocalClipBounds(), flash);
          final Paint ring = Paint()
            ..color = Colors.white.withValues(alpha: 0.7 * (1 - t))
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.3;
          canvas.drawCircle(origin, cell * 7.5 * reveal, ring);
        case Match3BlastKind.rainbowRainbow:
          _paintRainbowRainbow(canvas, canvasSize, origin, t);
      }
    }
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

  void _paintFlash(Canvas canvas, double t) {
    final bool hasBigRun = runs.any(
      (Match3RunSnapshot run) => run.cells.length >= 4,
    );
    final double alpha = (hasBigRun ? 0.34 : 0.2) * (1 - t);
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
