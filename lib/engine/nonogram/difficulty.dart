import '../game_difficulty.dart';

/// 數織難度：盤面大小、基礎分、目標時間、允許的推理深度。
enum NonogramDifficulty implements GameDifficulty {
  beginner(
    id: 'beginner',
    label: '入門',
    emoji: '🌱',
    size: 5,
    baseScore: 100,
    targetSeconds: 120,
    maxBranchDepth: 0,
    description: '5×5，用單行線索就能完成',
  ),
  easy(
    id: 'easy',
    label: '簡單',
    emoji: '🙂',
    size: 10,
    baseScore: 200,
    targetSeconds: 300,
    maxBranchDepth: 1,
    description: '10×10，偶爾需要交叉推理',
  ),
  medium(
    id: 'medium',
    label: '中等',
    emoji: '😤',
    size: 15,
    baseScore: 350,
    targetSeconds: 600,
    maxBranchDepth: 3,
    description: '15×15，需要較多假設與驗證',
  ),
  hard(
    id: 'hard',
    label: '困難',
    emoji: '🔥',
    size: 20,
    baseScore: 500,
    targetSeconds: 1200,
    maxBranchDepth: 6,
    description: '20×20，大盤面、深度推理',
  );

  const NonogramDifficulty({
    required this.id,
    required this.label,
    required this.emoji,
    required this.size,
    required this.baseScore,
    required this.targetSeconds,
    required this.maxBranchDepth,
    required this.description,
  });

  @override
  final String id;
  @override
  final String label;
  @override
  final String emoji;
  final int size;
  @override
  final int baseScore;
  final int targetSeconds;
  final int maxBranchDepth;
  @override
  final String description;

  @override
  String get detail => '$size×$size';

  @override
  String get goalLabel => '過關基礎分 $baseScore';

  static NonogramDifficulty fromId(String? id) =>
      NonogramDifficulty.values.firstWhere(
        (NonogramDifficulty d) => d.id == id,
        orElse: () => NonogramDifficulty.easy,
      );

  /// 每日挑戰固定使用 10×10，大小適中、家人程度都能參與。
  static NonogramDifficulty get daily => NonogramDifficulty.easy;
}
