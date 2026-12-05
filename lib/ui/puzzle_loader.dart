import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import '../engine/minesweeper/difficulty.dart';
import '../engine/minesweeper/minesweeper_generator.dart';
import '../engine/nonogram/difficulty.dart';
import '../engine/nonogram/nonogram_generator.dart';
import 'widgets/loading_dialog.dart';

/// 在背景 Isolate 產生數織題目。
Future<GeneratedNonogram?> generateNonogram({
  required BuildContext context,
  required NonogramDifficulty difficulty,
  required int seed,
  String? dailyKey,
}) async {
  try {
    final String difficultyId = difficulty.id;
    final String? dailyKeyValue = dailyKey;
    final Map<String, dynamic> data =
        await runWithLoading<Map<String, dynamic>>(
      context: context,
      message: '正在產生 ${difficulty.label} 數織題目…',
      task: () => Isolate.run(
        () => NonogramGenerator.generateJson(
          difficultyId: difficultyId,
          seed: seed,
          dailyKey: dailyKeyValue,
        ),
      ),
    );
    return GeneratedNonogram.fromJson(data);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('數織題目產生失敗，請再試一次。')),
      );
    }
    return null;
  }
}

/// 在背景 Isolate 安排地雷（含「不用猜」驗證）。
Future<MinesweeperBoard?> generateMinesweeper({
  required BuildContext context,
  required MinesweeperDifficulty difficulty,
  required int seed,
  String? dailyKey,
}) async {
  try {
    final String difficultyId = difficulty.id;
    final String? dailyKeyValue = dailyKey;
    final Map<String, dynamic> data =
        await runWithLoading<Map<String, dynamic>>(
      context: context,
      message: '正在安排 ${difficulty.label} 地雷…',
      task: () => Isolate.run(
        () => MinesweeperGenerator.generateJson(
          difficultyId: difficultyId,
          seed: seed,
          dailyKey: dailyKeyValue,
        ),
      ),
    );
    return MinesweeperBoard.fromJson(data);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('地雷安排失敗，請再試一次。')),
      );
    }
    return null;
  }
}
