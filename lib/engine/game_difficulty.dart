/// 各遊戲難度的共同介面：大廳、紀錄板與首頁都用同一套方式顯示。
abstract interface class GameDifficulty {
  String get id;
  String get label;
  String get emoji;

  /// 例如「9×9 · 10 雷」「8×8 · 25 步」。
  String get detail;

  /// 卡片上顯示的目標，例如「過關基礎分 200」「合出 2048」。
  String get goalLabel;

  String get description;

  /// 舊遊戲的基礎分；2048／三消為 0（使用遊戲內建分數）。
  int get baseScore;
}
