import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';

/// Pop-up d'avis tracé comme celui de la référence : bloc rayon 12, logo
/// GoldenBridge centré, titre 16/600 et texte 14 alignés à gauche, bouton or
/// plein pleine largeur ; action secondaire en texte gris dessous.
/// Renvoie true si l'action principale est choisie.
Future<bool> showNoticeDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (context) => _NoticeDialog(
          title: title,
          message: message,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
        ),
  );
  return confirmed ?? false;
}

class _NoticeDialog extends StatelessWidget {
  const _NoticeDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? cancelLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/image.png', height: 56, excludeFromSemantics: true),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.text, height: 1.45),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              child: Text(confirmLabel),
            ),
            if (cancelLabel != null)
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(
                  foregroundColor: p.textMuted,
                  minimumSize: const Size.fromHeight(44),
                ),
                child: Text(cancelLabel!),
              ),
          ],
        ),
      ),
    );
  }
}
