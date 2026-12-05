import 'dart:collection';
import 'dart:typed_data';

/// 行列提示。例如 `[3, 1]` 代表該行有「連續 3 格、空至少 1 格、連續 1 格」。
class NonogramClues {
  const NonogramClues({required this.rows, required this.cols});

  final List<List<int>> rows;
  final List<List<int>> cols;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rows': rows,
        'cols': cols,
      };

  static NonogramClues fromJson(Map<String, dynamic> json) => NonogramClues(
        rows: <List<int>>[
          for (final line in json['rows'] as List)
            <int>[...(line as List).map((v) => (v as num).toInt())],
        ],
        cols: <List<int>>[
          for (final line in json['cols'] as List)
            <int>[...(line as List).map((v) => (v as num).toInt())],
        ],
      );
}

/// 求解結果。
class SolveResult {
  const SolveResult({
    required this.solutions,
    required this.logicSolved,
    required this.nodes,
    required this.maxDepth,
    required this.budgetExceeded,
    this.solution,
  });

  /// 找到的解數量（最多到 maxSolutions）。
  final int solutions;

  /// 只靠行列推理（不需分支假設）就能解完。
  final bool logicSolved;
  final int nodes;
  final int maxDepth;
  final bool budgetExceeded;

  /// 找到的第一個解（供測試與除錯比對）。
  final List<bool>? solution;

  bool get unique => solutions == 1 && !budgetExceeded;
}

/// 數織求解器：以位元遮罩表示每一條線的塗法，用行列約束傳播找出所有解。
///
/// - `solve(maxSolutions: 2)` 可驗證題目是否唯一解。
/// - `logicSolved` 與 `maxDepth` 用來評估難度（需要多深的假設）。
class NonogramSolver {
  NonogramSolver({required this.size, required this.clues})
      : _rowPatterns = <List<int>>[
          for (final List<int> clue in clues.rows)
            generatePatterns(clue, size),
        ],
        _colPatterns = <List<int>>[
          for (final List<int> clue in clues.cols)
            generatePatterns(clue, size),
        ];

  final int size;
  final NonogramClues clues;
  final List<List<int>> _rowPatterns;
  final List<List<int>> _colPatterns;

  late List<List<int>> _rowDomains;
  late List<List<int>> _colDomains;
  late Uint8List _filled;
  late Uint8List _empty;
  final List<_TrailEntry> _trail = <_TrailEntry>[];

  int get _cells => size * size;
  int get _fullMask => (1 << size) - 1;

  /// 列出某條線符合提示的所有塗法（位元 1＝塗黑）。
  static List<int> generatePatterns(List<int> clue, int length) {
    if (clue.isEmpty) return <int>[0];
    var total = 0;
    for (final int run in clue) {
      if (run <= 0) return const <int>[];
      total += run;
    }
    if (total + clue.length - 1 > length) return const <int>[];

    final result = <int>[];
    void place(int runIndex, int minStart, int mask) {
      if (runIndex == clue.length) {
        result.add(mask);
        return;
      }
      final run = clue[runIndex];
      var remaining = 0;
      for (var i = runIndex + 1; i < clue.length; i++) {
        remaining += clue[i];
      }
      final remainingRuns = clue.length - runIndex - 1;
      final latestStart = length - run - remaining - remainingRuns;
      for (var start = minStart; start <= latestStart; start++) {
        var runMask = 0;
        for (var i = 0; i < run; i++) {
          runMask |= 1 << (start + i);
        }
        place(runIndex + 1, start + run + 1, mask | runMask);
      }
    }

    place(0, 0, 0);
    return result;
  }

  /// 由完成圖反推行列提示。
  static NonogramClues cluesFromSolution(List<bool> solution, int size) {
    List<int> clueFor(Iterable<bool> cells) {
      final result = <int>[];
      var run = 0;
      for (final bool filled in cells) {
        if (filled) {
          run++;
        } else if (run > 0) {
          result.add(run);
          run = 0;
        }
      }
      if (run > 0) result.add(run);
      return result;
    }

    return NonogramClues(
      rows: <List<int>>[
        for (var r = 0; r < size; r++)
          clueFor(<bool>[
            for (var c = 0; c < size; c++) solution[r * size + c],
          ]),
      ],
      cols: <List<int>>[
        for (var c = 0; c < size; c++)
          clueFor(<bool>[
            for (var r = 0; r < size; r++) solution[r * size + c],
          ]),
      ],
    );
  }

  SolveResult solve({
    int maxSolutions = 2,
    int nodeBudget = 20000,
  }) {
    _filled = Uint8List(_cells);
    _empty = Uint8List(_cells);
    _rowDomains = <List<int>>[
      for (final List<int> patterns in _rowPatterns) List<int>.of(patterns),
    ];
    _colDomains = <List<int>>[
      for (final List<int> patterns in _colPatterns) List<int>.of(patterns),
    ];
    _trail.clear();

    var solutions = 0;
    var nodes = 0;
    var maxDepth = 0;
    var budgetExceeded = false;
    var usedBranch = false;
    var aborted = false;
    List<bool>? firstSolution;

    void search(int depth) {
      if (aborted || solutions >= maxSolutions) return;
      nodes++;
      if (nodes > nodeBudget) {
        budgetExceeded = true;
        aborted = true;
        return;
      }
      final int mark = _trail.length;
      if (!_propagate()) {
        _undo(mark);
        return;
      }
      final int? cell = _findBranchCell();
      if (cell == null) {
        var complete = true;
        for (var i = 0; i < _cells; i++) {
          if (_filled[i] == 0 && _empty[i] == 0) {
            complete = false;
            break;
          }
        }
        if (complete) {
          solutions++;
          firstSolution ??= <bool>[
            for (var i = 0; i < _cells; i++) _filled[i] != 0,
          ];
        }
        _undo(mark);
        return;
      }

      usedBranch = true;
      if (depth + 1 > maxDepth) maxDepth = depth + 1;

      _setCell(cell, filled: true);
      search(depth + 1);
      _undo(mark);

      _setCell(cell, filled: false);
      search(depth + 1);
      _undo(mark);
    }

    search(0);

    return SolveResult(
      solutions: solutions > maxSolutions ? maxSolutions : solutions,
      logicSolved: solutions == 1 && !usedBranch && !budgetExceeded,
      nodes: nodes,
      maxDepth: maxDepth,
      budgetExceeded: budgetExceeded,
      solution: firstSolution,
    );
  }

  /// 把目前所有行列的已知格納入約束，推到不再有新資訊為止。
  bool _propagate() {
    final Queue<int> queue = Queue<int>();
    final List<bool> inQueue = List<bool>.filled(2 * size, false);
    for (var line = 0; line < 2 * size; line++) {
      queue.add(line);
      inQueue[line] = true;
    }

    while (queue.isNotEmpty) {
      final int line = queue.removeFirst();
      inQueue[line] = false;
      final bool isRow = line < size;
      final int index = isRow ? line : line - size;
      final List<int> domain =
          isRow ? _rowDomains[index] : _colDomains[index];

      var knownFilled = 0;
      var knownEmpty = 0;
      for (var pos = 0; pos < size; pos++) {
        final int cell = isRow ? index * size + pos : pos * size + index;
        if (_filled[cell] != 0) {
          knownFilled |= 1 << pos;
        } else if (_empty[cell] != 0) {
          knownEmpty |= 1 << pos;
        }
      }

      var write = 0;
      for (var i = 0; i < domain.length; i++) {
        final int pattern = domain[i];
        final bool consistent = (pattern & knownEmpty) == 0 &&
            (((_fullMask ^ pattern) & knownFilled) == 0);
        if (consistent) {
          domain[write++] = pattern;
        } else {
          _trail.add(_DomainRemoval(line: line, pattern: pattern));
        }
      }
      if (write < domain.length) domain.length = write;
      if (domain.isEmpty) return false;

      var intersection = _fullMask;
      var union = 0;
      for (final int pattern in domain) {
        intersection &= pattern;
        union |= pattern;
      }

      for (var pos = 0; pos < size; pos++) {
        final int bit = 1 << pos;
        final int cell = isRow ? index * size + pos : pos * size + index;
        if ((intersection & bit) != 0) {
          if (_empty[cell] != 0) return false;
          if (_filled[cell] == 0) {
            _trail.add(_CellChange(
              cell: cell,
              wasFilled: 0,
              wasEmpty: 0,
            ));
            _filled[cell] = 1;
            _enqueueCross(isRow, pos, queue, inQueue);
          }
        } else if ((union & bit) == 0) {
          if (_filled[cell] != 0) return false;
          if (_empty[cell] == 0) {
            _trail.add(_CellChange(
              cell: cell,
              wasFilled: 0,
              wasEmpty: 0,
            ));
            _empty[cell] = 1;
            _enqueueCross(isRow, pos, queue, inQueue);
          }
        }
      }
    }
    return true;
  }

  void _enqueueCross(
    bool isRow,
    int pos,
    Queue<int> queue,
    List<bool> inQueue,
  ) {
    final int line = isRow ? size + pos : pos;
    if (!inQueue[line]) {
      inQueue[line] = true;
      queue.add(line);
    }
  }

  /// 找一條「可能性最少、但多於一種」的線，挑出兩種塗法不同的格子來分支。
  int? _findBranchCell() {
    List<int>? best;
    var bestLine = -1;
    var bestLength = 1 << 30;
    for (var line = 0; line < 2 * size; line++) {
      final bool isRow = line < size;
      final List<int> domain =
          isRow ? _rowDomains[line] : _colDomains[line - size];
      if (domain.length > 1 && domain.length < bestLength) {
        best = domain;
        bestLine = line;
        bestLength = domain.length;
        if (bestLength == 2) break;
      }
    }
    if (best == null || bestLine < 0) return null;
    final int diff = best[0] ^ best[1];
    if (diff == 0) return null;
    final int pos = (diff & -diff).bitLength - 1;
    final bool isRow = bestLine < size;
    final int index = isRow ? bestLine : bestLine - size;
    return isRow ? index * size + pos : pos * size + index;
  }

  void _setCell(int cell, {required bool filled}) {
    _trail.add(_CellChange(
      cell: cell,
      wasFilled: _filled[cell],
      wasEmpty: _empty[cell],
    ));
    _filled[cell] = filled ? 1 : 0;
    _empty[cell] = filled ? 0 : 1;
  }

  void _undo(int mark) {
    for (var i = _trail.length - 1; i >= mark; i--) {
      final _TrailEntry entry = _trail[i];
      if (entry is _DomainRemoval) {
        final bool isRow = entry.line < size;
        final List<int> domain = isRow
            ? _rowDomains[entry.line]
            : _colDomains[entry.line - size];
        domain.add(entry.pattern);
      } else if (entry is _CellChange) {
        _filled[entry.cell] = entry.wasFilled;
        _empty[entry.cell] = entry.wasEmpty;
      }
    }
    _trail.length = mark;
  }
}

sealed class _TrailEntry {
  const _TrailEntry();
}

class _DomainRemoval extends _TrailEntry {
  const _DomainRemoval({required this.line, required this.pattern});

  final int line;
  final int pattern;
}

class _CellChange extends _TrailEntry {
  const _CellChange({
    required this.cell,
    required this.wasFilled,
    required this.wasEmpty,
  });

  final int cell;
  final int wasFilled;
  final int wasEmpty;
}
