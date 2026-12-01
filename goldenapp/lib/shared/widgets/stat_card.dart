import 'package:flutter/material.dart';

import 'cards.dart';

/// Indicateur sans fond : libellé gris 13, valeur 17, précision éventuelle.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.caption,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        HeroStat(label: label, value: value, valueColor: valueColor),
        if (caption != null) ...[
          const SizedBox(height: 2),
          // Jamais tronquée : la précision passe à la ligne sur petit écran.
          Text(caption!, style: text.labelMedium),
        ],
      ],
    );
  }
}

/// Grille de StatCard sur deux colonnes, rythme vertical de 20.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children, this.spacing = 16});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: children[i]),
            SizedBox(width: spacing),
            Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
          ],
        ),
      );
      if (i + 2 < children.length) rows.add(const SizedBox(height: 20));
    }
    return Column(children: rows);
  }
}
