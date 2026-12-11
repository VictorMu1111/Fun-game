import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/storage.dart';
import '../engine/match3/difficulty.dart';
import '../engine/match3/match3_game.dart';
import 'match3_page.dart';

/// 三消戰役地圖：12 關卡、完成後解鎖下一關。
class Match3LevelMapPage extends StatefulWidget {
  const Match3LevelMapPage({super.key, required this.storage});

  final Storage storage;

  @override
  State<Match3LevelMapPage> createState() => _Match3LevelMapPageState();
}

class _Match3LevelMapPageState extends State<Match3LevelMapPage> {
  Storage get storage => widget.storage;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Set<int> completed = storage.match3CompletedLevels();
    final double progress = completed.length / Match3Campaign.levels.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('💎 寶石消消樂 · 戰役'),
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: '更多',
            onSelected: (String value) {
              if (value == 'reset') _resetProgress();
            },
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'reset', child: Text('重設戰役進度')),
                ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Card(
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '已完成 ${completed.length} / '
                      '${Match3Campaign.levels.length} 關',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: theme.colorScheme.surface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '完成一關就會解鎖下一關；每關都有分數、收集或果凍目標。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.1,
              children: <Widget>[
                for (final Match3Level level in Match3Campaign.levels)
                  _levelCard(level, completed, theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelCard(Match3Level level, Set<int> completed, ThemeData theme) {
    final bool unlocked = storage.match3LevelUnlocked(level.number);
    final bool done = completed.contains(level.number);
    final ColorScheme scheme = theme.colorScheme;
    return Card(
      color: !unlocked
          ? scheme.surfaceContainerHighest
          : done
          ? scheme.tertiaryContainer
          : scheme.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: unlocked ? () => _startLevel(level) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: done
                        ? scheme.primary
                        : scheme.secondaryContainer,
                    foregroundColor: done
                        ? scheme.onPrimary
                        : scheme.onSecondaryContainer,
                    child: Text(
                      '${level.number}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      level.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    !unlocked
                        ? Icons.lock_outline
                        : done
                        ? Icons.check_circle
                        : Icons.play_circle_outline,
                    size: 20,
                    color: !unlocked
                        ? scheme.onSurfaceVariant
                        : done
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                level.objectiveText,
                style: theme.textTheme.labelSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (level.obstacleText.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  level.obstacleText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const Spacer(),
              Text(
                unlocked ? '${level.moves} 步' : '完成第 ${level.number - 1} 關解鎖',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: unlocked ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startLevel(Match3Level level) async {
    final Match3Game game = Match3Game.newGame(
      level: level,
      difficultyId: 'campaign',
      seed: Random().nextInt(1 << 31),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Match3Page(storage: storage, game: game),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _resetProgress() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('重設戰役進度？'),
        content: const Text('所有關卡的完成狀態都會清除，只剩第 1 關可以玩。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('重設'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await storage.resetMatch3Progress();
    if (mounted) setState(() {});
  }
}
