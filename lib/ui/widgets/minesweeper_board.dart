import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/minesweeper/minesweeper_game.dart';

/// 踩地雷盤面：隱藏格、數字、旗子、地雷。
class MinesweeperBoardView extends StatelessWidget {
  const MinesweeperBoardView({
    super.key,
    required this.game,
    required this.onTapCell,
    required this.onLongPressCell,
    this.enabled = true,
  });

  final MinesweeperGame game;
  final ValueChanged<int> onTapCell;
  final ValueChanged<int> onLongPressCell;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 320;
        final double maxHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 320;
        var cell = math.min(maxWidth / game.cols, maxHeight / game.rows);
        if (!cell.isFinite || cell <= 0) cell = 12;
        cell = cell.clamp(8.0, 44.0);
        final double width = game.cols * cell;
        final double height = game.rows * cell;

        return Center(
          child: InteractiveViewer(
            maxScale: 4,
            minScale: 1,
            child: SizedBox(
              width: width,
              height: height,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: enabled
                    ? (TapUpDetails details) {
                        final int? index = _cellAt(details.localPosition, cell);
                        if (index != null) onTapCell(index);
                      }
                    : null,
                onLongPressStart: enabled
                    ? (LongPressStartDetails details) {
                        final int? index = _cellAt(details.localPosition, cell);
                        if (index != null) onLongPressCell(index);
                      }
                    : null,
                child: CustomPaint(
                  painter: _MinesweeperPainter(
                    game: game,
                    cell: cell,
                    scheme: scheme,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  int? _cellAt(Offset local, double cell) {
    final int c = (local.dx / cell).floor();
    final int r = (local.dy / cell).floor();
    if (c < 0 || c >= game.cols || r < 0 || r >= game.rows) return null;
    return r * game.cols + c;
  }
}

class _MinesweeperPainter extends CustomPainter {
  _MinesweeperPainter({
    required this.game,
    required this.cell,
    required this.scheme,
  });

  final MinesweeperGame game;
  final double cell;
  final ColorScheme scheme;

  static const List<Color> _lightNumbers = <Color>[
    Color(0xFF1976D2),
    Color(0xFF2E7D32),
    Color(0xFFD32F2F),
    Color(0xFF6A1B9A),
    Color(0xFFEF6C00),
    Color(0xFF00838F),
    Color(0xFF37474F),
    Color(0xFF616161),
  ];
  static const List<Color> _darkNumbers = <Color>[
    Color(0xFF64B5F6),
    Color(0xFF81C784),
    Color(0xFFE57373),
    Color(0xFFBA68C8),
    Color(0xFFFFB74D),
    Color(0xFF4DD0E1),
    Color(0xFFB0BEC5),
    Color(0xFF9E9E9E),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = scheme.surfaceContainerHighest,
    );
    final List<Color> numbers =
        scheme.brightness == Brightness.dark ? _darkNumbers : _lightNumbers;

    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        final int index = r * game.cols + c;
        final Rect rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        final bool revealed = game.isRevealed(index);

        if (!revealed) {
          final RRect hidden = RRect.fromRectAndRadius(
            rect.deflate(cell * 0.04),
            Radius.circular(cell * 0.12),
          );
          canvas.drawRRect(
            hidden,
            Paint()..color = scheme.surfaceContainerLow,
          );
          canvas.drawRRect(
            hidden,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8
              ..color = scheme.outlineVariant,
          );
          if (game.isFlagged(index)) {
            _drawFlag(
              canvas,
              rect,
              game.isWrongFlag(index) ? scheme.error : scheme.onSurface,
            );
            if (game.isWrongFlag(index)) {
              _drawCross(canvas, rect, scheme.error);
            }
          }
          continue;
        }

        canvas.drawRect(
          rect,
          Paint()
            ..color = game.isMine(index)
                ? (scheme.brightness == Brightness.dark
                    ? scheme.errorContainer
                    : scheme.error.withValues(alpha: 0.16))
                : scheme.surface,
        );
        canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.5
            ..color = scheme.outlineVariant,
        );

        if (game.isMine(index)) {
          _drawMine(canvas, rect, scheme.error);
          continue;
        }
        final int count = game.adjacentMinesAt(index);
        if (count > 0) {
          _drawText(
            canvas,
            rect,
            '$count',
            numbers[(count - 1).clamp(0, numbers.length - 1)],
            cell * 0.56,
          );
        }
      }
    }
  }

  void _drawText(
    Canvas canvas,
    Rect rect,
    String text,
    Color color,
    double fontSize,
  ) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        rect.left + (rect.width - painter.width) / 2,
        rect.top + (rect.height - painter.height) / 2,
      ),
    );
  }

  void _drawFlag(Canvas canvas, Rect rect, Color color) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1.4, cell * 0.08)
      ..strokeCap = StrokeCap.round;
    final double cx = rect.center.dx;
    final double right = rect.left + rect.width * 0.72;
    final double top = rect.top + rect.height * 0.24;
    final double bottom = rect.top + rect.height * 0.76;
    canvas.drawLine(Offset(cx, top), Offset(cx, bottom), paint);
    final Path flag = Path()
      ..moveTo(cx, top)
      ..lineTo(right, top + rect.height * 0.11)
      ..lineTo(cx, top + rect.height * 0.22)
      ..close();
    canvas.drawPath(flag, Paint()..color = color);
    canvas.drawLine(
      Offset(cx - rect.width * 0.14, bottom),
      Offset(cx + rect.width * 0.14, bottom),
      paint,
    );
  }

  void _drawMine(Canvas canvas, Rect rect, Color color) {
    final Offset center = rect.center;
    final double radius = rect.width * 0.19;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1.2, cell * 0.06)
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, Paint()..color = color);
    for (var i = 0; i < 8; i++) {
      final double angle = i * math.pi / 4;
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * (radius * 1.15),
        center + Offset(math.cos(angle), math.sin(angle)) * (radius * 1.9),
        paint,
      );
    }
  }

  void _drawCross(Canvas canvas, Rect rect, Color color) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = math.max(2, cell * 0.1)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rect.left + rect.width * 0.2, rect.top + rect.height * 0.2),
      Offset(rect.right - rect.width * 0.2, rect.bottom - rect.height * 0.2),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right - rect.width * 0.2, rect.top + rect.height * 0.2),
      Offset(rect.left + rect.width * 0.2, rect.bottom - rect.height * 0.2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _MinesweeperPainter oldDelegate) => true;
}
