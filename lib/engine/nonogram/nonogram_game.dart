import 'package:flutter/foundation.dart';

import '../scoring.dart';
import 'difficulty.dart';
import 'nonogram_generator.dart';

/// 一局數織的狀態：盤面、計時、提示、錯誤、復原與計分。
class NonogramGame extends ChangeNotifier {
  NonogramGame({required this.puzzle})
      : _values = List<int>.filled(puzzle.size * puzzle.size, 0);

  factory NonogramGame.fromJson(Map<String, dynamic> json) {
    final puzzle = GeneratedNonogram.fromJson(json);
    final game = NonogramGame(puzzle: puzzle);
    final rawValues = json['values'];
    if (rawValues is List && rawValues.length == puzzle.size * puzzle.size) {
      game._values = <int>[
        for (final value in rawValues)
          ((value as num).toInt()).clamp(0, 2),
      ];
    }
    game._elapsed = (json['elapsed'] as num?)?.toInt() ?? 0;
    game._hints = (json['hints'] as num?)?.toInt() ?? 0;
    game._mistakes = (json['mistakes'] as num?)?.toInt() ?? 0;
    return game;
  }

  static const int maxHints = 3;

  final GeneratedNonogram puzzle;

  List<int> _values; // 0＝未知、1＝塗黑、2＝打叉
  int _elapsed = 0;
  int _hints = 0;
  int _mistakes = 0;
  bool _paused = false;
  bool _completed = false;
  ScoreBreakdown? _score;
  final Set<int> _wrong = <int>{};
  final List<List<int>> _undoStack = <List<int>>[];
  final List<List<int>> _redoStack = <List<int>>[];

  int get size => puzzle.size;
  int get cells => size * size;
  NonogramDifficulty get difficulty => puzzle.difficulty;
  String? get dailyKey => puzzle.dailyKey;

  int get elapsed => _elapsed;
  int get hintsUsed => _hints;
  int get hintsRemaining => maxHints - _hints;
  int get mistakes => _mistakes;
  bool get paused => _paused;
  bool get completed => _completed;
  ScoreBreakdown? get score => _score;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  int valueAt(int index) => _values[index];
  bool isFilled(int index) => _values[index] == 1;
  bool isCrossed(int index) => _values[index] == 2;
  bool isWrong(int index) => _wrong.contains(index);

  int get filledCount {
    var count = 0;
    for (final int value in _values) {
      if (value == 1) count++;
    }
    return count;
  }

  int get totalToFill {
    var count = 0;
    for (final bool cell in puzzle.solution) {
      if (cell) count++;
    }
    return count;
  }

  /// 塗色／打叉。`toggle` 為 true 時，再按一次同工具會取消。
  void paint(int index, {required bool cross, bool toggle = true}) {
    if (_completed || _paused || index < 0 || index >= cells) return;
    final int desired = cross ? 2 : 1;
    final int current = _values[index];
    final int next;
    if (toggle) {
      next = current == desired ? 0 : desired;
    } else {
      if (current == desired) return;
      next = desired;
    }
    _pushUndo();
    _values[index] = next;
    _wrong.remove(index);
    _checkCompleted();
    notifyListeners();
  }

  /// 檢查目前塗黑的格子是否正確；回傳錯誤格數（會累計錯誤次數）。
  int check() {
    if (_completed || _paused) return 0;
    _wrong.clear();
    var wrongCount = 0;
    for (var i = 0; i < cells; i++) {
      if (_values[i] == 1 && !puzzle.solution[i]) {
        _wrong.add(i);
        wrongCount++;
      }
    }
    _mistakes += wrongCount;
    notifyListeners();
    return wrongCount;
  }

  void clearWrongMarks() {
    if (_wrong.isEmpty) return;
    _wrong.clear();
    notifyListeners();
  }

  /// 提示：優先修正錯誤，其次補上一個該塗黑的格子，最後標記一個空格。
  void useHint() {
    if (_completed || _paused || _hints >= maxHints) return;
    var target = -1;

    for (var i = 0; i < cells; i++) {
      if (_values[i] == 1 && !puzzle.solution[i]) {
        target = i;
        break;
      }
    }
    if (target < 0) {
      for (var i = 0; i < cells; i++) {
        if (puzzle.solution[i] && _values[i] != 1) {
          target = i;
          break;
        }
      }
    }
    if (target < 0) {
      for (var i = 0; i < cells; i++) {
        if (_values[i] == 0) {
          target = i;
          break;
        }
      }
    }
    if (target < 0) {
      for (var i = 0; i < cells; i++) {
        final bool correct =
            puzzle.solution[i] ? _values[i] == 1 : _values[i] == 2;
        if (!correct) {
          target = i;
          break;
        }
      }
    }
    if (target < 0) return;

    _pushUndo();
    _values[target] = puzzle.solution[target] ? 1 : 2;
    _wrong.remove(target);
    _hints++;
    _checkCompleted();
    notifyListeners();
  }

  void undo() {
    if (_undoStack.isEmpty || _completed) return;
    _redoStack.add(List<int>.of(_values));
    _values = _undoStack.removeLast();
    _wrong.clear();
    notifyListeners();
  }

  void redo() {
    if (_redoStack.isEmpty || _completed) return;
    _undoStack.add(List<int>.of(_values));
    _values = _redoStack.removeLast();
    _wrong.clear();
    _checkCompleted();
    notifyListeners();
  }

  void togglePause() {
    if (_completed) return;
    _paused = !_paused;
    notifyListeners();
  }

  void tick() {
    if (_paused || _completed) return;
    _elapsed++;
    notifyListeners();
  }

  void _pushUndo() {
    _undoStack.add(List<int>.of(_values));
    if (_undoStack.length > 200) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _checkCompleted() {
    if (_completed) return;
    for (var i = 0; i < cells; i++) {
      final bool shouldFill = puzzle.solution[i];
      if (shouldFill && _values[i] != 1) return;
      if (!shouldFill && _values[i] == 1) return;
    }
    _completed = true;
    _score = Scoring.compute(
      base: difficulty.baseScore,
      targetSeconds: difficulty.targetSeconds,
      seconds: _elapsed,
      assists: _hints,
      mistakes: _mistakes,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...puzzle.toJson(),
        'values': _values,
        'elapsed': _elapsed,
        'hints': _hints,
        'mistakes': _mistakes,
        'updatedAt': DateTime.now().toIso8601String(),
      };
}
