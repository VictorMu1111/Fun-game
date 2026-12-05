import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/storage.dart';

/// 底部「切換玩家」面板。回傳是否切換／新增了玩家。
Future<bool> showProfileSheet(BuildContext context, Storage storage) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final profiles = storage.profiles();
          final active = storage.activeProfile;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const ListTile(
                    title: Text(
                      '今天用誰的名字玩？',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('紀錄、每日挑戰與圖鑑會分開計算'),
                  ),
                  for (final Profile profile in profiles)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            profilePalette[profile.colorIndex %
                                profilePalette.length],
                        foregroundColor: Colors.white,
                        child: Text(profile.name.substring(0, 1)),
                      ),
                      title: Text(profile.name),
                      trailing: profile.id == active.id
                          ? const Icon(Icons.check_circle)
                          : null,
                      onTap: () async {
                        await storage.setActiveProfile(profile.id);
                        changed = true;
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_add_alt_1),
                    ),
                    title: const Text('新增家人'),
                    subtitle: const Text('每個人有獨立的紀錄與每日成績'),
                    onTap: () async {
                      final Profile? created = await showAddProfileDialog(
                        context,
                        storage,
                      );
                      if (created == null) return;
                      changed = true;
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  return changed;
}

/// 新增玩家對話框；建立後會自動切換到該玩家。
Future<Profile?> showAddProfileDialog(
  BuildContext context,
  Storage storage,
) async {
  final controller = TextEditingController();
  var colorIndex = storage.profiles().length % profilePalette.length;
  final Profile? result = await showDialog<Profile>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('新增家人'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 12,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: '名字',
                  hintText: '例如：爸爸、小美',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: <Widget>[
                  for (var i = 0; i < profilePalette.length; i++)
                    InkWell(
                      onTap: () => setDialogState(() => colorIndex = i),
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: profilePalette[i],
                        child: colorIndex == i
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              final profile = await storage.addProfile(name, colorIndex);
              await storage.setActiveProfile(profile.id);
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(profile);
              }
            },
            child: const Text('建立'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return result;
}

/// 今日家人成績：每位玩家在四款遊戲的每日挑戰結果。
Future<void> showDailyScoresDialog(
  BuildContext context,
  Storage storage,
  DateTime date,
) async {
  final key = Formats.dayKey(date);
  final profiles = storage.profiles();
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('今日家人成績 · ${Formats.monthDay(date)}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final GameId game in GameId.values) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(
                    '${game.emoji} ${game.label}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final Profile profile in profiles)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor:
                          profilePalette[profile.colorIndex %
                              profilePalette.length],
                      foregroundColor: Colors.white,
                      child: Text(
                        profile.name.substring(0, 1),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    title: Text(profile.name),
                    trailing: Text(
                      _scoreText(storage.dailyRecordFor(game, key, profile.id)),
                    ),
                  ),
                if (game != GameId.values.last) const Divider(),
              ],
              const SizedBox(height: 8),
              Text(
                '小提醒：家人各自用自己的手機、選同一天的挑戰，題目會完全相同；'
                '分數高低再碰面比。四款遊戲的每日成績都會列在上面。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('關閉'),
        ),
      ],
    ),
  );
}

String _scoreText(GameRecord? record) {
  if (record == null) return '未完成';
  return '${record.score} 分 · ${Formats.duration(record.seconds)}';
}
