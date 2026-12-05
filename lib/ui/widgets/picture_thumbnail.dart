import 'package:material_ui/material_ui.dart';

/// 把完成圖畫成小縮圖（結果畫面、圖鑑共用）。
class PictureThumbnail extends StatelessWidget {
  const PictureThumbnail({
    super.key,
    required this.cells,
    required this.gridSize,
    this.dimension,
    this.background,
    this.foreground,
  });

  final List<bool> cells;
  final int gridSize;
  final double? dimension;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget painter = CustomPaint(
      painter: _PicturePainter(
        cells: cells,
        gridSize: gridSize,
        background: background ?? scheme.surfaceContainerHighest,
        foreground: foreground ?? scheme.onSurface,
      ),
    );
    final Widget clipped = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: painter,
    );
    if (dimension != null) {
      return SizedBox.square(dimension: dimension, child: clipped);
    }
    return AspectRatio(aspectRatio: 1, child: clipped);
  }
}

class _PicturePainter extends CustomPainter {
  _PicturePainter({
    required this.cells,
    required this.gridSize,
    required this.background,
    required this.foreground,
  });

  final List<bool> cells;
  final int gridSize;
  final Color background;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final double cell = size.width / gridSize;
    final double gap = cell * 0.06;
    final Paint paint = Paint()..color = foreground;
    for (var i = 0; i < cells.length && i < gridSize * gridSize; i++) {
      if (!cells[i]) continue;
      final int r = i ~/ gridSize;
      final int c = i % gridSize;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            c * cell + gap,
            r * cell + gap,
            cell - gap * 2,
            cell - gap * 2,
          ),
          Radius.circular(cell * 0.12),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PicturePainter oldDelegate) =>
      oldDelegate.cells != cells ||
      oldDelegate.gridSize != gridSize ||
      oldDelegate.background != background ||
      oldDelegate.foreground != foreground;
}
