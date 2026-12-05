import '../game_difficulty.dart';

/// 2048 難度：盤面大小與目標方塊。
enum Game2048Difficulty implements GameDifficulty {
  classic(
    id: 'classic',
    label: '經典',
    emoji: '🔢',
    size: 4,
    targetTile: 2048,
    spawnFourPercent: 10,
    description: '4×4，合出 2048',
  ),
  expert(
    id: 'expert',
    label: '進階',
    emoji: '🔥',
    size: 4,
    targetTile: 4096,
    spawnFourPercent: 10,
    description: '4×4，目標 4096',
  ),
  large(
    id: 'large',
    label: '大盤',
    emoji: '🧮',
    size: 5,
    targetTile: 4096,
    spawnFourPercent: 10,
    description: '5×5，空間更大的悠閒盤',
  );

  const Game2048Difficulty({
    required this.id,
    required this.label,
    required this.emoji,
    required this.size,
    required this.targetTile,
    required this.spawnFourPercent,
    required this.description,
  });

  @override
  final String id;
  @override
  final String label;
  @override
  final String emoji;
  @override
  final String description;

  final int size;
  final int targetTile;

  /// 新方塊出現 4 的百分比；標準規則是 10%。
  final int spawnFourPercent;

  @override
  String get detail => '$size×$size';

  @override
  String get goalLabel => '合出 $targetTile';

  @override
  int get baseScore => 0;

  static Game2048Difficulty fromId(String? id) =>
      Game2048Difficulty.values.firstWhere(
        (Game2048Difficulty d) => d.id == id,
        orElse: () => Game2048Difficulty.classic,
      );

  /// 每日挑戰固定使用標準 4×4／2048。
  static Game2048Difficulty get daily => Game2048Difficulty.classic;
}
