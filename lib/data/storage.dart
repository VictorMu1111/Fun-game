import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// 本機儲存（SharedPreferences）：
/// 紀錄板、統計、未完成的遊戲、圖鑑、玩家檔案、設定。
/// 全部留在這台手機上，不上傳任何資料。
class Storage {
  Storage._(this._prefs);

  final SharedPreferences _prefs;

  static Future<Storage> open() async {
    final prefs = await SharedPreferences.getInstance();
    final storage = Storage._(prefs);
    await storage._ensureProfiles();
    return storage;
  }

  static const String _kRecords = 'records_v1';
  static const String _kGallery = 'gallery_v1';
  static const String _kProfiles = 'profiles_v1';
  static const String _kActiveProfile = 'active_profile_v1';
  static const String _kAttempts = 'attempts_v1';
  static const String _kMatch3Progress = 'match3_progress_v1';
  static const String _kThemeMode = 'theme_mode';
  static const String _kHaptics = 'haptics';
  static const String _kSound = 'sound';
  static const int _maxRecords = 600;
  static const int _maxGallery = 150;

  // ---------------- 紀錄板 ----------------

  List<GameRecord> records() {
    final raw = _prefs.getString(_kRecords);
    if (raw == null || raw.isEmpty) return const <GameRecord>[];
    try {
      final list = jsonDecode(raw) as List;
      final result = <GameRecord>[];
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final record = GameRecord.tryFromJson(item);
          if (record != null) result.add(record);
        }
      }
      return result;
    } catch (_) {
      return const <GameRecord>[];
    }
  }

  List<GameRecord> recordsOf(GameId gameId) =>
      records().where((r) => r.gameId == gameId).toList();

  List<GameRecord> recordsOfDifficulty(GameId gameId, String difficultyId) =>
      records()
          .where((r) => r.gameId == gameId && r.difficultyId == difficultyId)
          .toList();

  /// 分數高者在前；同分則時間短者在前。
  List<GameRecord> topRecords(
    GameId gameId,
    String difficultyId, {
    int limit = 10,
  }) {
    final list = recordsOfDifficulty(gameId, difficultyId)
      ..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        return a.seconds.compareTo(b.seconds);
      });
    return list.take(limit).toList();
  }

  StatsSummary statsOf(GameId gameId, String difficultyId) =>
      StatsSummary.from(recordsOfDifficulty(gameId, difficultyId));

  int bestScoreOf(GameId gameId, String difficultyId) {
    var best = 0;
    for (final r in recordsOfDifficulty(gameId, difficultyId)) {
      if (r.score > best) best = r.score;
    }
    return best;
  }

  int bestSecondsOf(GameId gameId, String difficultyId) {
    var best = 0;
    for (final r in recordsOfDifficulty(gameId, difficultyId)) {
      if (best == 0 || r.seconds < best) best = r.seconds;
    }
    return best;
  }

  Future<void> addRecord(GameRecord record) async {
    final list = records().toList()..add(record);
    if (list.length > _maxRecords) {
      list.removeRange(0, list.length - _maxRecords);
    }
    await _prefs.setString(
      _kRecords,
      jsonEncode(<Map<String, dynamic>>[for (final r in list) r.toJson()]),
    );
  }

  Future<void> clearRecords({GameId? gameId}) async {
    if (gameId == null) {
      await _prefs.remove(_kRecords);
      return;
    }
    final list = records().where((r) => r.gameId != gameId).toList();
    await _prefs.setString(
      _kRecords,
      jsonEncode(<Map<String, dynamic>>[for (final r in list) r.toJson()]),
    );
  }

  /// 某一天、某款遊戲、每位玩家各取最高分的一筆（每日挑戰比分用）。
  List<GameRecord> dailyRecords(GameId gameId, String dayKey) {
    final best = <String, GameRecord>{};
    for (final r in recordsOf(gameId)) {
      if (r.dailyKey != dayKey) continue;
      final current = best[r.playerId];
      if (current == null ||
          r.score > current.score ||
          (r.score == current.score && r.seconds < current.seconds)) {
        best[r.playerId] = r;
      }
    }
    return best.values.toList()..sort((a, b) => b.score.compareTo(a.score));
  }

  GameRecord? dailyRecordFor(GameId gameId, String dayKey, String playerId) {
    for (final r in dailyRecords(gameId, dayKey)) {
      if (r.playerId == playerId) return r;
    }
    return null;
  }

  bool dailyDone(GameId gameId, String dayKey, String playerId) =>
      dailyRecordFor(gameId, dayKey, playerId) != null;

  // ---------------- 未完成的遊戲（每款遊戲各一份） ----------------

  String _gameKey(GameId gameId) => 'saved_game_${gameId.id}';

  Future<void> saveGame(GameId gameId, Map<String, dynamic> json) async {
    await _prefs.setString(_gameKey(gameId), jsonEncode(json));
  }

  Map<String, dynamic>? loadGame(GameId gameId) {
    final raw = _prefs.getString(_gameKey(gameId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  bool hasSavedGame(GameId gameId) {
    final game = loadGame(gameId);
    if (game == null) return false;
    return game['difficultyId'] != null ||
        game['size'] != null ||
        game['rows'] != null;
  }

  Future<void> clearGame(GameId gameId) async {
    await _prefs.remove(_gameKey(gameId));
  }

  // ---------------- 數織圖鑑 ----------------

  List<GalleryEntry> gallery() {
    final raw = _prefs.getString(_kGallery);
    if (raw == null || raw.isEmpty) return const <GalleryEntry>[];
    try {
      final list = jsonDecode(raw) as List;
      final result = <GalleryEntry>[];
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final entry = GalleryEntry.tryFromJson(item);
          if (entry != null) result.add(entry);
        }
      }
      return result;
    } catch (_) {
      return const <GalleryEntry>[];
    }
  }

  Future<void> addGallery(GalleryEntry entry) async {
    final list = gallery().toList()..insert(0, entry);
    if (list.length > _maxGallery) {
      list.removeRange(_maxGallery, list.length);
    }
    await _prefs.setString(
      _kGallery,
      jsonEncode(<Map<String, dynamic>>[for (final e in list) e.toJson()]),
    );
  }

  Future<void> clearGallery() async {
    await _prefs.remove(_kGallery);
  }

  // ---------------- 玩家檔案 ----------------

  Future<void> _ensureProfiles() async {
    if (profiles().isNotEmpty) return;
    final defaultProfile = Profile(id: 'p1', name: '我', colorIndex: 0);
    await _saveProfiles(<Profile>[defaultProfile]);
    await _prefs.setString(_kActiveProfile, defaultProfile.id);
  }

  List<Profile> profiles() {
    final raw = _prefs.getString(_kProfiles);
    if (raw == null || raw.isEmpty) return const <Profile>[];
    try {
      final list = jsonDecode(raw) as List;
      final result = <Profile>[];
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final profile = Profile.tryFromJson(item);
          if (profile != null) result.add(profile);
        }
      }
      return result;
    } catch (_) {
      return const <Profile>[];
    }
  }

  Future<void> _saveProfiles(List<Profile> list) async {
    await _prefs.setString(
      _kProfiles,
      jsonEncode(<Map<String, dynamic>>[for (final p in list) p.toJson()]),
    );
  }

  Profile get activeProfile {
    final list = profiles();
    final activeId = _prefs.getString(_kActiveProfile);
    for (final p in list) {
      if (p.id == activeId) return p;
    }
    return list.isNotEmpty
        ? list.first
        : const Profile(id: 'p1', name: '我', colorIndex: 0);
  }

  Future<void> setActiveProfile(String profileId) async {
    await _prefs.setString(_kActiveProfile, profileId);
  }

  Future<Profile> addProfile(String name, int colorIndex) async {
    final list = profiles().toList();
    final profile = Profile(
      id: 'p${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      colorIndex: colorIndex,
    );
    list.add(profile);
    await _saveProfiles(list);
    return profile;
  }

  Future<void> updateProfile(Profile updated) async {
    final list = profiles()
        .map((p) => p.id == updated.id ? updated : p)
        .toList();
    await _saveProfiles(list);
  }

  /// 刪除玩家（至少保留一位）。歷史紀錄會保留玩家名稱快照。
  Future<bool> deleteProfile(String profileId) async {
    final list = profiles();
    if (list.length <= 1) return false;
    final next = list.where((p) => p.id != profileId).toList();
    await _saveProfiles(next);
    if (_prefs.getString(_kActiveProfile) == profileId) {
      await _prefs.setString(_kActiveProfile, next.first.id);
    }
    return true;
  }

  // ---------------- 踩地雷勝率統計 ----------------

  Map<String, dynamic> _attemptMap() {
    final raw = _prefs.getString(_kAttempts);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  String _attemptKey(GameId gameId, String difficultyId) =>
      '${gameId.id}|$difficultyId';

  AttemptStats attemptStats(GameId gameId, String difficultyId) {
    final raw = _attemptMap()[_attemptKey(gameId, difficultyId)];
    if (raw is Map<String, dynamic>) return AttemptStats.fromJson(raw);
    return AttemptStats.empty;
  }

  Future<void> recordAttempt(
    GameId gameId,
    String difficultyId, {
    required bool won,
  }) async {
    final map = _attemptMap();
    final key = _attemptKey(gameId, difficultyId);
    final attempts = attemptStats(gameId, difficultyId).afterGame(won: won);
    map[key] = attempts.toJson();
    await _prefs.setString(_kAttempts, jsonEncode(map));
  }

  Future<void> clearAttempts({GameId? gameId}) async {
    if (gameId == null) {
      await _prefs.remove(_kAttempts);
      return;
    }
    final map = _attemptMap();
    final String prefix = '${gameId.id}|';
    map.removeWhere((String key, dynamic value) => key.startsWith(prefix));
    await _prefs.setString(_kAttempts, jsonEncode(map));
  }

  // ---------------- 三消戰役進度 ----------------

  Set<int> match3CompletedLevels() {
    final raw = _prefs.getString(_kMatch3Progress);
    if (raw == null || raw.isEmpty) return <int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return <int>{
          for (final value in decoded)
            if (value is num) value.toInt(),
        };
      }
    } catch (_) {
      // 損毀的進度直接視為從頭開始。
    }
    return <int>{};
  }

  bool match3LevelUnlocked(int level) {
    if (level <= 1) return true;
    return match3CompletedLevels().contains(level - 1);
  }

  Future<void> completeMatch3Level(int level) async {
    final Set<int> completed = match3CompletedLevels()..add(level);
    final List<int> sorted = completed.toList()..sort();
    await _prefs.setString(_kMatch3Progress, jsonEncode(sorted));
  }

  Future<void> resetMatch3Progress() async {
    await _prefs.remove(_kMatch3Progress);
  }

  // ---------------- 設定 ----------------

  String get themeMode => _prefs.getString(_kThemeMode) ?? 'system';

  Future<void> setThemeMode(String value) async {
    await _prefs.setString(_kThemeMode, value);
  }

  bool get haptics => _prefs.getBool(_kHaptics) ?? true;

  Future<void> setHaptics(bool value) async {
    await _prefs.setBool(_kHaptics, value);
  }

  bool get sound => _prefs.getBool(_kSound) ?? true;

  Future<void> setSound(bool value) async {
    await _prefs.setBool(_kSound, value);
  }
}
