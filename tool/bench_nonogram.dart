// ignore_for_file: avoid_print

import 'package:brain_games/engine/nonogram/difficulty.dart';
import 'package:brain_games/engine/nonogram/nonogram_generator.dart';

void main() {
  for (final difficulty in NonogramDifficulty.values) {
    for (var seed = 1; seed <= 3; seed++) {
      final stopwatch = Stopwatch()..start();
      try {
        final generated = const NonogramGenerator().generate(
          difficulty: difficulty,
          seed: seed,
        );
        stopwatch.stop();
        final filled =
            generated.solution.where((cell) => cell).length;
        print(
          '${difficulty.id} seed=$seed '
          'time=${stopwatch.elapsedMilliseconds}ms '
          'nodes=${generated.nodes} depth=${generated.maxDepth} '
          'logic=${generated.logicSolved} '
          'fill=${(filled * 100 / generated.solution.length).round()}%',
        );
      } catch (error) {
        stopwatch.stop();
        print('${difficulty.id} seed=$seed FAILED '
            '(${stopwatch.elapsedMilliseconds}ms): $error');
      }
    }
  }
}
