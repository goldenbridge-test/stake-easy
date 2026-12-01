import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';

/// Onglets texte alignés à gauche, l'actif souligné d'un trait court centré.
/// Utilise le DefaultTabController parent ; le trait glisse d'un onglet à
/// l'autre selon sa durée (zéro en mouvement réduit, voir HomeScreen).
class AccentTabBar extends StatelessWidget implements PreferredSizeWidget {
  const AccentTabBar({super.key, required this.tabs, this.fontSize = 16});

  final List<String> tabs;
  final double fontSize;

  static const double height = 44;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 12),
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.label,
      indicator: _ShortBarIndicator(color: p.accent),
      labelColor: p.text,
      unselectedLabelColor: p.textMuted,
      // Actif 600 plein, inactifs 400 gris, comme les onglets de la référence.
      labelStyle: GoogleFonts.ibmPlexSans(fontSize: fontSize, fontWeight: FontWeight.w600),
      unselectedLabelStyle: GoogleFonts.ibmPlexSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
      ),
      // Retour visuel à l'appui seulement (pas de fond au survol ni au focus souris).
      overlayColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.pressed)
                ? p.text.withValues(alpha: 0.06)
                : Colors.transparent,
      ),
      splashBorderRadius: BorderRadius.circular(8),
      tabs: [for (final t in tabs) Tab(text: t, height: height)],
    );
  }
}

/// Trait plein de 16 × 3 dp sous le libellé, centré.
class _ShortBarIndicator extends Decoration {
  const _ShortBarIndicator({required this.color});

  final Color color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _ShortBarPainter(color);
}

class _ShortBarPainter extends BoxPainter {
  _ShortBarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    const w = 16.0;
    const h = 3.0;
    final rect = Rect.fromLTWH(
      offset.dx + (size.width - w) / 2,
      offset.dy + size.height - h - 3,
      w,
      h,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
      Paint()..color = color,
    );
  }
}
