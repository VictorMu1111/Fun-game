import 'package:flutter/foundation.dart';

import '../random.dart';
import 'difficulty.dart';

enum MoveDirection { up, down, left, right }

/// 一次移動的結果，讓 UI 可以顯示得分與新方塊。
class Game2048MoveResult {
  const Game2048MoveResult({
    required this.moved,
    this.gained = 0,
    this.spawnedIndex = -1,
    this.spawnedValue = 0,
    this.won = false,
    this.lost = false,
  });

  final bool moved;
  final int gained;
  final int spawnedIndex;
  final int spawnedValue;
  final bool won;
  final bool lost;
}

/// 標準 2048：4×4（或 5×5）盤面、相同數字合併、每次有效移動生成一個新方塊。
class Game2048Game extends ChangeNotifier {
  Game2048Game._({
    required this.difficulty,
    required this.seed,
    required this.dailyKey,
    required this._cells,
    required this._rng,
    this._score = 0,
    this._elapsed = 0,
    this._moves = 0,
    this._paused = false,
    this._won = false,
    this._lost = false,
    this._continuedAfterWin = false,
  });

  /// 開新局：先放兩個方塊。
  factory Game2048Game.newGame({
    required Game2048Difficulty difficulty,
    required int seed,
    String? dailyKey,
  }) {
    final game = Game2048Game._(
      difficulty: difficulty,
      seed: seed,
      dailyKey: dailyKey,
      cells: List<int>.filled(difficulty.size * difficulty.size, 0),
      rng: SeededRandom(seed),
    );
    game._spawnTile();
    game._spawnTile();
    return game;
  }

  factory Game2048Game.fromJson(Map<String, dynamic> json) {
    final Game2048Difficulty difficulty = Game2048Difficulty.fromId(
      json['difficultyId'] as String?,
    );
    final int size = (json['size'] as num?)?.toInt() ?? difficulty.size;
    if (size != difficulty.size) {
      throw const FormatException('2048 盤面大小與難度不符');
    }
    final dynamic rawCells = json['cells'];
    if (rawCells is! List || rawCells.length != size * size) {
      throw const FormatException('2048 盤面資料不完整');
    }
    final List<int> cells = <int>[];
    for (final dynamic raw in rawCells) {
      final int? value = (raw as num?)?.toInt();
      if (value == null || value < 0 || (value != 0 && !_isPowerOfTwo(value))) {
        throw const FormatException('2048 盤面包含無效數字');
      }
      cells.add(value);
    }

    final int seed = (json['seed'] as num?)?.toInt() ?? 0;
    final int rngState = (json['rngState'] as num?)?.toInt() ?? seed;
    final bool won = json['won'] as bool? ?? false;
    final bool lost = json['lost'] as bool? ?? false;
    final Game2048Game game = Game2048Game._(
      difficulty: difficulty,
      seed: seed,
      dailyKey: json['dailyKey'] as String?,
      cells: cells,
      rng: SeededRandom.fromState(rngState),
      score: (json['score'] as num?)?.toInt() ?? 0,
      elapsed: (json['elapsed'] as num?)?.toInt() ?? 0,
      moves: (json['moves'] as num?)?.toInt() ?? 0,
      paused: json['paused'] as bool? ?? false,
      won: won,
      lost: lost,
      continuedAfterWin: json['continuedAfterWin'] as bool? ?? false,
    );
    if (!game._won && game.bestTile >= difficulty.targetTile) {
      game._won = true;
    }
    if (!game.canMove) game._lost = true;
    return game;
  }

  final Game2048Difficulty difficulty;
  final int seed;
  final String? dailyKey;

  final List<int> _cells;
  SeededRandom _rng;

  int _score;
  int _elapsed;
  int _moves;
  bool _paused;
  bool _won;
  bool _lost;
  bool _continuedAfterWin;

  int get size => difficulty.size;
  int get score => _score;
  int get elapsed => _elapsed;
  int get moves => _moves;
  bool get paused => _paused;
  bool get won => _won;
  bool get lost => _lost;
  bool get continuedAfterWin => _continuedAfterWin;
  bool get completed => (_won && !_continuedAfterWin) || _lost;

  /// 達標後繼續玩：保留遊戲與分數，直到盤面真的無法移動。
  void continueAfterWin() {
    if (!_won || _lost || _continuedAfterWin) return;
    _continuedAfterWin = true;
    notifyListeners();
  }

  List<int> get cells => List<int>.unmodifiable(_cells);

  int get bestTile {
    var best = 0;
    for (final int value in _cells) {
      if (value > best) best = value;
    }
    return best;
  }

  int get emptyCount => _cells.where((int value) => value == 0).length;

  int cellAt(int index) => _cells[index];

  bool get canMove {
    if (emptyCount > 0) return true;
    for (var row = 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        final int value = _cells[row * size + col];
        if (col + 1 < size && value == _cells[row * size + col + 1]) {
          return true;
        }
        if (row + 1 < size && value == _cells[(row + 1) * size + col]) {
          return true;
        }
      }
    }
    return false;
  }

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

  /// 往指定方向移動；無效移動不會生成方塊，也不會扣步數。
  Game2048MoveResult move(MoveDirection direction) {
    if (_paused || completed) {
      return const Game2048MoveResult(moved: false);
    }

    final List<int> before = List<int>.of(_cells);
    var gained = 0;
    for (final List<int> line in _linesFor(direction)) {
      gained += _mergeLine(line);
    }
    if (listEquals(before, _cells)) {
      return const Game2048MoveResult(moved: false);
    }

    _score += gained;
    _moves++;
    final _SpawnResult spawn = _spawnTile();

    if (bestTile >= difficulty.targetTile) {
      _won = true;
    }
    if (!canMove) _lost = true;

    notifyListeners();
    return Game2048MoveResult(
      moved: true,
      gained: gained,
      spawnedIndex: spawn.index,
      spawnedValue: spawn.value,
      won: _won,
      lost: _lost,
    );
  }

  List<List<int>> _linesFor(MoveDirection direction) {
    final List<List<int>> lines = <List<int>>[];
    for (var outer = 0; outer < size; outer++) {
      final List<int> line = <int>[];
      for (var inner = 0; inner < size; inner++) {
        final int index;
        switch (direction) {
          case MoveDirection.left:
            index = outer * size + inner;
          case MoveDirection.right:
            index = outer * size + (size - 1 - inner);
          case MoveDirection.up:
            index = inner * size + outer;
          case MoveDirection.down:
            index = (size - 1 - inner) * size + outer;
        }
        line.add(index);
      }
      lines.add(line);
    }
    return lines;
  }

  int _mergeLine(List<int> indices) {
    final List<int> values = <int>[
      for (final int index in indices)
        if (_cells[index] != 0) _cells[index],
    ];
    final List<int> merged = <int>[];
    var gained = 0;
    var i = 0;
    while (i < values.length) {
      if (i + 1 < values.length && values[i] == values[i + 1]) {
        final int value = values[i] * 2;
        merged.add(value);
        gained += value;
        i += 2;
      } else {
        merged.add(values[i]);
        i++;
      }
    }
    for (var j = 0; j < indices.length; j++) {
      _cells[indices[j]] = j < merged.length ? merged[j] : 0;
    }
    return gained;
  }

  _SpawnResult _spawnTile() {
    final List<int> empty = <int>[];
    for (var i = 0; i < _cells.length; i++) {
      if (_cells[i] == 0) empty.add(i);
    }
    if (empty.isEmpty) return const _SpawnResult(index: -1, value: 0);
    final int index = empty[_rng.nextInt(empty.length)];
    final int value = _rng.nextInt(100) < difficulty.spawnFourPercent ? 4 : 2;
    _cells[index] = value;
    return _SpawnResult(index: index, value: value);
  }

  /// 測試用：載入指定盤面，驗證合併規則。
  @visibleForTesting
  void loadBoardForTesting(List<int> cells, {int score = 0}) {
    if (cells.length != size * size) {
      throw ArgumentError('盤面必須是 $size×$size');
    }
    for (var i = 0; i < cells.length; i++) {
      _cells[i] = cells[i];
    }
    _score = score;
    _moves = 0;
    _won = bestTile >= difficulty.targetTile;
    _lost = !canMove;
    _continuedAfterWin = false;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'size': size,
    'difficultyId': difficulty.id,
    'cells': _cells,
    'score': _score,
    'elapsed': _elapsed,
    'moves': _moves,
    'seed': seed,
    'rngState': _rng.state,
    'dailyKey': dailyKey,
    'paused': _paused,
    'won': _won,
    'lost': _lost,
    'continuedAfterWin': _continuedAfterWin,
  };

  static bool _isPowerOfTwo(int value) => (value & (value - 1)) == 0;
}

class _SpawnResult {
  const _SpawnResult({required this.index, required this.value});

  final int index;
  final int value;
}
