import 'package:flutter/foundation.dart';

import '../scoring.dart';
import 'difficulty.dart';
import 'minesweeper_generator.dart';

/// 一局踩地雷的狀態。
///
/// 開局會自動翻開中央安全格；第一次操作後才開始計時。
class MinesweeperGame extends ChangeNotifier {
  MinesweeperGame({required this.board})
      : _revealed = List<bool>.filled(board.cells, false),
        _flags = <int>{} {
    // 開局翻開中央 3×3 安全區（生成時已保證此區無雷）。
    _floodReveal(board.safeIndex);
    for (final int n in board.neighborsOf(board.safeIndex)) {
      if (!board.mines[n]) _floodReveal(n);
    }
    _started = true;
  }

  factory MinesweeperGame.fromJson(Map<String, dynamic> json) {
    final board = MinesweeperBoard.fromJson(json);
    final game = MinesweeperGame(board: board);

    final revealedBits = json['revealed'] as String?;
    if (revealedBits != null && revealedBits.length == board.cells) {
      for (var i = 0; i < board.cells; i++) {
        game._revealed[i] = revealedBits[i] == '1';
      }
    }
    final flags = json['flags'];
    if (flags is List) {
      game._flags = <int>{
        for (final value in flags) (value as num).toInt(),
      };
    }
    game._elapsed = (json['elapsed'] as num?)?.toInt() ?? 0;
    game._hints = (json['hints'] as num?)?.toInt() ?? 0;
    game._started = json['started'] as bool? ?? false;
    return game;
  }

  static const int maxHints = 3;

  final MinesweeperBoard board;
  final List<bool> _revealed;
  Set<int> _flags;

  int _elapsed = 0;
  int _hints = 0;
  bool _paused = false;
  bool _started = false;
  bool _lost = false;
  bool _won = false;
  ScoreBreakdown? _score;

  int get rows => board.rows;
  int get cols => board.cols;
  int get cells => board.cells;
  MinesweeperDifficulty get difficulty => board.difficulty;
  String? get dailyKey => board.dailyKey;
  bool get noGuess => board.noGuess;

  int get elapsed => _elapsed;
  int get hintsUsed => _hints;
  int get hintsRemaining => maxHints - _hints;
  bool get paused => _paused;
  bool get started => _started;
  bool get lost => _lost;
  bool get won => _won;
  bool get completed => _lost || _won;
  ScoreBreakdown? get score => _score;

  int get flagsUsed => _flags.length;
  int get minesRemaining => board.mineCount - _flags.length;
  int adjacentMinesAt(int index) => board.counts[index];

  bool isRevealed(int index) => _revealed[index];
  bool isFlagged(int index) => _flags.contains(index);
  bool isMine(int index) => board.mines[index];

  /// 輸掉時：插錯旗的格子（實際不是地雷）。
  bool isWrongFlag(int index) =>
      _lost && _flags.contains(index) && !board.mines[index];

  int get revealedSafeCount {
    var count = 0;
    for (var i = 0; i < cells; i++) {
      if (_revealed[i] && !board.mines[i]) count++;
    }
    return count;
  }

  int get safeCellCount => cells - board.mineCount;

  void tick() {
    if (!_started || _paused || completed) return;
    _elapsed++;
    notifyListeners();
  }

  void togglePause() {
    if (completed) return;
    _paused = !_paused;
    notifyListeners();
  }

  /// 翻開一格。踩到地雷即結束。
  void revealAt(int index) {
    if (completed || _paused || index < 0 || index >= cells) return;
    if (_revealed[index] || _flags.contains(index)) return;
    _started = true;
    if (board.mines[index]) {
      _lose();
      notifyListeners();
      return;
    }
    _floodReveal(index);
    _checkWon();
    notifyListeners();
  }

  /// 在已翻開的數字上點一下：若周圍插旗數等於數字，翻開其他鄰格。
  void chordAt(int index) {
    if (completed || _paused || !_revealed[index]) return;
    final count = board.counts[index];
    if (count == 0) return;
    final neighbors = board.neighborsOf(index);
    var flags = 0;
    for (final int n in neighbors) {
      if (_flags.contains(n)) flags++;
    }
    if (flags != count) return;

    _started = true;
    for (final int n in neighbors) {
      if (!_revealed[n] && !_flags.contains(n) && board.mines[n]) {
        _lose();
        notifyListeners();
        return;
      }
    }
    for (final int n in neighbors) {
      if (!_revealed[n] && !_flags.contains(n)) _floodReveal(n);
    }
    _checkWon();
    notifyListeners();
  }

  void toggleFlag(int index) {
    if (completed || _paused || index < 0 || index >= cells) return;
    if (_revealed[index]) return;
    _started = true;
    if (!_flags.remove(index)) _flags.add(index);
    notifyListeners();
  }

  /// 提示：翻開一個安全格（優先挑空白格，會連鎖打開一片）。
  int? useHint() {
    if (completed || _paused || _hints >= maxHints) return null;
    int? target;
    for (var i = 0; i < cells; i++) {
      if (!board.mines[i] && !_revealed[i] && board.counts[i] == 0) {
        target = i;
        break;
      }
    }
    if (target == null) {
      for (var i = 0; i < cells; i++) {
        if (!board.mines[i] && !_revealed[i]) {
          target = i;
          break;
        }
      }
    }
    if (target == null) return null;

    _hints++;
    _started = true;
    _floodReveal(target);
    _checkWon();
    notifyListeners();
    return target;
  }

  void _floodReveal(int start) {
    final stack = <int>[start];
    while (stack.isNotEmpty) {
      final int index = stack.removeLast();
      if (_revealed[index] || _flags.contains(index)) continue;
      if (board.mines[index]) continue;
      _revealed[index] = true;
      if (board.counts[index] == 0) {
        for (final int n in board.neighborsOf(index)) {
          if (!_revealed[n] && !_flags.contains(n)) stack.add(n);
        }
      }
    }
  }

  void _lose() {
    _lost = true;
    for (var i = 0; i < cells; i++) {
      if (board.mines[i]) _revealed[i] = true;
    }
  }

  void _checkWon() {
    if (_won || _lost) return;
    for (var i = 0; i < cells; i++) {
      if (!board.mines[i] && !_revealed[i]) return;
    }
    _won = true;
    _score = Scoring.compute(
      base: difficulty.baseScore,
      targetSeconds: difficulty.targetSeconds,
      seconds: _elapsed,
      assists: _hints,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...board.toJson(),
        'revealed': _revealed.map((bool value) => value ? '1' : '0').join(),
        'flags': _flags.toList()..sort(),
        'elapsed': _elapsed,
        'hints': _hints,
        'started': _started,
        'updatedAt': DateTime.now().toIso8601String(),
      };
}
