/// 踩地雷的「不用猜」驗證器。
///
/// 給定完整棋盤與開局格，模擬人類用數字推理：
/// 1. 基本規則：剩餘地雷數 = 0 → 鄰格全安全；剩餘地雷數 = 未知格數 → 全是地雷。
/// 2. 子集規則：A 的未知鄰格是 B 的子集時，用兩者的剩餘地雷數差推論 B\A。
/// 3. 全域規則：整盤剩下的地雷數與未知格數比較。
/// 若能把所有非地雷格翻開，代表這局不需要猜。
class MinesweeperSolver {
  MinesweeperSolver._();

  static List<int> neighbors(int index, int rows, int cols) {
    final r = index ~/ cols;
    final c = index % cols;
    final result = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) continue;
        result.add(nr * cols + nc);
      }
    }
    return result;
  }

  static List<int> mineCounts(
    List<bool> mines,
    int rows,
    int cols,
  ) {
    final counts = List<int>.filled(rows * cols, 0);
    for (var i = 0; i < mines.length; i++) {
      if (!mines[i]) continue;
      for (final int n in neighbors(i, rows, cols)) {
        counts[n]++;
      }
    }
    return counts;
  }

  /// 回傳這局是否能純邏輯解完。
  static bool isNoGuessSolvable({
    required List<bool> mines,
    required int rows,
    required int cols,
    required int start,
    int? totalMines,
  }) {
    final cells = rows * cols;
    final counts = mineCounts(mines, rows, cols);
    // 0＝未知、1＝已翻開安全、2＝已確定是地雷
    final state = List<int>.filled(cells, 0);
    final total = totalMines ?? mines.where((m) => m).length;

    void reveal(int index) {
      if (state[index] != 0) return;
      final stack = <int>[index];
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        if (state[i] != 0) continue;
        state[i] = 1;
        if (counts[i] == 0) {
          for (final int n in neighbors(i, rows, cols)) {
            if (state[n] == 0) stack.add(n);
          }
        }
      }
    }

    if (start < 0 || start >= cells || mines[start]) return false;
    reveal(start);

    for (var round = 0; round < cells; round++) {
      var changed = false;

      // 由已翻開的數字建立約束。
      final constraints = <_Constraint>[];
      for (var i = 0; i < cells; i++) {
        if (state[i] != 1 || counts[i] == 0) continue;
        final unknown = <int>[];
        var flagged = 0;
        for (final int n in neighbors(i, rows, cols)) {
          if (state[n] == 2) {
            flagged++;
          } else if (state[n] == 0) {
            unknown.add(n);
          }
        }
        if (unknown.isEmpty) continue;
        constraints.add(_Constraint(
          cells: unknown,
          remaining: counts[i] - flagged,
        ));
      }

      bool flagAll(Iterable<int> indices) {
        for (final int i in indices) {
          if (state[i] == 1) return false;
          if (state[i] == 0) {
            state[i] = 2;
            changed = true;
          }
        }
        return true;
      }

      var safeToReveal = <int>{};
      for (final _Constraint c in constraints) {
        if (c.remaining < 0 || c.remaining > c.cells.length) return false;
        if (c.remaining == 0) {
          safeToReveal.addAll(c.cells);
        } else if (c.remaining == c.cells.length) {
          if (!flagAll(c.cells)) return false;
        }
      }

      // 子集規則。
      for (var a = 0; a < constraints.length; a++) {
        for (var b = 0; b < constraints.length; b++) {
          if (a == b) continue;
          final _Constraint small = constraints[a];
          final _Constraint big = constraints[b];
          if (small.cells.length >= big.cells.length) continue;
          final Set<int> bigSet = big.cells.toSet();
          if (!small.cells.every(bigSet.contains)) continue;
          final diff = bigSet.difference(small.cells.toSet()).toList();
          if (diff.isEmpty) continue;
          final remainingDiff = big.remaining - small.remaining;
          if (remainingDiff == 0) {
            safeToReveal.addAll(diff);
          } else if (remainingDiff == diff.length) {
            if (!flagAll(diff)) return false;
          }
        }
      }

      // 全域規則。
      var flagged = 0;
      final unknown = <int>[];
      for (var i = 0; i < cells; i++) {
        if (state[i] == 2) {
          flagged++;
        } else if (state[i] == 0) {
          unknown.add(i);
        }
      }
      final remaining = total - flagged;
      if (remaining < 0 || remaining > unknown.length) return false;
      if (remaining == 0) {
        safeToReveal.addAll(unknown);
      } else if (remaining == unknown.length) {
        if (!flagAll(unknown)) return false;
      }

      // 先標雷再翻安全格，避免同一輪的旗標還沒生效。
      for (final int i in safeToReveal) {
        if (state[i] == 2) return false; // 矛盾
        if (state[i] == 0) {
          reveal(i);
          changed = true;
        }
      }

      if (!changed) break;
    }

    for (var i = 0; i < cells; i++) {
      if (!mines[i] && state[i] != 1) return false;
    }
    return true;
  }
}

class _Constraint {
  _Constraint({required this.cells, required this.remaining});

  final List<int> cells;
  final int remaining;
}
