import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/nonogram/nonogram_game.dart';

/// 數織盤面：提示數字 + 格子 + 手勢（點擊／拖曳／長按打叉）。
class NonogramBoard extends StatefulWidget {
  const NonogramBoard({
    super.key,
    required this.game,
    required this.onTapCell,
    required this.onDragCell,
    required this.onLongPressCell,
    this.enabled = true,
  });

  final NonogramGame game;
  final ValueChanged<int> onTapCell;
  final ValueChanged<int> onDragCell;
  final ValueChanged<int> onLongPressCell;
  final bool enabled;

  @override
  State<NonogramBoard> createState() => _NonogramBoardState();
}

class _NonogramBoardState extends State<NonogramBoard> {
  int? _lastDragIndex;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int n = widget.game.size;
    final int rowClueSlots = widget.game.puzzle.clues.rows.fold<int>(
      0,
      (int max, List<int> clue) => math.max(max, clue.length),
    );
    final int colClueSlots = widget.game.puzzle.clues.cols.fold<int>(
      0,
      (int max, List<int> clue) => math.max(max, clue.length),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 320;
        final double maxHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 320;
        final double widthUnits = n + rowClueSlots * 0.62 + 0.3;
        final double heightUnits = n + colClueSlots * 0.62 + 0.3;
        var cell = math.min(maxWidth / widthUnits, maxHeight / heightUnits);
        if (!cell.isFinite || cell <= 0) cell = 12;
        cell = cell.clamp(8.0, 44.0);
        final double clueSlot = cell * 0.62;
        final double left = rowClueSlots * clueSlot;
        final double top = colClueSlots * clueSlot;
        final double boardWidth = left + n * cell + 1;
        final double boardHeight = top + n * cell + 1;

        return Center(
          child: SizedBox(
            width: boardWidth,
            height: boardHeight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: widget.enabled
                  ? (TapUpDetails details) {
                      final int? index =
                          _cellAt(details.localPosition, left, top, cell, n);
                      if (index != null) widget.onTapCell(index);
                    }
                  : null,
              onLongPressStart: widget.enabled
                  ? (LongPressStartDetails details) {
                      final int? index = _cellAt(
                        details.localPosition,
                        left,
                        top,
                        cell,
                        n,
                      );
                      if (index != null) widget.onLongPressCell(index);
                    }
                  : null,
              onPanStart: widget.enabled
                  ? (DragStartDetails details) {
                      _lastDragIndex =
                          _cellAt(details.localPosition, left, top, cell, n);
                      if (_lastDragIndex != null) {
                        widget.onDragCell(_lastDragIndex!);
                      }
                    }
                  : null,
              onPanUpdate: widget.enabled
                  ? (DragUpdateDetails details) {
                      final int? index =
                          _cellAt(details.localPosition, left, top, cell, n);
                      if (index != null && index != _lastDragIndex) {
                        _lastDragIndex = index;
                        widget.onDragCell(index);
                      }
                    }
                  : null,
              onPanEnd: widget.enabled
                  ? (DragEndDetails details) => _lastDragIndex = null
                  : null,
              child: CustomPaint(
                painter: _NonogramPainter(
                  game: widget.game,
                  left: left,
                  top: top,
                  cell: cell,
                  scheme: scheme,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  int? _cellAt(Offset local, double left, double top, double cell, int n) {
    final double dx = local.dx - left;
    final double dy = local.dy - top;
    if (dx < 0 || dy < 0) return null;
    final int c = (dx / cell).floor();
    final int r = (dy / cell).floor();
    if (c < 0 || c >= n || r < 0 || r >= n) return null;
    return r * n + c;
  }
}

class _NonogramPainter extends CustomPainter {
  _NonogramPainter({
    required this.game,
    required this.left,
    required this.top,
    required this.cell,
    required this.scheme,
  });

  final NonogramGame game;
  final double left;
  final double top;
  final double cell;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = game.size;
    final double boardWidth = n * cell;
    final double boardHeight = n * cell;

    canvas.drawRect(Offset.zero & size, Paint()..color = scheme.surface);

    final Paint filledPaint = Paint()..color = scheme.onSurface;
    final Paint wrongPaint = Paint()..color = scheme.error;
    final Paint crossPaint = Paint()
      ..color = scheme.onSurfaceVariant
      ..strokeWidth = math.max(1.2, cell * 0.09)
      ..strokeCap = StrokeCap.round;

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final int index = r * n + c;
        final Rect rect = Rect.fromLTWH(
          left + c * cell,
          top + r * cell,
          cell,
          cell,
        );
        if (game.isFilled(index)) {
          canvas.drawRect(
            rect,
            game.isWrong(index) ? wrongPaint : filledPaint,
          );
        } else if (game.isCrossed(index)) {
          final double inset = cell * 0.3;
          canvas.drawLine(
            rect.topLeft + Offset(inset, inset),
            rect.bottomRight - Offset(inset, inset),
            crossPaint,
          );
          canvas.drawLine(
            rect.topRight + Offset(-inset, inset),
            rect.bottomLeft + Offset(inset, -inset),
            crossPaint,
          );
        }
      }
    }

    final Paint gridPaint = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 0.6;
    final Paint boldPaint = Paint()
      ..color = scheme.onSurface.withValues(alpha: 0.55)
      ..strokeWidth = 1.5;

    for (var i = 0; i <= n; i++) {
      final Paint paint = i % 5 == 0 ? boldPaint : gridPaint;
      final double x = left + i * cell;
      final double y = top + i * cell;
      canvas.drawLine(Offset(x, top), Offset(x, top + boardHeight), paint);
      canvas.drawLine(Offset(left, y), Offset(left + boardWidth, y), paint);
    }

    final TextStyle style = TextStyle(
      color: scheme.onSurfaceVariant,
      fontSize: math.max(6, cell * 0.44),
      fontWeight: FontWeight.w600,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final double clueSlot = cell * 0.62;

    for (var r = 0; r < n; r++) {
      final List<int> clue = game.puzzle.clues.rows[r];
      for (var k = 0; k < clue.length; k++) {
        final TextPainter painter = TextPainter(
          text: TextSpan(text: '${clue[k]}', style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        final double x = left - (clue.length - k) * clueSlot;
        painter.paint(
          canvas,
          Offset(
            x + (clueSlot - painter.width) / 2,
            top + r * cell + (cell - painter.height) / 2,
          ),
        );
      }
    }

    for (var c = 0; c < n; c++) {
      final List<int> clue = game.puzzle.clues.cols[c];
      for (var k = 0; k < clue.length; k++) {
        final TextPainter painter = TextPainter(
          text: TextSpan(text: '${clue[k]}', style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        final double y = top - (clue.length - k) * clueSlot;
        painter.paint(
          canvas,
          Offset(
            left + c * cell + (cell - painter.width) / 2,
            y + (clueSlot - painter.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NonogramPainter oldDelegate) => true;
}
