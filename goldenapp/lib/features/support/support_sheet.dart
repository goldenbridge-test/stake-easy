import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';

/// Feuille d'aide (icône support de l'Accueil, Profil, Réglages).
void showSupportSheet(BuildContext context) => showInfoSheet(
  context,
  title: 'Aide et support',
  lines: const [
    'Réponse sous 24 h ouvrées, en français.',
    'Questions sur la stratégie : rubrique Apprendre.',
    'Problème de connexion exchange : Profil > Infos du compte.',
  ],
);

/// Feuille simple : titre 18/600 et lignes de texte 15.
void showInfoSheet(BuildContext context, {required String title, required List<String> lines}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (context) {
      final p = context.palette;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(height: 8),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(line, style: GoogleFonts.ibmPlexSans(fontSize: 15, color: p.text)),
              ),
          ],
        ),
      );
    },
  );
}
