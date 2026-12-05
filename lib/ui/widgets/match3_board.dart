import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../engine/match3/match3_game.dart';

/// 三消盤面：以程式繪製的寶石、特殊寶石與果凍格。
class Match3BoardView extends StatelessWidget {
  const Match3BoardView({
    super.key,
    required this.game,
    required this.selectedIndex,
    required this.onTapCell,
    this.enabled = true,
  });

  final Match3Game game;
  final int? selectedIndex;
  final ValueChanged<int> onTapCell;
  final bool enabled;

  static const List<Color> _colors = <Color>[
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFDD835),
    Color(0xFF8E24AA),
    Color(0xFFFB8C00),
    Color(0xFF00ACC1),
  ];

  static const List<IconData> _icons = <IconData>[
    Icons.favorite,
    Icons.water_drop,
    Icons.eco,
    Icons.star,
    Icons.hexagon,
    Icons.local_fire_department,
    Icons.bolt,
  ];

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
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: <Widget>[
                  for (var row = 0; row < Match3Game.size; row++)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          for (var col = 0; col < Match3Game.size; col++)
                            Expanded(
                              child: _cell(
                                index: row * Match3Game.size + col,
                                scheme: scheme,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cell({required int index, required ColorScheme scheme}) {
    final Match3Gem? gem = game.gemAt(index);
    final bool selected = selectedIndex == index;
    final bool hasJelly = game.jellyAt(index);
    final Color color = gem != null && gem.type >= 0
        ? _colors[gem.type % _colors.length]
        : scheme.surface;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onTapCell(index) : null,
        child: AnimatedScale(
          scale: selected ? 0.9 : 1,
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              color: hasJelly
                  ? const Color(0xFF81D4FA).withValues(alpha: 0.45)
                  : scheme.surface.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(9),
              border: selected
                  ? Border.all(color: scheme.primary, width: 2.5)
                  : null,
            ),
            child: gem == null
                ? null
                : Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (hasJelly)
                        Center(
                          child: Icon(
                            Icons.water_drop,
                            size: 12,
                            color: Colors.blue.shade700.withValues(alpha: 0.35),
                          ),
                        ),
                      Center(child: _gemBody(gem, color)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _gemBody(Match3Gem gem, Color color) {
    if (gem.isRainbow) {
      return Container(
        margin: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: <Color>[
              Color(0xFFE53935),
              Color(0xFFFDD835),
              Color(0xFF43A047),
              Color(0xFF1E88E5),
              Color(0xFF8E24AA),
              Color(0xFFE53935),
            ],
          ),
        ),
        child: const Center(
          child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
        ),
      );
    }
    final IconData icon = _icons[gem.type % _icons.length];
    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color,
        shape: gem.type.isEven ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: gem.type.isEven ? null : BorderRadius.circular(8),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: Icon(
              icon,
              color: Colors.white.withValues(alpha: 0.9),
              size: 18,
            ),
          ),
          if (gem.special != Match3Special.none)
            Center(
              child: Icon(
                _specialIcon(gem.special),
                color: Colors.white,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  IconData _specialIcon(Match3Special special) => switch (special) {
    Match3Special.none => Icons.circle,
    Match3Special.rocketH => Icons.swap_horiz,
    Match3Special.rocketV => Icons.swap_vert,
    Match3Special.bomb => Icons.brightness_7,
    Match3Special.rainbow => Icons.auto_awesome,
  };
}
