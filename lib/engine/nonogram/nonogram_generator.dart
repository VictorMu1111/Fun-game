import 'dart:math';

import 'difficulty.dart';
import 'nonogram_solver.dart';

/// 一道已驗證「唯一解」的數織題目。
class GeneratedNonogram {
  const GeneratedNonogram({
    required this.size,
    required this.difficulty,
    required this.solution,
    required this.clues,
    required this.seed,
    required this.solutions,
    required this.logicSolved,
    required this.maxDepth,
    required this.nodes,
    this.dailyKey,
  });

  final int size;
  final NonogramDifficulty difficulty;
  final List<bool> solution;
  final NonogramClues clues;
  final int seed;
  final int solutions;
  final bool logicSolved;
  final int maxDepth;
  final int nodes;
  final String? dailyKey;

  /// 1＝直線推理、2＝交叉推理、3＝假設驗證、4＝深度推理。
  int get techniqueLevel {
    if (logicSolved) return 1;
    if (maxDepth <= 1) return 2;
    if (maxDepth <= 3) return 3;
    return 4;
  }

  String get techniqueLabel => switch (techniqueLevel) {
        1 => '直線推理',
        2 => '交叉推理',
        3 => '假設驗證',
        _ => '深度推理',
      };

  /// 難度星級：以盤面大小為主，需要較深假設時再加一顆星。
  int get difficultyStars {
    final int base = size <= 5
        ? 1
        : size <= 10
            ? 2
            : size <= 15
                ? 3
                : 4;
    if (maxDepth >= 3 && base < 4) return base + 1;
    return base;
  }

  String get stars =>
      '★' * difficultyStars + '☆' * (4 - difficultyStars);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'size': size,
        'difficultyId': difficulty.id,
        'solution': solution.map((bool b) => b ? '1' : '0').join(),
        'rows': clues.rows,
        'cols': clues.cols,
        'seed': seed,
        'solutions': solutions,
        'logicSolved': logicSolved,
        'maxDepth': maxDepth,
        'nodes': nodes,
        'dailyKey': dailyKey,
      };

  static GeneratedNonogram fromJson(Map<String, dynamic> json) {
    final size = (json['size'] as num?)?.toInt();
    final bits = json['solution'] as String?;
    if (size == null || bits == null || bits.length != size * size) {
      throw const FormatException('數織盤面資料損毀');
    }
    return GeneratedNonogram(
      size: size,
      difficulty: NonogramDifficulty.fromId(json['difficultyId'] as String?),
      solution: <bool>[
        for (var i = 0; i < bits.length; i++) bits[i] == '1',
      ],
      clues: NonogramClues.fromJson(<String, dynamic>{
        'rows': json['rows'],
        'cols': json['cols'],
      }),
      seed: (json['seed'] as num?)?.toInt() ?? 0,
      solutions: (json['solutions'] as num?)?.toInt() ?? 1,
      logicSolved: json['logicSolved'] as bool? ?? false,
      maxDepth: (json['maxDepth'] as num?)?.toInt() ?? 0,
      nodes: (json['nodes'] as num?)?.toInt() ?? 0,
      dailyKey: json['dailyKey'] as String?,
    );
  }
}

/// 數織題目生成器。
///
/// 流程：隨機對稱圖案 → 反推行列提示 → 求解器驗證唯一解與推理深度。
/// 同一個 seed 一定產生同一道題（每日挑戰靠這個特性）。
class NonogramGenerator {
  const NonogramGenerator();

  GeneratedNonogram generate({
    required NonogramDifficulty difficulty,
    required int seed,
    String? dailyKey,
    int? maxAttempts,
  }) {
    final rng = Random(seed);
    final attempts = maxAttempts ??
        (difficulty.size >= 20 ? 60 : 100);
    final budget = _nodeBudget(difficulty);

    for (var attempt = 0; attempt < attempts; attempt++) {
      final picture = _randomPicture(rng, difficulty.size);
      var filled = 0;
      for (final bool cell in picture) {
        if (cell) filled++;
      }
      final ratio = filled / picture.length;
      if (ratio < 0.18 || ratio > 0.82) continue;

      final accepted = _tryPicture(
        picture: picture,
        difficulty: difficulty,
        seed: seed,
        dailyKey: dailyKey,
        budget: budget,
      );
      if (accepted != null) return accepted;
    }

    // 隨機圖案找不到合格題目時，改用固定且可驗證的圖案。
    for (final List<bool> fallback in _fallbackPictures(difficulty.size)) {
      final accepted = _tryPicture(
        picture: fallback,
        difficulty: difficulty,
        seed: seed,
        dailyKey: dailyKey,
        budget: budget,
        requireLogic: true,
      );
      if (accepted != null) return accepted;
    }

    throw StateError('無法產生數織題目，請再試一次。');
  }

  GeneratedNonogram? _tryPicture({
    required List<bool> picture,
    required NonogramDifficulty difficulty,
    required int seed,
    required String? dailyKey,
    required int budget,
    bool requireLogic = false,
  }) {
    final clues = NonogramSolver.cluesFromSolution(picture, difficulty.size);
    final solver = NonogramSolver(size: difficulty.size, clues: clues);
    final result = solver.solve(maxSolutions: 2, nodeBudget: budget);
    if (!result.unique) return null;
    if (result.maxDepth > difficulty.maxBranchDepth) return null;
    if (requireLogic && !result.logicSolved) return null;
    return GeneratedNonogram(
      size: difficulty.size,
      difficulty: difficulty,
      solution: List<bool>.of(picture),
      clues: clues,
      seed: seed,
      solutions: result.solutions,
      logicSolved: result.logicSolved,
      maxDepth: result.maxDepth,
      nodes: result.nodes,
      dailyKey: dailyKey,
    );
  }

  static int _nodeBudget(NonogramDifficulty difficulty) =>
      switch (difficulty) {
        NonogramDifficulty.beginner => 2000,
        NonogramDifficulty.easy => 8000,
        NonogramDifficulty.medium => 6000,
        NonogramDifficulty.hard => 3000,
      };

  /// 產生左右、上下都對稱的隨機圖案（對稱讓圖形比較好看）。
  static List<bool> _randomPicture(Random rng, int n) {
    final grid = List<bool>.filled(n * n, false);
    final half = (n + 1) ~/ 2;

    void setMirrored(int r, int c) {
      grid[r * n + c] = true;
      grid[r * n + (n - 1 - c)] = true;
      grid[(n - 1 - r) * n + c] = true;
      grid[(n - 1 - r) * n + (n - 1 - c)] = true;
    }

    for (var r = 0; r < half; r++) {
      final runCount = 1 + rng.nextInt(n <= 6 ? 2 : 3);
      for (var k = 0; k < runCount; k++) {
        final start = rng.nextInt(half);
        final maxLength = half - start;
        if (maxLength <= 0) continue;
        final length = 1 + rng.nextInt(maxLength);
        for (var c = start; c < start + length; c++) {
          setMirrored(r, c);
        }
      }
    }

    final dots = 1 + rng.nextInt(3);
    for (var k = 0; k < dots; k++) {
      setMirrored(rng.nextInt(half), rng.nextInt(half));
    }
    return grid;
  }

  static Iterable<List<bool>> _fallbackPictures(int n) sync* {
    // 外框
    yield List<bool>.generate(n * n, (int i) {
      final r = i ~/ n;
      final c = i % n;
      return r == 0 || c == 0 || r == n - 1 || c == n - 1;
    });
    // 斜線條紋
    for (final width in <int>[2, 3, 4]) {
      yield List<bool>.generate(n * n, (int i) {
        final r = i ~/ n;
        final c = i % n;
        return (r + c) % width == 0;
      });
    }
    // 橫條紋
    for (final height in <int>[2, 3]) {
      yield List<bool>.generate(n * n, (int i) => (i ~/ n) % height == 0);
    }
    // 棋盤
    yield List<bool>.generate(n * n, (int i) {
      final r = i ~/ n;
      final c = i % n;
      return (r + c).isEven;
    });
    // 最後保險：只有第一列全滿，行列提示保證唯一解
    yield List<bool>.generate(n * n, (int i) => i < n);
  }

  /// 給 Isolate 使用：只回傳可序列化的 Map。
  static Map<String, dynamic> generateJson({
    required String difficultyId,
    required int seed,
    String? dailyKey,
  }) {
    final generated = const NonogramGenerator().generate(
      difficulty: NonogramDifficulty.fromId(difficultyId),
      seed: seed,
      dailyKey: dailyKey,
    );
    return generated.toJson();
  }
}
