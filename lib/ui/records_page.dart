import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import '../engine/minesweeper/difficulty.dart';
import '../engine/nonogram/difficulty.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({
    super.key,
    required this.storage,
    required this.gameId,
  });

  final Storage storage;
  final GameId gameId;

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  Storage get storage => widget.storage;
  GameId get game => widget.gameId;

  List<_DifficultyInfo> get _difficulties {
    if (game == GameId.nonogram) {
      return <_DifficultyInfo>[
        for (final NonogramDifficulty d in NonogramDifficulty.values)
          _DifficultyInfo(
            id: d.id,
            label: d.label,
            emoji: d.emoji,
            subtitle: '${d.size}×${d.size}',
          ),
      ];
    }
    return <_DifficultyInfo>[
      for (final MinesweeperDifficulty d in MinesweeperDifficulty.values)
        _DifficultyInfo(
          id: d.id,
          label: d.label,
          emoji: d.emoji,
          subtitle: '${d.cols}×${d.rows} · ${d.mines} 雷',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<_DifficultyInfo> difficulties = _difficulties;
    return DefaultTabController(
      length: difficulties.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${game.emoji} ${game.label} 紀錄'),
          actions: <Widget>[
            PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (String value) {
                if (value == 'clear') _clearRecords();
              },
              itemBuilder: (BuildContext context) =>
                  const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'clear',
                  child: Text('清除所有紀錄'),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            tabs: <Widget>[
              for (final _DifficultyInfo info in difficulties)
                Tab(text: '${info.emoji} ${info.label}'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            for (final _DifficultyInfo info in difficulties)
              _recordsView(info, theme),
          ],
        ),
      ),
    );
  }

  Widget _recordsView(_DifficultyInfo info, ThemeData theme) {
    final StatsSummary stats = storage.statsOf(game, info.id);
    final List<GameRecord> records =
        storage.topRecords(game, info.id, limit: 10);
    final AttemptStats? attempts =
        game == GameId.minesweeper ? storage.attemptStats(game, info.id) : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        _statsCard(theme, info, stats, attempts),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Text(
              '最高分 Top 10',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              '${stats.played} 筆完成紀錄',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (records.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: <Widget>[
                  Icon(
                    Icons.emoji_events_outlined,
                    size: 42,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  const Text('還沒有紀錄'),
                  const SizedBox(height: 4),
                  Text(
                    '完成一局就會出現在這裡。',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else
          for (var i = 0; i < records.length; i++)
            _recordTile(i + 1, records[i], theme),
      ],
    );
  }

  Widget _statsCard(
    ThemeData theme,
    _DifficultyInfo info,
    StatsSummary stats,
    AttemptStats? attempts,
  ) {
    final ColorScheme scheme = theme.colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  '${info.emoji} ${info.label}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const Spacer(),
                Text(
                  info.subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(child: _stat('完成', '${stats.played} 局')),
                Expanded(
                  child: _stat(
                    '最高分',
                    stats.played > 0 ? '${stats.bestScore}' : '—',
                  ),
                ),
                Expanded(
                  child: _stat(
                    '最快',
                    stats.bestSeconds > 0
                        ? Formats.duration(stats.bestSeconds)
                        : '—',
                  ),
                ),
                Expanded(
                  child: _stat(
                    '平均',
                    stats.played > 0
                        ? Formats.duration(stats.averageSeconds.round())
                        : '—',
                  ),
                ),
              ],
            ),
            if (attempts != null) ...<Widget>[
              const Divider(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _stat(
                      '勝率',
                      attempts.attempts > 0
                          ? '${(attempts.winRate * 100).round()}%'
                          : '—',
                    ),
                  ),
                  Expanded(
                    child: _stat(
                      '勝／敗',
                      '${attempts.wins}／${attempts.losses}',
                    ),
                  ),
                  Expanded(child: _stat('連勝', '${attempts.currentStreak}')),
                  Expanded(
                    child: _stat('最佳連勝', '${attempts.bestStreak}'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _recordTile(int rank, GameRecord record, ThemeData theme) {
    final ColorScheme scheme = theme.colorScheme;
    final List<String> details = <String>[
      record.playerName.isEmpty ? '玩家' : record.playerName,
      Formats.dateTime(record.finishedAt),
      if (record.dailyKey != null) '每日',
      if (record.assists > 0) '提示 ${record.assists}',
      if (record.mistakes > 0) '錯誤 ${record.mistakes}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: rank <= 3
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          foregroundColor: rank <= 3
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
          child: Text(
            '$rank',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        title: Row(
          children: <Widget>[
            Text(
              '${record.score} 分',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              Formats.duration(record.seconds),
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
        subtitle: Text(
          details.join(' · '),
          style: theme.textTheme.labelSmall,
        ),
      ),
    );
  }

  Future<void> _clearRecords() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('清除${game.label}紀錄？'),
        content: const Text(
          '所有分數與紀錄都會刪除，無法復原。\n（每日挑戰完成狀態也會一併清除）',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await storage.clearRecords(gameId: game);
    if (game == GameId.minesweeper) {
      await storage.clearAttempts();
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已清除${game.label}紀錄。')),
    );
  }
}

class _DifficultyInfo {
  const _DifficultyInfo({
    required this.id,
    required this.label,
    required this.emoji,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String emoji;
  final String subtitle;
}
