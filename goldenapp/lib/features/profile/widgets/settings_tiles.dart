import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';

// Briques des écrans de réglages, relevées sur la référence (Settings,
// Account Info) : lignes de 56, titre 16/500, valeur grise 14 et chevron à
// droite, titres de section gris 14, bande grise de 8 entre les groupes.

/// Ligne de réglage. Sans [onTap], ni chevron ni retour à l'appui.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.title,
    this.value,
    this.icon,
    this.onTap,
    this.trailing,
  });

  final String title;
  final String? value;

  /// Icône au trait 22 devant le titre (Account Info).
  final IconData? icon;
  final VoidCallback? onTap;

  /// Remplace la valeur et le chevron (coche de l'écran Thème).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 22, color: p.text), const SizedBox(width: 12)],
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
              if (trailing != null)
                trailing!
              else ...[
                if (value case final v? when v.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      v,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
                    ),
                  ),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  Icon(CupertinoIcons.chevron_right, size: 15, color: p.textMuted),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Titre de groupe gris 14 (« Préférences », « Autres »).
class SettingsSectionTitle extends StatelessWidget {
  const SettingsSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          title,
          style: GoogleFonts.ibmPlexSans(fontSize: 14, color: context.palette.textMuted),
        ),
      ),
    );
  }
}

/// Bande de 8 entre deux groupes : gris F5 en clair, surface en sombre.
class SectionBand extends StatelessWidget {
  const SectionBand({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(height: 8, color: p.canvas == p.bg ? p.surface : p.canvas);
  }
}
