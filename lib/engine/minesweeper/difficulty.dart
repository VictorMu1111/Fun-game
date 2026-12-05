import '../game_difficulty.dart';

/// 踩地雷難度。
enum MinesweeperDifficulty implements GameDifficulty {
  beginner(
    id: 'beginner',
    label: '初級',
    emoji: '🙂',
    rows: 9,
    cols: 9,
    mines: 10,
    baseScore: 100,
    targetSeconds: 120,
    description: '9×9、10 顆地雷',
  ),
  intermediate(
    id: 'intermediate',
    label: '中級',
    emoji: '😐',
    rows: 16,
    cols: 16,
    mines: 40,
    baseScore: 250,
    targetSeconds: 480,
    description: '16×16、40 顆地雷',
  ),
  expert(
    id: 'expert',
    label: '高級',
    emoji: '😎',
    rows: 16,
    cols: 30,
    mines: 99,
    baseScore: 600,
    targetSeconds: 1200,
    description: '16×30、99 顆地雷',
  );

  const MinesweeperDifficulty({
    required this.id,
    required this.label,
    required this.emoji,
    required this.rows,
    required this.cols,
    required this.mines,
    required this.baseScore,
    required this.targetSeconds,
    required this.description,
  });

  @override
  final String id;
  @override
  final String label;
  @override
  final String emoji;
  final int rows;
  final int cols;
  final int mines;
  @override
  final int baseScore;
  final int targetSeconds;
  @override
  final String description;

  int get cells => rows * cols;

  @override
  String get detail => '$cols×$rows · $mines 雷';

  @override
  String get goalLabel => '過關基礎分 $baseScore';

  static MinesweeperDifficulty fromId(String? id) =>
      MinesweeperDifficulty.values.firstWhere(
        (MinesweeperDifficulty d) => d.id == id,
        orElse: () => MinesweeperDifficulty.beginner,
      );

  /// 每日挑戰固定中級：比初級有挑戰性，又不會像高級那麼久。
  static MinesweeperDifficulty get daily => MinesweeperDifficulty.intermediate;
}
