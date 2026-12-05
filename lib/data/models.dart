import 'dart:convert';
import 'dart:typed_data';

/// 四款遊戲的識別碼（紀錄、存檔、統計都靠它區分）。
enum GameId {
  nonogram(
    id: 'nonogram',
    label: '數織',
    emoji: '🧩',
    description: '依行列提示塗黑格子，完成後浮現圖案。',
    hasGallery: true,
  ),
  minesweeper(
    id: 'minesweeper',
    label: '踩地雷',
    emoji: '💣',
    description: '用數字推理找出所有地雷，保證不用瞎猜。',
    tracksAttempts: true,
  ),
  game2048(
    id: '2048',
    label: '2048',
    emoji: '🔢',
    description: '滑動合併相同數字，合出目標方塊。',
    tracksAttempts: true,
  ),
  match3(
    id: 'match3',
    label: '寶石消消樂',
    emoji: '💎',
    description: '交換相鄰寶石，連成三個以上消除得分。',
    tracksAttempts: true,
  );

  const GameId({
    required this.id,
    required this.label,
    required this.emoji,
    required this.description,
    this.tracksAttempts = false,
    this.hasGallery = false,
  });

  final String id;
  final String label;
  final String emoji;
  final String description;

  /// 是否有「勝率／連勝」統計。
  final bool tracksAttempts;

  /// 是否有數織圖鑑。
  final bool hasGallery;

  static GameId fromId(String? id) => GameId.values.firstWhere(
    (GameId game) => game.id == id,
    orElse: () => GameId.nonogram,
  );
}

/// 一局完成的紀錄（用於紀錄板、統計、每日挑戰）。
class GameRecord {
  const GameRecord({
    required this.gameId,
    required this.difficultyId,
    required this.score,
    required this.seconds,
    required this.finishedAt,
    this.assists = 0,
    this.mistakes = 0,
    this.playerId = '',
    this.playerName = '',
    this.extra = const <String, dynamic>{},
  });

  final GameId gameId;
  final String difficultyId;
  final int score;
  final int seconds;
  final int assists;
  final int mistakes;
  final DateTime finishedAt;
  final String playerId;
  final String playerName;
  final Map<String, dynamic> extra;

  /// 每日挑戰的日期鍵值（例如 2026-12-05）；一般模式為 null。
  String? get dailyKey => extra['daily'] as String?;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'gameId': gameId.id,
    'difficultyId': difficultyId,
    'score': score,
    'seconds': seconds,
    'assists': assists,
    'mistakes': mistakes,
    'finishedAt': finishedAt.toIso8601String(),
    'playerId': playerId,
    'playerName': playerName,
    'extra': extra,
  };

  static GameRecord? tryFromJson(Map<String, dynamic> json) {
    final score = (json['score'] as num?)?.toInt();
    final seconds = (json['seconds'] as num?)?.toInt();
    final finishedAt = DateTime.tryParse(json['finishedAt'] as String? ?? '');
    if (score == null || seconds == null || finishedAt == null) return null;
    final rawExtra = json['extra'];
    return GameRecord(
      gameId: GameId.fromId(json['gameId'] as String?),
      difficultyId: json['difficultyId'] as String? ?? '',
      score: score,
      seconds: seconds,
      assists: (json['assists'] as num?)?.toInt() ?? 0,
      mistakes: (json['mistakes'] as num?)?.toInt() ?? 0,
      finishedAt: finishedAt,
      playerId: json['playerId'] as String? ?? '',
      playerName: json['playerName'] as String? ?? '',
      extra: rawExtra is Map<String, dynamic>
          ? Map<String, dynamic>.of(rawExtra)
          : const <String, dynamic>{},
    );
  }
}

/// 某個遊戲＋難度的統計摘要。
class StatsSummary {
  const StatsSummary({
    required this.played,
    required this.bestScore,
    required this.bestSeconds,
    required this.averageSeconds,
    required this.totalScore,
  });

  final int played;
  final int bestScore;
  final int bestSeconds;
  final double averageSeconds;
  final int totalScore;

  static const StatsSummary empty = StatsSummary(
    played: 0,
    bestScore: 0,
    bestSeconds: 0,
    averageSeconds: 0,
    totalScore: 0,
  );

  static StatsSummary from(List<GameRecord> records) {
    if (records.isEmpty) return empty;
    var best = records.first.score;
    var bestSeconds = records.first.seconds;
    var total = 0;
    var totalSeconds = 0;
    for (final GameRecord record in records) {
      if (record.score > best) best = record.score;
      if (record.seconds < bestSeconds) bestSeconds = record.seconds;
      total += record.score;
      totalSeconds += record.seconds;
    }
    return StatsSummary(
      played: records.length,
      bestScore: best,
      bestSeconds: bestSeconds,
      averageSeconds: totalSeconds / records.length,
      totalScore: total,
    );
  }
}

/// 本機玩家檔案：家人各自有名字、顏色與獨立紀錄。
class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.colorIndex,
  });

  final String id;
  final String name;
  final int colorIndex;

  Profile copyWith({String? name, int? colorIndex}) => Profile(
    id: id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'colorIndex': colorIndex,
  };

  static Profile? tryFromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final name = json['name'] as String?;
    if (id == null || name == null || id.isEmpty || name.isEmpty) return null;
    return Profile(
      id: id,
      name: name,
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 踩地雷的嘗試／勝場／連勝統計（勝率用）。
class AttemptStats {
  const AttemptStats({
    this.attempts = 0,
    this.wins = 0,
    this.losses = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
  });

  final int attempts;
  final int wins;
  final int losses;
  final int currentStreak;
  final int bestStreak;

  double get winRate => attempts == 0 ? 0 : wins / attempts;

  static const AttemptStats empty = AttemptStats();

  Map<String, dynamic> toJson() => <String, dynamic>{
    'attempts': attempts,
    'wins': wins,
    'losses': losses,
    'currentStreak': currentStreak,
    'bestStreak': bestStreak,
  };

  static AttemptStats fromJson(Map<String, dynamic> json) => AttemptStats(
    attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    wins: (json['wins'] as num?)?.toInt() ?? 0,
    losses: (json['losses'] as num?)?.toInt() ?? 0,
    currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
    bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
  );

  AttemptStats afterGame({required bool won}) {
    if (won) {
      final streak = currentStreak + 1;
      return AttemptStats(
        attempts: attempts + 1,
        wins: wins + 1,
        losses: losses,
        currentStreak: streak,
        bestStreak: streak > bestStreak ? streak : bestStreak,
      );
    }
    return AttemptStats(
      attempts: attempts + 1,
      wins: wins,
      losses: losses + 1,
      currentStreak: 0,
      bestStreak: bestStreak,
    );
  }
}

/// 數織圖鑑：完成一局就收藏一張完成圖。
class GalleryEntry {
  const GalleryEntry({
    required this.id,
    required this.size,
    required this.bitmap,
    required this.difficultyId,
    required this.completedAt,
    this.playerId = '',
    this.playerName = '',
    this.seconds = 0,
  });

  final String id;

  /// 盤面邊長（5 / 10 / 15 / 20）。
  final int size;

  /// 以 base64 包裝的點陣圖（每格 1 bit）。
  final String bitmap;
  final String difficultyId;
  final DateTime completedAt;
  final String playerId;
  final String playerName;
  final int seconds;

  /// 把完成圖壓成 base64 字串，避免存一大堆 0/1。
  static String encodeCells(List<bool> cells) {
    final bytes = Uint8List((cells.length + 7) ~/ 8);
    for (var i = 0; i < cells.length; i++) {
      if (cells[i]) bytes[i >> 3] |= 1 << (i & 7);
    }
    return base64Encode(bytes);
  }

  List<bool> decodeCells() {
    try {
      final bytes = base64Decode(bitmap);
      final count = size * size;
      return <bool>[
        for (var i = 0; i < count; i++)
          i >> 3 < bytes.length && (bytes[i >> 3] & (1 << (i & 7))) != 0,
      ];
    } catch (_) {
      return List<bool>.filled(size * size, false);
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'size': size,
    'bitmap': bitmap,
    'difficultyId': difficultyId,
    'completedAt': completedAt.toIso8601String(),
    'playerId': playerId,
    'playerName': playerName,
    'seconds': seconds,
  };

  static GalleryEntry? tryFromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final size = (json['size'] as num?)?.toInt();
    final bitmap = json['bitmap'] as String?;
    final completedAt = DateTime.tryParse(json['completedAt'] as String? ?? '');
    if (id == null || size == null || bitmap == null || completedAt == null) {
      return null;
    }
    return GalleryEntry(
      id: id,
      size: size,
      bitmap: bitmap,
      difficultyId: json['difficultyId'] as String? ?? '',
      completedAt: completedAt,
      playerId: json['playerId'] as String? ?? '',
      playerName: json['playerName'] as String? ?? '',
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
    );
  }
}
