import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import 'press_scale.dart';

/// Groupe de contenu posé sur le fond, sans boîte : l'espace et, au besoin,
/// un filet séparent les groupes. [color] ne sert qu'aux éléments qui se
/// touchent vraiment (option sélectionnable) ; [borderColor] marque la sélection.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final card = Material(
      color: color ?? Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: borderColor == null ? BorderSide.none : BorderSide(color: borderColor!, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
    return onTap == null ? card : PressScale(child: card);
  }
}

/// Bloc des écrans d'accueil de la référence : fond [AppPalette.card] posé
/// sur [AppPalette.canvas], rayon 12, marge interne 16, sans bordure ni
/// ombre. En-tête facultatif « Titre  › » (16/500), touchable si [onTitleTap].
class BlockCard extends StatelessWidget {
  const BlockCard({
    super.key,
    required this.child,
    this.title,
    this.titleTrailing,
    this.onTitleTap,
    this.padding = const EdgeInsets.all(16),
    this.bleed = false,
  });

  final Widget child;
  final String? title;

  /// Élément à droite du titre (remplace le chevron).
  final Widget? titleTrailing;
  final VoidCallback? onTitleTap;
  final EdgeInsetsGeometry padding;

  /// Contenu bord à bord (liste dont les lignes ont leur propre marge de
  /// 16) : seul l'en-tête garde la marge latérale.
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget? header;
    if (title != null) {
      header = Row(
        children: [
          Expanded(
            child: Text(
              title!,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: p.text,
              ),
            ),
          ),
          if (titleTrailing != null)
            titleTrailing!
          else if (onTitleTap != null)
            Icon(CupertinoIcons.chevron_right, size: 16, color: p.textMuted),
        ],
      );
      if (onTitleTap != null) {
        header = Semantics(
          button: true,
          child: InkWell(
            onTap: onTitleTap,
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: header),
          ),
        );
      } else {
        header = Padding(padding: const EdgeInsets.only(bottom: 12), child: header);
      }
    }
    if (header != null && bleed) {
      header = Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: header);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
      padding: bleed ? const EdgeInsets.symmetric(vertical: 4) : padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (header != null) header, child],
      ),
    );
  }
}

/// Chiffre principal nu : petit libellé gris, gros nombre (34, graisse 500),
/// ligne de variation dessous, puis stats secondaires.
class HeroBalanceCard extends StatelessWidget {
  const HeroBalanceCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.change,
    this.footer,
  });

  final String label;
  final String value;
  final String? caption;

  /// Variation colorée sous le chiffre (ex. P&L), facultative.
  final Widget? change;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: text.displayLarge),
        ),
        if (change != null) ...[const SizedBox(height: 4), change!],
        if (caption != null) ...[const SizedBox(height: 4), Text(caption!, style: text.bodySmall)],
        if (footer != null) ...[const SizedBox(height: 20), footer!],
      ],
    );
  }
}

/// Stat secondaire : libellé gris 13 au-dessus, valeur 17 dessous.
class HeroStat extends StatelessWidget {
  const HeroStat({super.key, required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: text.titleLarge?.copyWith(
              color: valueColor ?? context.palette.text,
              fontFeatures: tabularFigures,
            ),
          ),
        ),
      ],
    );
  }
}
