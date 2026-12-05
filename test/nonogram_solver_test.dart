import 'dart:math';

import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';
import 'package:brain_games/engine/nonogram/nonogram_solver.dart';
import 'package:flutter_test/flutter_test.dart';

bool matchesClues(List<bool> board, int n, NonogramClues clues) {
  final NonogramClues derived = NonogramSolver.cluesFromSolution(board, n);
  for (var r = 0; r < n; r++) {
    if (derived.rows[r].join(',') != clues.rows[r].join(',')) return false;
  }
  for (var c = 0; c < n; c++) {
    if (derived.cols[c].join(',') != clues.cols[c].join(',')) return false;
  }
  return true;
}

int bruteCount(int n, NonogramClues clues, {int cap = 2}) {
  var count = 0;
  final int total = 1 << (n * n);
  for (var mask = 0; mask < total; mask++) {
    final List<bool> board = <bool>[
      for (var i = 0; i < n * n; i++) (mask & (1 << i)) != 0,
    ];
    if (matchesClues(board, n, clues)) {
      count++;
      if (count >= cap) return count;
    }
  }
  return count;
}

void main() {
  test('產生所有符合提示的線條塗法', () {
    expect(NonogramSolver.generatePatterns(<int>[], 5), <int>[0]);
    expect(NonogramSolver.generatePatterns(<int>[5], 5), <int>[0x1F]);
    expect(NonogramSolver.generatePatterns(<int>[1], 3).length, 3);
    expect(NonogramSolver.generatePatterns(<int>[1, 1], 3).length, 1);
    expect(NonogramSolver.generatePatterns(<int>[3], 2), isEmpty);
  });

  test('提示可以由完成圖反推', () {
    final List<bool> board = <bool>[
      true, true, false, false,
      false, true, false, false,
      false, false, false, false,
      true, true, true, true,
    ];
    final clues = NonogramSolver.cluesFromSolution(board, 4);
    expect(clues.rows[0], <int>[2]);
    expect(clues.rows[1], <int>[1]);
    expect(clues.rows[2], isEmpty);
    expect(clues.rows[3], <int>[4]);
    expect(clues.cols[0], <int>[1, 1]);
    expect(clues.cols[1], <int>[2, 1]);
    expect(clues.cols[2], <int>[1]);
    expect(clues.cols[3], <int>[1]);
  });

  test('2×2 對角線題目有兩個解', () {
    const clues = NonogramClues(
      rows: <List<int>>[
        <int>[1],
        <int>[1],
      ],
      cols: <List<int>>[
        <int>[1],
        <int>[1],
      ],
    );
    final result = NonogramSolver(size: 2, clues: clues).solve();
    expect(result.solutions, 2);
  });

  test('4×4 隨機題目與暴力枚舉結果一致', () {
    final Random rng = Random(20261205);
    for (var test = 0; test < 15; test++) {
      final List<bool> picture =
          List<bool>.generate(16, (_) => rng.nextBool());
      final clues = NonogramSolver.cluesFromSolution(picture, 4);
      final result =
          NonogramSolver(size: 4, clues: clues).solve(maxSolutions: 2);
      expect(
        result.solutions,
        bruteCount(4, clues),
        reason: '第 $test 組隨機盤面',
      );
      if (result.solution != null) {
        expect(matchesClues(result.solution!, 4, clues), isTrue);
      }
    }
  });

  test('求解器找到的解一定符合提示', () {
    final Random rng = Random(7);
    for (var test = 0; test < 10; test++) {
      final List<bool> picture =
          List<bool>.generate(25, (_) => rng.nextBool());
      final clues = NonogramSolver.cluesFromSolution(picture, 5);
      final result =
          NonogramSolver(size: 5, clues: clues).solve(maxSolutions: 2);
      if (result.solution != null) {
        expect(matchesClues(result.solution!, 5, clues), isTrue);
      }
    }
  });

  test('同一個 seed 產生完全相同的題目（每日挑戰）', () {
    const generator = NonogramGenerator();
    for (final NonogramDifficulty difficulty in <NonogramDifficulty>[
      NonogramDifficulty.beginner,
      NonogramDifficulty.easy,
    ]) {
      final first = generator.generate(difficulty: difficulty, seed: 20261205);
      final second = generator.generate(difficulty: difficulty, seed: 20261205);
      expect(first.solution, second.solution);
      expect(first.clues.rows, second.clues.rows);
      expect(first.clues.cols, second.clues.cols);
    }
  });

  test('生成的題目唯一解、且解就是原圖', () {
    const generator = NonogramGenerator();
    final int count =
        int.tryParse(const String.fromEnvironment('NONOGRAM_TEST_COUNT')) ?? 4;
    for (final NonogramDifficulty difficulty in NonogramDifficulty.values) {
      for (var i = 0; i < count; i++) {
        final generated = generator.generate(
          difficulty: difficulty,
          seed: 1000 + i,
        );
        expect(generated.solutions, 1, reason: '${difficulty.id} seed=${1000 + i}');
        expect(generated.solution.length, difficulty.size * difficulty.size);
        final clues = NonogramSolver.cluesFromSolution(
          generated.solution,
          difficulty.size,
        );
        expect(clues.rows, generated.clues.rows);
        expect(clues.cols, generated.clues.cols);
        final verify = NonogramSolver(
          size: difficulty.size,
          clues: generated.clues,
        ).solve(maxSolutions: 2, nodeBudget: 30000);
        expect(verify.unique, isTrue);
        expect(verify.solution, generated.solution);
        expect(generated.maxDepth, lessThanOrEqualTo(difficulty.maxBranchDepth));
      }
    }
  });
}
