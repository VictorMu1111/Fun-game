import '../game_difficulty.dart';

/// 三消模式（紀錄板的分頁）。
enum Match3Difficulty implements GameDifficulty {
  campaign(
    id: 'campaign',
    label: '戰役',
    emoji: '🗺️',
    description: '一關一關挑戰，完成關卡目標。',
  ),
  classicEasy(
    id: 'classic_easy',
    label: '經典 · 輕鬆',
    emoji: '🌱',
    description: '步數多、顏色少，沒有障礙物，適合暖身。',
  ),
  classic(
    id: 'classic',
    label: '經典 · 一般',
    emoji: '💎',
    description: '25 步內盡量拿高分，沒有障礙物。',
  ),
  classicHard(
    id: 'classic_hard',
    label: '經典 · 困難',
    emoji: '🔥',
    description: '岩石與 3 擊怪獸登場；打倒怪獸可拿額外分數。',
  ),
  classicExpert(
    id: 'classic_expert',
    label: '經典 · 極限',
    emoji: '💀',
    description: '更多岩石與 5 擊怪獸，考驗連鎖與特殊寶石。',
  ),
  daily(id: 'daily', label: '每日', emoji: '📅', description: '每天同一盤、同一組目標。');

  const Match3Difficulty({
    required this.id,
    required this.label,
    required this.emoji,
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

  @override
  String get detail => switch (this) {
    Match3Difficulty.campaign => '12 關戰役',
    Match3Difficulty.classicEasy => '8×8 · 30 步 · 5 色',
    Match3Difficulty.classic => '8×8 · 25 步 · 6 色',
    Match3Difficulty.classicHard => '8×8 · 28 步 · 4 岩石 · 2 怪獸',
    Match3Difficulty.classicExpert => '8×8 · 30 步 · 7 岩石 · 2 怪獸',
    Match3Difficulty.daily => '8×8 · 22 步',
  };

  @override
  String get goalLabel => switch (this) {
    Match3Difficulty.campaign => '完成關卡目標',
    Match3Difficulty.classicEasy => '目標 1800 分',
    Match3Difficulty.classic => '目標 2500 分',
    Match3Difficulty.classicHard => '目標 3000 分',
    Match3Difficulty.classicExpert => '目標 3800 分',
    Match3Difficulty.daily => '每日目標 1000–1400 分',
  };

  @override
  int get baseScore => 0;

  static Match3Difficulty fromId(String? id) =>
      Match3Difficulty.values.firstWhere(
        (Match3Difficulty d) => d.id == id,
        orElse: () => Match3Difficulty.campaign,
      );
}

/// 單一戰役關卡的目標設定。
class Match3Level {
  const Match3Level({
    required this.number,
    required this.name,
    required this.moves,
    required this.targetScore,
    this.gemTypes = 6,
    this.collectType = -1,
    this.collectCount = 0,
    this.jellyCount = 0,
    this.rockCount = 0,
    this.monsterCount = 0,
    this.monsterHits = 3,
    this.monsterBonus = 250,
  });

  final int number;
  final String name;
  final int moves;
  final int targetScore;
  final int gemTypes;

  /// 要收集的寶石種類；-1 代表沒有收集目標。
  final int collectType;
  final int collectCount;

  /// 要清除的果凍格數（由底部往上排列）。
  final int jellyCount;

  /// 不可移動、會擋住掉落的岩石格數。
  final int rockCount;

  /// 怪獸數量、每隻需要幾次相鄰消除，以及打倒獎勵分。
  final int monsterCount;
  final int monsterHits;
  final int monsterBonus;

  bool get hasCollection => collectType >= 0 && collectCount > 0;
  bool get hasJelly => jellyCount > 0;
  bool get hasRocks => rockCount > 0;
  bool get hasMonsters => monsterCount > 0;

  String get obstacleText {
    final List<String> parts = <String>[];
    if (hasRocks) parts.add('岩石 $rockCount');
    if (hasMonsters) parts.add('怪獸 $monsterCount（$monsterHits 擊）');
    return parts.join(' · ');
  }

  String get objectiveText {
    final List<String> parts = <String>['$targetScore 分'];
    if (hasCollection) parts.add('收集 $collectCount 顆');
    if (hasJelly) parts.add('清 $jellyCount 格果凍');
    return parts.join(' · ');
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'number': number,
    'name': name,
    'moves': moves,
    'targetScore': targetScore,
    'gemTypes': gemTypes,
    'collectType': collectType,
    'collectCount': collectCount,
    'jellyCount': jellyCount,
    'rockCount': rockCount,
    'monsterCount': monsterCount,
    'monsterHits': monsterHits,
    'monsterBonus': monsterBonus,
  };

  static Match3Level? tryFromJson(Map<String, dynamic> json) {
    final int? number = (json['number'] as num?)?.toInt();
    final int? moves = (json['moves'] as num?)?.toInt();
    final int? target = (json['targetScore'] as num?)?.toInt();
    if (number == null || moves == null || target == null) return null;
    return Match3Level(
      number: number,
      name: json['name'] as String? ?? '關卡 $number',
      moves: moves,
      targetScore: target,
      gemTypes: ((json['gemTypes'] as num?)?.toInt() ?? 6).clamp(4, 7),
      collectType: (json['collectType'] as num?)?.toInt() ?? -1,
      collectCount: (json['collectCount'] as num?)?.toInt() ?? 0,
      jellyCount: (json['jellyCount'] as num?)?.toInt() ?? 0,
      rockCount: (json['rockCount'] as num?)?.toInt() ?? 0,
      monsterCount: (json['monsterCount'] as num?)?.toInt() ?? 0,
      monsterHits: ((json['monsterHits'] as num?)?.toInt() ?? 3).clamp(1, 5),
      monsterBonus: (json['monsterBonus'] as num?)?.toInt() ?? 250,
    );
  }
}

/// 12 關戰役設定；數字平緩上升，後段加入收集、果凍、岩石與怪獸。
class Match3Campaign {
  Match3Campaign._();

  static const List<Match3Level> levels = <Match3Level>[
    Match3Level(number: 1, name: '暖身', moves: 20, targetScore: 900),
    Match3Level(number: 2, name: '第一顆星', moves: 20, targetScore: 1200),
    Match3Level(number: 3, name: '寶石派對', moves: 22, targetScore: 1500),
    Match3Level(
      number: 4,
      name: '收集藍寶石',
      moves: 22,
      targetScore: 1400,
      collectType: 1,
      collectCount: 18,
    ),
    Match3Level(
      number: 5,
      name: '果凍邊緣',
      moves: 24,
      targetScore: 1700,
      jellyCount: 8,
    ),
    Match3Level(
      number: 6,
      name: '雙重任務',
      moves: 24,
      targetScore: 1800,
      collectType: 2,
      collectCount: 20,
      jellyCount: 6,
    ),
    Match3Level(
      number: 7,
      name: '彩虹之路',
      moves: 24,
      targetScore: 2200,
      gemTypes: 7,
      rockCount: 2,
    ),
    Match3Level(
      number: 8,
      name: '收集紅寶石',
      moves: 25,
      targetScore: 2300,
      gemTypes: 7,
      collectType: 0,
      collectCount: 24,
      rockCount: 3,
      monsterCount: 1,
      monsterHits: 3,
    ),
    Match3Level(
      number: 9,
      name: '果凍花園',
      moves: 26,
      targetScore: 2500,
      gemTypes: 7,
      jellyCount: 12,
      rockCount: 4,
    ),
    Match3Level(
      number: 10,
      name: '大掃除',
      moves: 26,
      targetScore: 2700,
      gemTypes: 7,
      collectType: 3,
      collectCount: 26,
      jellyCount: 10,
      rockCount: 4,
      monsterCount: 1,
      monsterHits: 3,
    ),
    Match3Level(
      number: 11,
      name: '寶石風暴',
      moves: 28,
      targetScore: 3200,
      gemTypes: 7,
      jellyCount: 14,
      rockCount: 5,
      monsterCount: 1,
      monsterHits: 5,
      monsterBonus: 350,
    ),
    Match3Level(
      number: 12,
      name: '最終寶庫',
      moves: 30,
      targetScore: 3800,
      gemTypes: 7,
      collectType: 4,
      collectCount: 30,
      jellyCount: 16,
      rockCount: 6,
      monsterCount: 2,
      monsterHits: 5,
      monsterBonus: 450,
    ),
  ];

  static Match3Level level(int number) => levels.firstWhere(
    (Match3Level level) => level.number == number,
    orElse: () => levels.first,
  );

  static Match3Level get classic => const Match3Level(
    number: 0,
    name: '經典 · 一般',
    moves: 25,
    targetScore: 2500,
  );

  /// 經典模式的四種難度。一般模式保留原本的 25 步／2500 分設定。
  static Match3Level classicFor(Match3Difficulty mode) => switch (mode) {
    Match3Difficulty.classicEasy => const Match3Level(
      number: 0,
      name: '經典 · 輕鬆',
      moves: 30,
      targetScore: 1800,
      gemTypes: 5,
    ),
    Match3Difficulty.classic => classic,
    Match3Difficulty.classicHard => const Match3Level(
      number: 0,
      name: '經典 · 困難',
      moves: 28,
      targetScore: 3000,
      gemTypes: 7,
      rockCount: 4,
      monsterCount: 2,
      monsterHits: 3,
      monsterBonus: 250,
    ),
    Match3Difficulty.classicExpert => const Match3Level(
      number: 0,
      name: '經典 · 極限',
      moves: 30,
      targetScore: 3800,
      gemTypes: 7,
      rockCount: 7,
      monsterCount: 2,
      monsterHits: 5,
      monsterBonus: 450,
    ),
    _ => classic,
  };

  static Match3Level dailyFor(DateTime date) => Match3Level(
    number: 0,
    name: '每日挑戰',
    moves: 22,
    targetScore: 1000 + (date.day % 5) * 100,
    collectType: date.day % 6,
    collectCount: 12,
    jellyCount: 0,
  );
}
