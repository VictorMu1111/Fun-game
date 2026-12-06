import 'package:flutter/foundation.dart';

import '../random.dart';
import 'difficulty.dart';

enum Match3Special { none, rocketH, rocketV, bomb, rainbow }

/// 一顆寶石；type 為 -1 時代表彩虹寶石。
class Match3Gem {
  const Match3Gem(this.type, {this.special = Match3Special.none});

  final int type;
  final Match3Special special;

  bool get isRainbow => special == Match3Special.rainbow;

  Map<String, dynamic> toJson() => <String, dynamic>{
    't': type,
    's': special.index,
  };

  static Match3Gem? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final int? type = (raw['t'] as num?)?.toInt();
    final int special = (raw['s'] as num?)?.toInt() ?? 0;
    if (type == null || special < 0 || special >= Match3Special.values.length) {
      return null;
    }
    return Match3Gem(type, special: Match3Special.values[special]);
  }
}

enum Match3BlastKind { rocketH, rocketV, bomb, rainbow, rainbowRainbow }

/// 一輪消除中，盤面上完整的一條連線（給四消／五消光束動畫用）。
class Match3RunSnapshot {
  const Match3RunSnapshot({
    required this.cells,
    required this.horizontal,
    required this.type,
  });

  final List<int> cells;
  final bool horizontal;
  final int type;

  int get length => cells.length;
}

/// 特殊寶石觸發時的效果範圍。
class Match3Blast {
  const Match3Blast({
    required this.kind,
    required this.origin,
    required this.cells,
    this.type = -1,
  });

  final Match3BlastKind kind;
  final int origin;
  final Set<int> cells;

  /// 彩虹光束的目標顏色；-1 代表沒有單一顏色。
  final int type;
}

/// 一顆寶石從來源格掉到目的格；[from] 為 null 代表從盤面上方新生成。
class Match3Fall {
  const Match3Fall({required this.to, this.from, this.spawnDepth = 0});

  final int to;
  final int? from;
  final int spawnDepth;

  bool get isSpawn => from == null;
}

/// 一次連鎖的完整動畫資料。
class Match3TurnStep {
  const Match3TurnStep({
    required this.combo,
    required this.beforeClear,
    required this.afterClear,
    required this.afterFall,
    required this.runs,
    required this.cleared,
    required this.jellyBefore,
    required this.jellyAfter,
    required this.jellyCleared,
    required this.createdSpecials,
    required this.blasts,
    required this.falls,
    required this.scoreAfter,
  });

  final int combo;
  final List<Match3Gem?> beforeClear;
  final List<Match3Gem?> afterClear;
  final List<Match3Gem?> afterFall;
  final List<Match3RunSnapshot> runs;
  final Set<int> cleared;
  final Set<int> jellyBefore;
  final Set<int> jellyAfter;
  final Set<int> jellyCleared;
  final Map<int, Match3Gem> createdSpecials;
  final List<Match3Blast> blasts;
  final List<Match3Fall> falls;
  final int scoreAfter;
}

/// 一次交換的動畫腳本；不寫入存檔。
class Match3Turn {
  const Match3Turn({
    required this.first,
    required this.second,
    required this.valid,
    required this.before,
    required this.afterSwap,
    required this.steps,
    required this.shuffled,
    required this.jellyBefore,
  });

  final int first;
  final int second;
  final bool valid;
  final List<Match3Gem?> before;
  final List<Match3Gem?> afterSwap;
  final List<Match3TurnStep> steps;
  final bool shuffled;
  final Set<int> jellyBefore;
}

class Match3MoveResult {
  const Match3MoveResult({
    required this.valid,
    this.gained = 0,
    this.cascades = 0,
    this.shuffled = false,
    this.won = false,
    this.lost = false,
    this.turn,
  });

  final bool valid;
  final int gained;
  final int cascades;
  final bool shuffled;
  final bool won;
  final bool lost;
  final Match3Turn? turn;
}

class _Match3Run {
  const _Match3Run({
    required this.cells,
    required this.horizontal,
    required this.type,
  });

  final List<int> cells;
  final bool horizontal;
  final int type;

  int get length => cells.length;
}

class _ResolveOutcome {
  const _ResolveOutcome({required this.gained, required this.cascades});

  final int gained;
  final int cascades;
}

class _Reward {
  const _Reward(this.gem, this.priority);

  final Match3Gem gem;
  final int priority;
}

/// 一顆特殊寶石實際影響的格子與顏色（彩虹需要記住選中的顏色）。
class _SpecialEffectInfo {
  const _SpecialEffectInfo(this.cells, {this.type = -1});

  final Set<int> cells;
  final int type;
}

class _ClearInfo {
  _ClearInfo({
    required this.cleared,
    required this.jellyBefore,
    required this.jellyAfter,
    required this.jellyCleared,
    required this.createdSpecials,
    required this.blasts,
  });

  final Set<int> cleared;
  final Set<int> jellyBefore;
  final Set<int> jellyAfter;
  final Set<int> jellyCleared;
  final Map<int, Match3Gem> createdSpecials;
  final List<Match3Blast> blasts;
  int gained = 0;
}

/// 8×8 三消遊戲：交換、消除、連鎖、特殊寶石、果凍與收集目標。
class Match3Game extends ChangeNotifier {
  Match3Game._({
    required this.level,
    required this.difficultyId,
    required this.seed,
    required this.dailyKey,
    required this._board,
    required this._rng,
    required this._jelly,
    this._score = 0,
    this._collected = 0,
    this._movesRemaining = 0,
    this._elapsed = 0,
    this._shuffles = 0,
    this._paused = false,
    this._won = false,
    this._lost = false,
  });

  factory Match3Game.newGame({
    required Match3Level level,
    required String difficultyId,
    required int seed,
    String? dailyKey,
  }) {
    final game = Match3Game._(
      level: level,
      difficultyId: difficultyId,
      seed: seed,
      dailyKey: dailyKey,
      board: List<Match3Gem?>.filled(64, null),
      rng: SeededRandom(seed),
      jelly: _jellyPattern(level.jellyCount),
      movesRemaining: level.moves,
    );
    game._fillBoard();
    if (game._findMatched().isNotEmpty) game._shuffleBoard();
    game._shuffleIfDead();
    return game;
  }

  factory Match3Game.fromJson(Map<String, dynamic> json) {
    final dynamic rawLevel = json['level'];
    final Match3Level? parsedLevel = rawLevel is Map<String, dynamic>
        ? Match3Level.tryFromJson(rawLevel)
        : null;
    if (parsedLevel == null) {
      throw const FormatException('三消關卡資料不完整');
    }
    final dynamic rawBoard = json['board'];
    if (rawBoard is! List || rawBoard.length != 64) {
      throw const FormatException('三消盤面資料不完整');
    }
    final List<Match3Gem?> board = <Match3Gem?>[];
    for (final dynamic raw in rawBoard) {
      if (raw == null) {
        board.add(null);
      } else {
        final Match3Gem? gem = Match3Gem.tryFromJson(raw);
        if (gem == null) throw const FormatException('三消盤面包含無效寶石');
        board.add(gem);
      }
    }
    final dynamic rawJelly = json['jelly'];
    final Set<int> jelly = rawJelly is List
        ? <int>{
            for (final dynamic value in rawJelly)
              if (value is num) value.toInt(),
          }
        : _jellyPattern(parsedLevel.jellyCount);
    final int seed = (json['seed'] as num?)?.toInt() ?? 0;
    final Match3Game game = Match3Game._(
      level: parsedLevel,
      difficultyId: json['difficultyId'] as String? ?? 'campaign',
      seed: seed,
      dailyKey: json['dailyKey'] as String?,
      board: board,
      rng: SeededRandom.fromState((json['rngState'] as num?)?.toInt() ?? seed),
      jelly: jelly,
      score: (json['score'] as num?)?.toInt() ?? 0,
      collected: (json['collected'] as num?)?.toInt() ?? 0,
      movesRemaining:
          (json['movesRemaining'] as num?)?.toInt() ?? parsedLevel.moves,
      elapsed: (json['elapsed'] as num?)?.toInt() ?? 0,
      shuffles: (json['shuffles'] as num?)?.toInt() ?? 0,
      paused: json['paused'] as bool? ?? false,
      won: json['won'] as bool? ?? false,
      lost: json['lost'] as bool? ?? false,
    );
    if (!game.completed) game._shuffleIfDead();
    return game;
  }

  static const int size = 8;

  final Match3Level level;
  final String difficultyId;
  final int seed;
  final String? dailyKey;

  final List<Match3Gem?> _board;
  final Set<int> _jelly;
  final Set<Match3Special> _createdSpecials = <Match3Special>{};
  final SeededRandom _rng;

  int _score;
  int _collected;
  int _movesRemaining;
  int _elapsed;
  int _shuffles;
  bool _paused;
  bool _won;
  bool _lost;

  List<Match3Gem?> get board => List<Match3Gem?>.unmodifiable(_board);
  int get score => _score;
  int get collected => _collected;
  int get movesRemaining => _movesRemaining;
  int get elapsed => _elapsed;
  int get shuffles => _shuffles;
  bool get paused => _paused;
  bool get won => _won;
  bool get lost => _lost;
  bool get completed => _won || _lost;

  int get jellyTotal => _jellyPattern(level.jellyCount).length;
  int get jellyRemaining => _jelly.length;
  bool jellyAt(int index) => _jelly.contains(index);

  /// 這局曾生成過的特殊寶石種類（測試與成就判斷用）。
  Set<Match3Special> get createdSpecials =>
      Set<Match3Special>.unmodifiable(_createdSpecials);

  bool get objectivesComplete =>
      _score >= level.targetScore &&
      (!level.hasCollection || _collected >= level.collectCount) &&
      jellyRemaining == 0;

  Match3Gem? gemAt(int index) => _board[index];

  void tick() {
    if (_paused || completed) return;
    _elapsed++;
    notifyListeners();
  }

  void togglePause() {
    if (completed) return;
    _paused = !_paused;
    notifyListeners();
  }

  static Set<int> _jellyPattern(int count) {
    final Set<int> result = <int>{};
    for (var i = 0; i < count && i < size * size; i++) {
      final int row = size - 1 - (i ~/ size);
      final int col = i % size;
      result.add(row * size + col);
    }
    return result;
  }

  /// 交換兩個相鄰寶石；無效交換不會消耗步數。
  Match3MoveResult swap(int first, int second) {
    if (_paused || completed) {
      return const Match3MoveResult(valid: false);
    }
    if (first < 0 || first >= 64 || second < 0 || second >= 64) {
      return const Match3MoveResult(valid: false);
    }
    final Match3Gem? firstGem = _board[first];
    final Match3Gem? secondGem = _board[second];
    if (firstGem == null || secondGem == null || !_areAdjacent(first, second)) {
      return const Match3MoveResult(valid: false);
    }

    final List<Match3Gem?> beforeSwap = _snapshotBoard();
    final Set<int> jellyBefore = Set<int>.of(_jelly);
    _swapCells(first, second);
    final bool matched = _findMatched().isNotEmpty;
    final bool rainbow = firstGem.isRainbow || secondGem.isRainbow;
    final bool specialSwap =
        firstGem.special != Match3Special.none ||
        secondGem.special != Match3Special.none;
    if (!matched && !rainbow && !specialSwap) {
      final List<Match3Gem?> afterSwap = _snapshotBoard();
      _swapCells(first, second);
      return Match3MoveResult(
        valid: false,
        turn: Match3Turn(
          first: first,
          second: second,
          valid: false,
          before: beforeSwap,
          afterSwap: afterSwap,
          steps: const <Match3TurnStep>[],
          shuffled: false,
          jellyBefore: jellyBefore,
        ),
      );
    }

    _movesRemaining--;
    var gained = 0;
    var cascades = 0;
    final List<Match3TurnStep> steps = <Match3TurnStep>[];
    final List<Match3Gem?> afterSwap = _snapshotBoard();

    if (rainbow || !matched) {
      final List<_Match3Run> runs = _findRuns();
      final bool doubleRainbow = firstGem.isRainbow && secondGem.isRainbow;
      final Set<int> initial = rainbow
          ? _rainbowSwapClear(firstGem, secondGem)
          : <int>{
              first,
              second,
              ..._specialEffectFor(first).cells,
              ..._specialEffectFor(second).cells,
            };
      // 彩虹互換指定顏色後，盤面上被掃到的其他彩虹寶石也套用同一個
      // 顏色，避免它們各自再抽一次顏色而連鎖清掉整個盤面。
      Map<int, _SpecialEffectInfo>? overrides;
      if (rainbow && !doubleRainbow) {
        final int targetType = firstGem.isRainbow
            ? secondGem.type
            : firstGem.type;
        overrides = <int, _SpecialEffectInfo>{};
        for (var index = 0; index < size * size; index++) {
          if (initial.contains(index) && (_board[index]?.isRainbow ?? false)) {
            overrides[index] = _SpecialEffectInfo(initial, type: targetType);
          }
        }
      }
      final _ClearInfo info = _clearCells(
        initial,
        -1,
        1,
        runs: runs,
        effectOverrides: overrides,
      );
      if (doubleRainbow) {
        // 兩顆彩虹互換時，取代兩個較弱的單彩虹爆炸，給盤面一個完整事件。
        // 這裡只調整動畫事件，不重跑任何隨機數，種子與存檔結果維持不變。
        info.blasts.removeWhere(
          (Match3Blast blast) => blast.kind == Match3BlastKind.rainbow,
        );
        info.blasts.add(
          Match3Blast(
            kind: Match3BlastKind.rainbowRainbow,
            origin: second,
            cells: Set<int>.unmodifiable(<int>{
              for (var index = 0; index < size * size; index++) index,
            }),
          ),
        );
      }
      final List<Match3Gem?> afterClear = _snapshotBoard();
      final List<Match3Fall> falls = _collapse();
      final List<Match3Gem?> afterFall = _snapshotBoard();
      gained += info.gained;
      steps.add(
        Match3TurnStep(
          combo: 1,
          beforeClear: afterSwap,
          afterClear: afterClear,
          afterFall: afterFall,
          runs: _runSnapshots(runs),
          cleared: Set<int>.unmodifiable(info.cleared),
          jellyBefore: Set<int>.unmodifiable(info.jellyBefore),
          jellyAfter: Set<int>.unmodifiable(info.jellyAfter),
          jellyCleared: Set<int>.unmodifiable(info.jellyCleared),
          createdSpecials: Map<int, Match3Gem>.unmodifiable(
            info.createdSpecials,
          ),
          blasts: List<Match3Blast>.unmodifiable(info.blasts),
          falls: List<Match3Fall>.unmodifiable(falls),
          scoreAfter: _score + gained,
        ),
      );
      cascades = 1;
      final _ResolveOutcome outcome = _resolveBoard(
        preferredIndex: -1,
        startingCombo: 2,
        steps: steps,
        startingScore: _score + gained,
      );
      gained += outcome.gained;
      cascades += outcome.cascades;
    } else {
      final _ResolveOutcome outcome = _resolveBoard(
        preferredIndex: second,
        startingCombo: 1,
        steps: steps,
      );
      gained += outcome.gained;
      cascades += outcome.cascades;
    }

    _score += gained;
    final bool shuffled = _shuffleIfDead();
    _finishIfNeeded();
    notifyListeners();
    return Match3MoveResult(
      valid: true,
      gained: gained,
      cascades: cascades,
      shuffled: shuffled,
      won: _won,
      lost: _lost,
      turn: Match3Turn(
        first: first,
        second: second,
        valid: true,
        before: beforeSwap,
        afterSwap: afterSwap,
        steps: List<Match3TurnStep>.unmodifiable(steps),
        shuffled: shuffled,
        jellyBefore: jellyBefore,
      ),
    );
  }

  /// 目前盤面上所有可消除的格子（測試與提示用）。
  Set<int> findMatches() => _findMatched();

  /// 是否還有合法交換；彩虹寶石在手時永遠有。
  bool get hasPossibleMove {
    for (final Match3Gem? gem in _board) {
      if (gem != null && gem.isRainbow) return true;
    }
    for (var index = 0; index < 64; index++) {
      final int col = index % size;
      if (col + 1 < size && _swapCreatesMatch(index, index + 1)) return true;
      if (index + size < 64 && _swapCreatesMatch(index, index + size)) {
        return true;
      }
    }
    return false;
  }

  bool _swapCreatesMatch(int first, int second) {
    _swapCells(first, second);
    final bool result = _findMatched().isNotEmpty;
    _swapCells(first, second);
    return result;
  }

  bool _areAdjacent(int first, int second) {
    final int rowA = first ~/ size;
    final int colA = first % size;
    final int rowB = second ~/ size;
    final int colB = second % size;
    return (rowA == rowB && (colA - colB).abs() == 1) ||
        (colA == colB && (rowA - rowB).abs() == 1);
  }

  void _swapCells(int first, int second) {
    final Match3Gem? temp = _board[first];
    _board[first] = _board[second];
    _board[second] = temp;
  }

  bool _shuffleIfDead() {
    if (hasPossibleMove) return false;
    _shuffleBoard();
    return true;
  }

  void _finishIfNeeded() {
    if (objectivesComplete) {
      _won = true;
      _lost = false;
    } else if (_movesRemaining <= 0) {
      _lost = true;
      _won = false;
    }
  }

  _ResolveOutcome _resolveBoard({
    required int preferredIndex,
    int startingCombo = 1,
    List<Match3TurnStep>? steps,
    int? startingScore,
  }) {
    var gained = 0;
    var cascades = 0;
    var combo = startingCombo;
    var guard = 0;
    var scoreCursor = startingScore ?? _score;
    while (guard++ < 100) {
      final List<_Match3Run> runs = _findRuns();
      final Set<int> matched = <int>{
        for (final _Match3Run run in runs) ...run.cells,
      };
      if (matched.isEmpty) break;
      cascades++;
      final List<Match3Gem?> beforeClear = _snapshotBoard();
      final _ClearInfo info = _clearCells(
        matched,
        cascades == 1 ? preferredIndex : -1,
        combo,
        runs: runs,
      );
      final List<Match3Gem?> afterClear = _snapshotBoard();
      final List<Match3Fall> falls = _collapse();
      final List<Match3Gem?> afterFall = _snapshotBoard();
      gained += info.gained;
      scoreCursor += info.gained;
      steps?.add(
        Match3TurnStep(
          combo: combo,
          beforeClear: beforeClear,
          afterClear: afterClear,
          afterFall: afterFall,
          runs: _runSnapshots(runs),
          cleared: Set<int>.unmodifiable(info.cleared),
          jellyBefore: Set<int>.unmodifiable(info.jellyBefore),
          jellyAfter: Set<int>.unmodifiable(info.jellyAfter),
          jellyCleared: Set<int>.unmodifiable(info.jellyCleared),
          createdSpecials: Map<int, Match3Gem>.unmodifiable(
            info.createdSpecials,
          ),
          blasts: List<Match3Blast>.unmodifiable(info.blasts),
          falls: List<Match3Fall>.unmodifiable(falls),
          scoreAfter: scoreCursor,
        ),
      );
      combo++;
    }
    return _ResolveOutcome(gained: gained, cascades: cascades);
  }

  Set<int> _findMatched() {
    final Set<int> result = <int>{};
    for (final _Match3Run run in _findRuns()) {
      result.addAll(run.cells);
    }
    return result;
  }

  List<_Match3Run> _findRuns() {
    final List<_Match3Run> runs = <_Match3Run>[];
    for (var row = 0; row < size; row++) {
      var start = 0;
      while (start < size) {
        final int index = row * size + start;
        final int type = _board[index]?.type ?? -1;
        var end = start + 1;
        if (type >= 0) {
          while (end < size && (_board[row * size + end]?.type ?? -1) == type) {
            end++;
          }
        }
        if (type >= 0 && end - start >= 3) {
          runs.add(
            _Match3Run(
              cells: <int>[
                for (var col = start; col < end; col++) row * size + col,
              ],
              horizontal: true,
              type: type,
            ),
          );
        }
        start = end;
      }
    }
    for (var col = 0; col < size; col++) {
      var start = 0;
      while (start < size) {
        final int index = start * size + col;
        final int type = _board[index]?.type ?? -1;
        var end = start + 1;
        if (type >= 0) {
          while (end < size && (_board[end * size + col]?.type ?? -1) == type) {
            end++;
          }
        }
        if (type >= 0 && end - start >= 3) {
          runs.add(
            _Match3Run(
              cells: <int>[
                for (var row = start; row < end; row++) row * size + col,
              ],
              horizontal: false,
              type: type,
            ),
          );
        }
        start = end;
      }
    }
    return runs;
  }

  _ClearInfo _clearCells(
    Set<int> matched,
    int preferred,
    int combo, {
    List<_Match3Run>? runs,
    Map<int, _SpecialEffectInfo>? effectOverrides,
  }) {
    final List<_Match3Run> runList = runs ?? _findRuns();
    final Map<int, _Reward> rewards = _specialRewards(runList, preferred);
    final Set<int> clear = matched.difference(rewards.keys.toSet());
    final Set<int> jellyBefore = Set<int>.of(_jelly);
    final Set<int> jellyCleared = <int>{};
    final List<Match3Blast> blasts = <Match3Blast>[];
    final List<int> queue = clear.toList();
    final Set<int> visited = <int>{};
    while (queue.isNotEmpty) {
      final int index = queue.removeLast();
      if (!visited.add(index) || rewards.containsKey(index)) continue;
      final Match3Gem? gem = _board[index];
      if (gem == null) continue;
      if (gem.special != Match3Special.none) {
        final _SpecialEffectInfo effect =
            effectOverrides?[index] ?? _specialEffectFor(index);
        if (effect.cells.isEmpty) continue;
        blasts.add(
          Match3Blast(
            kind: _blastKind(gem.special),
            origin: index,
            cells: Set<int>.unmodifiable(effect.cells),
            type: effect.type,
          ),
        );
        // 特殊寶石是真的把範圍內的寶石消掉，而不是只播放動畫。
        for (final int affectedIndex in effect.cells) {
          if (!rewards.containsKey(affectedIndex)) clear.add(affectedIndex);
          if (!visited.contains(affectedIndex)) queue.add(affectedIndex);
        }
      }
    }
    clear.removeAll(rewards.keys);

    var gained = 0;
    for (final int index in clear) {
      final Match3Gem? gem = _board[index];
      if (gem == null) continue;
      if (gem.special != Match3Special.none) gained += 15 * combo;
      gained += 10 * combo;
      if (_jelly.remove(index)) {
        gained += 25;
        jellyCleared.add(index);
      }
      if (level.hasCollection && gem.type == level.collectType) {
        _collected++;
      }
      _board[index] = null;
    }
    final Map<int, Match3Gem> createdSpecials = <int, Match3Gem>{};
    for (final MapEntry<int, _Reward> entry in rewards.entries) {
      _board[entry.key] = entry.value.gem;
      createdSpecials[entry.key] = entry.value.gem;
      if (entry.value.gem.special != Match3Special.none) {
        _createdSpecials.add(entry.value.gem.special);
      }
      gained += 20 * combo;
    }
    final _ClearInfo info = _ClearInfo(
      cleared: clear,
      jellyBefore: jellyBefore,
      jellyAfter: Set<int>.of(_jelly),
      jellyCleared: jellyCleared,
      createdSpecials: createdSpecials,
      blasts: blasts,
    );
    info.gained = gained;
    return info;
  }

  Match3BlastKind _blastKind(Match3Special special) {
    switch (special) {
      case Match3Special.rocketH:
        return Match3BlastKind.rocketH;
      case Match3Special.rocketV:
        return Match3BlastKind.rocketV;
      case Match3Special.bomb:
        return Match3BlastKind.bomb;
      case Match3Special.rainbow:
        return Match3BlastKind.rainbow;
      case Match3Special.none:
        return Match3BlastKind.bomb;
    }
  }

  Map<int, _Reward> _specialRewards(List<_Match3Run> runs, int preferred) {
    final Map<int, _Reward> rewards = <int, _Reward>{};
    void add(int position, Match3Gem gem, int priority) {
      final _Reward? current = rewards[position];
      if (current == null || priority > current.priority) {
        rewards[position] = _Reward(gem, priority);
      }
    }

    final List<_Match3Run> horizontal = runs
        .where((_Match3Run run) => run.horizontal)
        .toList();
    final List<_Match3Run> vertical = runs
        .where((_Match3Run run) => !run.horizontal)
        .toList();
    for (final _Match3Run h in horizontal) {
      for (final _Match3Run v in vertical) {
        final Set<int> overlap = h.cells.toSet().intersection(v.cells.toSet());
        if (overlap.isEmpty) continue;
        final int position = overlap.contains(preferred)
            ? preferred
            : overlap.first;
        add(position, Match3Gem(h.type, special: Match3Special.bomb), 4);
      }
    }

    for (final _Match3Run run in runs) {
      if (run.length >= 5) {
        add(
          _rewardPosition(run, preferred),
          const Match3Gem(-1, special: Match3Special.rainbow),
          3,
        );
      } else if (run.length == 4) {
        add(
          _rewardPosition(run, preferred),
          Match3Gem(
            run.type,
            special: run.horizontal
                ? Match3Special.rocketH
                : Match3Special.rocketV,
          ),
          2,
        );
      }
    }
    return rewards;
  }

  int _rewardPosition(_Match3Run run, int preferred) {
    if (preferred >= 0 && run.cells.contains(preferred)) return preferred;
    return run.cells[run.cells.length ~/ 2];
  }

  _SpecialEffectInfo _specialEffectFor(int index) {
    final Match3Gem? gem = _board[index];
    if (gem == null) return const _SpecialEffectInfo(<int>{});
    final int row = index ~/ size;
    final int col = index % size;
    switch (gem.special) {
      case Match3Special.none:
        return const _SpecialEffectInfo(<int>{});
      case Match3Special.rocketH:
        return _SpecialEffectInfo(<int>{
          for (var c = 0; c < size; c++) row * size + c,
        }, type: gem.type);
      case Match3Special.rocketV:
        return _SpecialEffectInfo(<int>{
          for (var r = 0; r < size; r++) r * size + col,
        }, type: gem.type);
      case Match3Special.bomb:
        return _SpecialEffectInfo(<int>{
          for (
            var r = (row - 1).clamp(0, size - 1).toInt();
            r <= (row + 1).clamp(0, size - 1).toInt();
            r++
          )
            for (
              var c = (col - 1).clamp(0, size - 1).toInt();
              c <= (col + 1).clamp(0, size - 1).toInt();
              c++
            )
              r * size + c,
        }, type: gem.type);
      case Match3Special.rainbow:
        final int targetType = _rng.nextInt(level.gemTypes);
        return _SpecialEffectInfo(<int>{
          index,
          for (var i = 0; i < 64; i++)
            if (_board[i]?.type == targetType) i,
        }, type: targetType);
    }
  }

  Set<int> _rainbowSwapClear(Match3Gem firstGem, Match3Gem secondGem) {
    final Set<int> result = <int>{};
    if (firstGem.isRainbow && secondGem.isRainbow) {
      return <int>{for (var i = 0; i < 64; i++) i};
    }
    final int targetType = firstGem.isRainbow ? secondGem.type : firstGem.type;
    for (var i = 0; i < 64; i++) {
      final Match3Gem? gem = _board[i];
      if (gem == null) continue;
      if (gem.type == targetType || gem.isRainbow) result.add(i);
    }
    return result;
  }

  List<Match3Gem?> _snapshotBoard() => List<Match3Gem?>.unmodifiable(_board);

  List<Match3RunSnapshot> _runSnapshots(List<_Match3Run> runs) {
    return List<Match3RunSnapshot>.unmodifiable(
      runs.map(
        (_Match3Run run) => Match3RunSnapshot(
          cells: List<int>.unmodifiable(run.cells),
          horizontal: run.horizontal,
          type: run.type,
        ),
      ),
    );
  }

  List<Match3Fall> _collapse() {
    final List<Match3Fall> falls = <Match3Fall>[];
    for (var col = 0; col < size; col++) {
      final List<Match3Gem> column = <Match3Gem>[];
      final List<int> sourceRows = <int>[];
      for (var row = size - 1; row >= 0; row--) {
        final Match3Gem? gem = _board[row * size + col];
        if (gem != null) {
          column.add(gem);
          sourceRows.add(row);
        }
      }
      var spawnDepth = 0;
      for (var row = size - 1; row >= 0; row--) {
        final int offset = size - 1 - row;
        final int index = row * size + col;
        if (offset < column.length) {
          _board[index] = column[offset];
          falls.add(
            Match3Fall(to: index, from: sourceRows[offset] * size + col),
          );
        } else {
          _board[index] = _newGem();
          falls.add(Match3Fall(to: index, spawnDepth: spawnDepth++));
        }
      }
    }
    return falls;
  }

  Match3Gem _newGem() => Match3Gem(_rng.nextInt(level.gemTypes));

  void _fillBoard() {
    for (var index = 0; index < 64; index++) {
      var type = 0;
      var attempts = 0;
      do {
        type = _rng.nextInt(level.gemTypes);
        attempts++;
      } while (_wouldMatchAt(index, type) && attempts < 40);
      _board[index] = Match3Gem(type);
    }
  }

  bool _wouldMatchAt(int index, int type) {
    final int row = index ~/ size;
    final int col = index % size;
    if (col >= 2 &&
        _board[index - 1]?.type == type &&
        _board[index - 2]?.type == type) {
      return true;
    }
    if (row >= 2 &&
        _board[index - size]?.type == type &&
        _board[index - size * 2]?.type == type) {
      return true;
    }
    return false;
  }

  void _shuffleBoard() {
    final List<Match3Gem> gems = <Match3Gem>[
      for (final Match3Gem? gem in _board) ?gem,
    ];
    for (var attempt = 0; attempt < 200; attempt++) {
      for (var i = gems.length - 1; i > 0; i--) {
        final int j = _rng.nextInt(i + 1);
        final Match3Gem temp = gems[i];
        gems[i] = gems[j];
        gems[j] = temp;
      }
      var cursor = 0;
      for (var i = 0; i < 64; i++) {
        if (_board[i] != null) {
          _board[i] = gems[cursor++];
        }
      }
      if (_findMatched().isEmpty && hasPossibleMove) {
        _shuffles++;
        return;
      }
    }
    _board.fillRange(0, 64, null);
    _fillBoard();
    _shuffles++;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'level': level.toJson(),
    'difficultyId': difficultyId,
    'seed': seed,
    'rngState': _rng.state,
    'dailyKey': dailyKey,
    'board': <Map<String, dynamic>?>[
      for (final Match3Gem? gem in _board) gem?.toJson(),
    ],
    'jelly': _jelly.toList()..sort(),
    'score': _score,
    'collected': _collected,
    'movesRemaining': _movesRemaining,
    'elapsed': _elapsed,
    'shuffles': _shuffles,
    'paused': _paused,
    'won': _won,
    'lost': _lost,
  };

  /// 測試用：載入指定盤面，驗證消除與特殊寶石規則。
  @visibleForTesting
  void loadBoardForTesting(List<Match3Gem?> cells, {Set<int>? jelly}) {
    if (cells.length != 64) {
      throw ArgumentError('盤面必須是 8×8');
    }
    for (var i = 0; i < cells.length; i++) {
      _board[i] = cells[i];
    }
    if (jelly != null) {
      _jelly
        ..clear()
        ..addAll(jelly);
    }
    notifyListeners();
  }
}
