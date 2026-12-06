import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../data/storage.dart';
import 'profile_sheet.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.storage,
    required this.onThemeModeChanged,
  });

  final Storage storage;
  final Future<void> Function(ThemeMode mode) onThemeModeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Storage get storage => widget.storage;

  late ThemeMode _themeMode = switch (storage.themeMode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  late bool _haptics = storage.haptics;
  late bool _sound = storage.sound;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<Profile> profiles = storage.profiles();
    final Profile active = storage.activeProfile;

    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: <Widget>[
          _sectionTitle(theme, '外觀'),
          _appearanceCard(theme),
          _sectionTitle(theme, '遊戲體驗'),
          _experienceCard(),
          _sectionTitle(theme, '玩家'),
          _playersCard(theme, profiles, active),
          _sectionTitle(theme, '資料'),
          _dataCard(),
          _sectionTitle(theme, '關於'),
          _aboutCard(theme),
        ],
      ),
    );
  }

  Widget _sectionTitle(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _appearanceCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.palette_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('主題', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const <ButtonSegment<ThemeMode>>[
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    label: Text('系統'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    label: Text('淺色'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    label: Text('深色'),
                  ),
                ],
                selected: <ThemeMode>{_themeMode},
                onSelectionChanged: (Set<ThemeMode> selection) {
                  _changeTheme(selection.first);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _experienceCard() {
    return Card(
      child: Column(
        children: <Widget>[
          SwitchListTile(
            secondary: const Icon(Icons.vibration),
            title: const Text('震動回饋'),
            subtitle: const Text('點格子、插旗時輕微震動'),
            value: _haptics,
            onChanged: (bool value) async {
              setState(() => _haptics = value);
              await storage.setHaptics(value);
            },
          ),
          const Divider(height: 1),
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_outlined),
            title: const Text('音效'),
            subtitle: const Text('點擊時播放系統音效'),
            value: _sound,
            onChanged: (bool value) async {
              setState(() => _sound = value);
              await storage.setSound(value);
            },
          ),
        ],
      ),
    );
  }

  Widget _playersCard(ThemeData theme, List<Profile> profiles, Profile active) {
    return Card(
      child: Column(
        children: <Widget>[
          for (final Profile profile in profiles)
            _profileTile(profile, active, theme),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                Icons.person_add_alt_1,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            title: const Text('新增家人'),
            subtitle: const Text('每個人有獨立的紀錄與每日成績'),
            onTap: _addProfile,
          ),
        ],
      ),
    );
  }

  Widget _profileTile(Profile profile, Profile active, ThemeData theme) {
    final bool isActive = profile.id == active.id;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            profilePalette[profile.colorIndex % profilePalette.length],
        foregroundColor: Colors.white,
        child: Text(profile.name.substring(0, 1)),
      ),
      title: Text(profile.name),
      subtitle: isActive ? const Text('目前玩家') : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            tooltip: '改名',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _renameProfile(profile),
          ),
          IconButton(
            tooltip: '刪除',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _deleteProfile(profile),
          ),
        ],
      ),
      onTap: () async {
        await storage.setActiveProfile(profile.id);
        if (mounted) setState(() {});
      },
    );
  }

  Widget _dataCard() {
    return Card(
      child: Column(
        children: <Widget>[
          for (final GameId game in GameId.values) ...<Widget>[
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text('清除${game.label}紀錄'),
              subtitle: Text(
                game.tracksAttempts
                    ? '分數、Top 10、勝率、連勝、每日完成狀態'
                    : '分數、Top 10、每日完成狀態',
              ),
              onTap: () => _clearRecords(game),
            ),
            const Divider(height: 1),
          ],
          ListTile(
            leading: const Icon(Icons.map_outlined),
            title: const Text('重設三消戰役進度'),
            subtitle: const Text('只保留第 1 關，不影響分數紀錄'),
            onTap: _clearCampaign,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('清空數織圖鑑'),
            subtitle: const Text('移除所有收藏的完成圖'),
            onTap: _clearGallery,
          ),
        ],
      ),
    );
  }

  Widget _aboutCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text('🧠', style: theme.textTheme.headlineSmall),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '益智離線版',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('版本 1.1.3', style: theme.textTheme.labelSmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '數織、踩地雷、2048 與寶石消消樂的家人同樂版。\n'
              '沒有網路權限、沒有廣告、沒有追蹤、沒有帳號；'
              '所有紀錄都只存在這台手機。',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await widget.onThemeModeChanged(mode);
    if (mounted) setState(() {});
  }

  Future<void> _addProfile() async {
    final Profile? created = await showAddProfileDialog(context, storage);
    if (created != null && mounted) setState(() {});
  }

  Future<void> _renameProfile(Profile profile) async {
    final controller = TextEditingController(text: profile.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('修改名字'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 12,
          decoration: const InputDecoration(labelText: '名字'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.of(dialogContext).pop(value);
            },
            child: const Text('儲存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !mounted) return;
    await storage.updateProfile(profile.copyWith(name: name));
    if (mounted) setState(() {});
  }

  Future<void> _deleteProfile(Profile profile) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('刪除「${profile.name}」？'),
        content: const Text('之後可以重新新增，但舊紀錄仍會保留原本的名字。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removed = await storage.deleteProfile(profile.id);
    if (!mounted) return;
    setState(() {});
    if (!removed) _snack('至少要保留一位玩家。');
  }

  Future<void> _clearRecords(GameId game) async {
    final bool confirmed = await _confirm(
      title: '清除${game.label}紀錄？',
      message: '所有分數、Top 10 與每日完成狀態都會刪除，無法復原。',
    );
    if (!confirmed) return;
    await storage.clearRecords(gameId: game);
    if (game.tracksAttempts) {
      await storage.clearAttempts(gameId: game);
    }
    if (!mounted) return;
    setState(() {});
    _snack('已清除${game.label}紀錄。');
  }

  Future<void> _clearCampaign() async {
    final bool confirmed = await _confirm(
      title: '重設三消戰役？',
      message: '所有關卡完成狀態都會清除，只剩第 1 關可以玩（不影響分數紀錄）。',
    );
    if (!confirmed) return;
    await storage.resetMatch3Progress();
    if (!mounted) return;
    setState(() {});
    _snack('已重設三消戰役進度。');
  }

  Future<void> _clearGallery() async {
    final bool confirmed = await _confirm(
      title: '清空圖鑑？',
      message: '所有收藏的完成圖都會移除（不影響分數紀錄）。',
    );
    if (!confirmed) return;
    await storage.clearGallery();
    if (!mounted) return;
    setState(() {});
    _snack('已清空數織圖鑑。');
  }

  Future<bool> _confirm({
    required String title,
    required String message,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('確定'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
