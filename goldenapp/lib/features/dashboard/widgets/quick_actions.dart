import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/widgets/press_scale.dart';

class QuickAction {
  const QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Rangée de raccourcis (Backtest, Exchanges, Apprendre…).
class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Row(children: [for (final a in actions) Expanded(child: _ActionTile(action: a))]);
  }
}

/// Raccourci tracé comme la grille « Chat » de la référence : icône au
/// trait 24 à l'encre du texte, sans pastille, libellé 13 dessous ; la
/// case entière (≥ 64 de haut) est la cible tactile.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action});

  final QuickAction action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(8),
        child: PressScale(
          scale: 0.94,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(action.icon, color: p.text, size: 24),
                const SizedBox(height: 8),
                Text(
                  action.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
