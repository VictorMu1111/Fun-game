import 'dart:math';

import 'difficulty.dart';
import 'minesweeper_solver.dart';

/// 一個已產生的踩地雷棋盤。
class MinesweeperBoard {
  MinesweeperBoard({
    required this.difficulty,
    required this.mines,
    required this.safeIndex,
    required this.seed,
    required this.noGuess,
    required this.attempts,
    this.dailyKey,
  });

  final MinesweeperDifficulty difficulty;
  final List<bool> mines;

  /// 開局自動翻開的安全格。
  final int safeIndex;
  final int seed;

  /// 是否已驗證「純邏輯可解」。
  final bool noGuess;

  /// 產生時嘗試了幾次（除錯／統計用）。
  final int attempts;
  final String? dailyKey;

  int get rows => difficulty.rows;
  int get cols => difficulty.cols;
  int get cells => rows * cols;
  int get mineCount => difficulty.mines;

  late final List<int> counts =
      MinesweeperSolver.mineCounts(mines, rows, cols);

  List<int> neighborsOf(int index) =>
      MinesweeperSolver.neighbors(index, rows, cols);

  /// 以字串保存地雷位置，方便存檔與跨裝置重現。
  String get minesBits =>
      mines.map((bool mine) => mine ? '1' : '0').join();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'difficultyId': difficulty.id,
        'rows': rows,
        'cols': cols,
        'mines': minesBits,
        'safeIndex': safeIndex,
        'seed': seed,
        'noGuess': noGuess,
        'attempts': attempts,
        'dailyKey': dailyKey,
      };

  static MinesweeperBoard fromJson(Map<String, dynamic> json) {
    final difficulty =
        MinesweeperDifficulty.fromId(json['difficultyId'] as String?);
    final bits = json['mines'] as String?;
    if (bits == null || bits.length != difficulty.cells) {
      throw const FormatException('踩地雷盤面資料損毀');
    }
    return MinesweeperBoard(
      difficulty: difficulty,
      mines: <bool>[
        for (var i = 0; i < bits.length; i++) bits[i] == '1',
      ],
      safeIndex: (json['safeIndex'] as num?)?.toInt() ??
          (difficulty.rows ~/ 2) * difficulty.cols +
              difficulty.cols ~/ 2,
      seed: (json['seed'] as num?)?.toInt() ?? 0,
      noGuess: json['noGuess'] as bool? ?? false,
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      dailyKey: json['dailyKey'] as String?,
    );
  }
}

/// 踩地雷生成器：先預留中央 3×3 安全區，再隨機埋雷，
/// 並用 [MinesweeperSolver] 驗證是否「不用猜」。
///
/// 同一個 seed 一定產生同一個棋盤（每日挑戰靠這個特性）。
class MinesweeperGenerator {
  MinesweeperGenerator._();

  static const int defaultMaxAttempts = 400;

  static MinesweeperBoard generate({
    required MinesweeperDifficulty difficulty,
    required int seed,
    int? safeIndex,
    String? dailyKey,
    int maxAttempts = defaultMaxAttempts,
  }) {
    final rows = difficulty.rows;
    final cols = difficulty.cols;
    final cells = rows * cols;
    final start = safeIndex ?? (rows ~/ 2) * cols + cols ~/ 2;
    if (start < 0 || start >= cells) {
      throw ArgumentError('開局格超出棋盤範圍');
    }

    final safeZone = _safeZone(start, rows, cols);
    final candidates = <int>[
      for (var i = 0; i < cells; i++)
        if (!safeZone.contains(i)) i,
    ];
    if (difficulty.mines > candidates.length) {
      throw ArgumentError('地雷數量超過可放置的格子數');
    }

    final rng = Random(seed);
    MinesweeperBoard? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final order = List<int>.of(candidates)..shuffle(rng);
      final mines = List<bool>.filled(cells, false);
      for (var i = 0; i < difficulty.mines; i++) {
        mines[order[i]] = true;
      }
      final noGuess = MinesweeperSolver.isNoGuessSolvable(
        mines: mines,
        rows: rows,
        cols: cols,
        start: start,
        totalMines: difficulty.mines,
      );
      last = MinesweeperBoard(
        difficulty: difficulty,
        mines: mines,
        safeIndex: start,
        seed: seed,
        noGuess: noGuess,
        attempts: attempt,
        dailyKey: dailyKey,
      );
      if (noGuess) return last;
    }
    return last!;
  }

  /// 給 Isolate 使用：只回傳可序列化的 Map。
  static Map<String, dynamic> generateJson({
    required String difficultyId,
    required int seed,
    int? safeIndex,
    String? dailyKey,
  }) {
    return generate(
      difficulty: MinesweeperDifficulty.fromId(difficultyId),
      seed: seed,
      safeIndex: safeIndex,
      dailyKey: dailyKey,
    ).toJson();
  }

  static Set<int> _safeZone(int index, int rows, int cols) {
    final r = index ~/ cols;
    final c = index % cols;
    final result = <int>{};
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        final nr = r + dr;
        final nc = c + dc;
        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) continue;
        result.add(nr * cols + nc);
      }
    }
    return result;
  }
}
