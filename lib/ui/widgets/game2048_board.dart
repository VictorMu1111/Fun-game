import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/game2048/game2048_game.dart';

/// 2048 盤面：方塊配色、滑動手勢與自適應大小。
class Game2048BoardView extends StatelessWidget {
  const Game2048BoardView({
    super.key,
    required this.game,
    required this.onMove,
    this.enabled = true,
  });

  final Game2048Game game;
  final ValueChanged<MoveDirection> onMove;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = math.min(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 360,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 360,
        );
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanEnd: enabled
                  ? (DragEndDetails details) {
                      final Offset velocity = details.velocity.pixelsPerSecond;
                      if (velocity.distance < 80) return;
                      if (velocity.dx.abs() > velocity.dy.abs()) {
                        onMove(
                          velocity.dx > 0
                              ? MoveDirection.right
                              : MoveDirection.left,
                        );
                      } else {
                        onMove(
                          velocity.dy > 0
                              ? MoveDirection.down
                              : MoveDirection.up,
                        );
                      }
                    }
                  : null,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: <Widget>[
                    for (var row = 0; row < game.size; row++)
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            for (var col = 0; col < game.size; col++)
                              Expanded(
                                child: _tile(
                                  game.cellAt(row * game.size + col),
                                  scheme,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tile(int value, ColorScheme scheme) {
    final Color background = _tileColor(value, scheme);
    final Color foreground = value <= 4
        ? const Color(0xFF4A4035)
        : Colors.white;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: value == 0
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Text(
                    '$value',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Color _tileColor(int value, ColorScheme scheme) {
    if (value == 0) return scheme.surface.withValues(alpha: 0.5);
    if (value <= 2) return const Color(0xFFEEE4DA);
    if (value == 4) return const Color(0xFFEDE0C8);
    if (value == 8) return const Color(0xFFF2B179);
    if (value == 16) return const Color(0xFFF59563);
    if (value == 32) return const Color(0xFFF67C5F);
    if (value == 64) return const Color(0xFFF65E3B);
    if (value == 128) return const Color(0xFFEDCF72);
    if (value == 256) return const Color(0xFFEDCC61);
    if (value == 512) return const Color(0xFFEDC850);
    if (value == 1024) return const Color(0xFFEDC53F);
    if (value == 2048) return const Color(0xFFEDC22E);
    return const Color(0xFF3C3A32);
  }
}
