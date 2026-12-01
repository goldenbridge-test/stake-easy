import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../utils/formatters.dart';
import '../utils/motion.dart';

/// Étiquette de statut teintée (ouverte, scellée, terminée…) : rayon 4,
/// texte 12/500, comme « Regular » ou « Failed » sur la référence.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Montant ou pourcentage de P&L coloré (hausse, baisse), chiffres tabulaires.
class PnlText extends StatelessWidget {
  const PnlText(this.value, {super.key, this.percent = false, this.fontSize = 14});

  final double value;
  final bool percent;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color =
        value > 0
            ? p.up
            : value < 0
            ? p.down
            : p.textMuted;
    return Text(
      percent ? formatPercent(value) : formatSignedUsd(value),
      style: GoogleFonts.ibmPlexSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        color: color,
        fontFeatures: tabularFigures,
      ),
    );
  }
}

/// Rond de 28 à l'initiale de l'actif, à la place d'un logo de jeton
/// (aucune image de marque) : fond surface 2, lettres 11/600.
class AssetMonogram extends StatelessWidget {
  const AssetMonogram({super.key, required this.symbol, this.size = 28, this.tinted = false});

  final String symbol;
  final double size;

  /// Fond teinté propre à l'actif (listes de marché), lettres blanches.
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final letters = symbol.length > 3 ? symbol.substring(0, 3) : symbol;
    // Teinte tirée du symbole, saturation et clarté fixes : blanc ≥ 4,5:1.
    final hue = symbol.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) % 360).toDouble();
    final fill = tinted ? HSLColor.fromAHSL(1, hue, 0.45, 0.34).toColor() : p.surface2;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
        child: Text(
          letters.toUpperCase(),
          maxLines: 1,
          style: GoogleFonts.ibmPlexSans(
            fontSize: size * 0.36,
            fontWeight: FontWeight.w600,
            color: tinted ? Colors.white : p.text,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }
}

/// Petite étiquette grise (levier « 5x », exchange), comme « 10x » sur la
/// référence : fond [AppPalette.fill], rayon 2, texte 10,5 gris.
class MiniTag extends StatelessWidget {
  const MiniTag(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(2)),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.ibmPlexSans(fontSize: 10.5, color: p.textMuted),
      ),
    );
  }
}

/// Pastille de variation pleine (liste des marchés) : fond vert ou rouge,
/// texte [AppPalette.onTrend] 14/500, 76 × 32, rayon 6. Zéro : fond gris.
class TrendPill extends StatelessWidget {
  const TrendPill(this.percent, {super.key});

  final double percent;

  static const double width = 76;
  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (fill, ink) =
        percent > 0
            ? (p.up, p.onTrend)
            : percent < 0
            ? (p.down, p.onTrend)
            : (p.surface2, p.text);
    return Container(
      constraints: const BoxConstraints(minWidth: width, minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6)),
      child: Text(
        formatPercent(percent),
        maxLines: 1,
        style: GoogleFonts.ibmPlexSans(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: ink,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}

/// Puces de filtre : l'active sur fond surface, texte plein ; les autres en
/// texte gris sans fond. 26 de haut, rayon 4, texte 13 ; zone tactile 48.
class ChoicePills<T> extends StatelessWidget {
  const ChoicePills({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: [
        for (final option in options)
          _Pill(
            label: labelOf(option),
            selected: option == selected,
            onTap: () => onSelected(option),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      excludeSemantics: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: AnimatedContainer(
            duration: motionDuration(context, Motion.fast),
            curve: Motion.ease,
            constraints: const BoxConstraints(minHeight: 26),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? p.fill : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 13,
                  color: selected ? p.text : p.textMuted,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
