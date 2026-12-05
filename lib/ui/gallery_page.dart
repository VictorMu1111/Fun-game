import 'package:material_ui/material_ui.dart';

import '../core/formats.dart';
import '../data/models.dart';
import '../data/storage.dart';
import 'widgets/picture_thumbnail.dart';

/// 數織圖鑑：每一局完成的作品都會收藏在這裡。
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key, required this.storage});

  final Storage storage;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<GalleryEntry> entries = widget.storage.gallery();
    return Scaffold(
      appBar: AppBar(title: const Text('數織圖鑑')),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.photo_library_outlined,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text('還沒有收藏', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      '完成一局數織，完成圖就會自動收藏到這裡。',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.82,
              ),
              itemCount: entries.length,
              itemBuilder: (BuildContext context, int index) {
                final GalleryEntry entry = entries[index];
                return Card(
                  child: InkWell(
                    onTap: () => _showEntry(entry),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: PictureThumbnail(
                              cells: entry.decodeCells(),
                              gridSize: entry.size,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${entry.size}×${entry.size} · ${entry.playerName}',
                            style: theme.textTheme.labelMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            Formats.date(entry.completedAt),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showEntry(GalleryEntry entry) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${entry.size}×${entry.size} 作品'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: PictureThumbnail(
                    cells: entry.decodeCells(),
                    gridSize: entry.size,
                    dimension: 240,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${entry.playerName} · ${Formats.duration(entry.seconds)}',
                ),
                Text(
                  Formats.dateTime(entry.completedAt),
                  style: Theme.of(dialogContext).textTheme.bodySmall,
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
}
