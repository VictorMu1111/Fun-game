import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'data/storage.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await Storage.open();
  runApp(BrainGamesApp(storage: storage));
}

class BrainGamesApp extends StatefulWidget {
  const BrainGamesApp({super.key, required this.storage});

  final Storage storage;

  @override
  State<BrainGamesApp> createState() => _BrainGamesAppState();
}

class _BrainGamesAppState extends State<BrainGamesApp> {
  late ThemeMode _themeMode = _parse(widget.storage.themeMode);

  static ThemeMode _parse(String value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> _setThemeMode(ThemeMode mode) async {
    await widget.storage.setThemeMode(mode.name);
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '益智離線版',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: HomePage(
        storage: widget.storage,
        onThemeModeChanged: _setThemeMode,
      ),
    );
  }
}
