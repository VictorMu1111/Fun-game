// ignore_for_file: avoid_print

import 'dart:math';

import 'package:brain_games/engine/nonogram/nonogram_solver.dart';

bool matchesClues(List<bool> board, int n, NonogramClues clues) {
  final derived = NonogramSolver.cluesFromSolution(board, n);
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
  final cells = n * n;
  final total = 1 << cells;
  for (var mask = 0; mask < total; mask++) {
    final board = <bool>[
      for (var i = 0; i < cells; i++) (mask & (1 << i)) != 0,
    ];
    if (matchesClues(board, n, clues)) {
      count++;
      if (count >= cap) return count;
    }
  }
  return count;
}

void main() {
  // 1) 已知多重解：2x2 兩條對角線都符合。
  final ambiguous = NonogramSolver(
    size: 2,
    clues: const NonogramClues(
      rows: <List<int>>[
        <int>[1],
        <int>[1],
      ],
      cols: <List<int>>[
        <int>[1],
        <int>[1],
      ],
    ),
  ).solve();
  print('2x2 ambiguous solutions=${ambiguous.solutions} (expect 2)');

  // 2) 4x4 隨機題目：與暴力枚舉比對解數。
  final rng = Random(7);
  var mismatches = 0;
  for (var test = 0; test < 30; test++) {
    final picture = List<bool>.generate(16, (_) => rng.nextBool());
    final clues = NonogramSolver.cluesFromSolution(picture, 4);
    final result =
        NonogramSolver(size: 4, clues: clues).solve(maxSolutions: 2);
    final brute = bruteCount(4, clues);
    if (result.solutions != brute) {
      mismatches++;
      print('MISMATCH test=$test solver=${result.solutions} brute=$brute');
      print(picture.map((b) => b ? '1' : '0').join());
    } else if (result.solution != null &&
        !matchesClues(result.solution!, 4, clues)) {
      mismatches++;
      print('BAD SOLUTION test=$test');
    }
  }
  print('4x4 random checks mismatches=$mismatches');

  // 3) 生成題目：驗證求解器找到的解就是原圖。
  for (final size in <int>[5, 10]) {
    final picture = List<bool>.generate(size * size, (_) => rng.nextBool());
    final clues = NonogramSolver.cluesFromSolution(picture, size);
    final result = NonogramSolver(size: size, clues: clues)
        .solve(maxSolutions: 2, nodeBudget: 20000);
    final same = result.solution != null &&
        List.generate(size * size, (i) => result.solution![i] == picture[i])
            .every((ok) => ok);
    print('size=$size solutions=${result.solutions} '
        'logic=${result.logicSolved} nodes=${result.nodes} '
        'depth=${result.maxDepth} sameAsPicture=$same');
  }
}
