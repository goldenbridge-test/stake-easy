import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/widgets/press_scale.dart';
import '../feed_providers.dart';
import '../feed_navigation.dart';
import '../feed_screen.dart';
import 'creator_avatar.dart';

/// Ouvre la feuille « Créer » du bouton + (profil créateur de la référence) ;
/// renvoie true si « Publication » est choisie.
Future<bool?> showCreateSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const SingleChildScrollView(child: _CreateSheet()),
  );
}

/// Feuille relevée sur la référence : ligne profil (avatar 28, 14/500),
/// trois cases 68 de haut teintées d'or (icône 24, libellé 14/600, rayon 8),
/// puis un bouton gris 40 vers l'espace créateur et le sujet du moment
/// (bloc bordé, « Rejoindre la discussion » en or).
class _CreateSheet extends ConsumerWidget {
  const _CreateSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final me = ref.watch(meCreatorProvider);
    void go(void Function(BuildContext) open) {
      final navigator = Navigator.of(context);
      navigator.pop();
      open(navigator.context);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: 'Mon profil créateur',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => go((c) => openCreator(c, me.id)),
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    CreatorAvatar(creator: me, size: 28),
                    const SizedBox(width: 10),
                    Text(
                      'Mon profil',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                    const Spacer(),
                    Icon(CupertinoIcons.chevron_right, size: 15, color: p.textMuted),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(
                child: _StartTile(icon: CupertinoIcons.pencil, label: 'Publication', enabled: true),
              ),
              SizedBox(width: 12),
              Expanded(child: _StartTile(icon: CupertinoIcons.graph_square, label: 'Graphique')),
              SizedBox(width: 12),
              Expanded(
                child: _StartTile(icon: CupertinoIcons.chart_bar_alt_fill, label: 'Sondage'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => go(openCreatorSpace),
            style: FilledButton.styleFrom(
              backgroundColor: p.fill,
              minimumSize: const Size.fromHeight(40),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              textStyle: GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            icon: const Icon(CupertinoIcons.square_grid_2x2, size: 20),
            label: const Text('Espace créateur'),
          ),
          const SizedBox(height: 16),
          _Topic(
            onJoin: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              showSearch(
                context: navigator.context,
                delegate: PostSearchDelegate(ref),
                query: '#DeFi',
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Case de départ. Graphique et Sondage n'ont pas encore de route côté
/// serveur : cases grisées, marquées « Bientôt ».
class _StartTile extends StatelessWidget {
  const _StartTile({required this.icon, required this.label, this.enabled = false});

  final IconData icon;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = enabled ? p.text : p.textMuted;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? label : '$label, bientôt disponible',
      excludeSemantics: true,
      child: PressScale(
        scale: 0.95,
        child: Material(
          // Cases teintées d'or en clair (référence), grises en sombre où la
          // teinte or virait au kaki.
          color:
              Theme.of(context).brightness == Brightness.dark
                  ? p.fill
                  : p.accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: enabled ? () => Navigator.of(context).pop(true) : null,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Icon(icon, size: 24, color: ink),
                  const SizedBox(height: 6),
                  Text(
                    enabled ? label : '$label · Bientôt',
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: enabled ? 14 : 12.5,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sujet du moment : « # DeFi », compteurs gris, lien or.
class _Topic extends StatelessWidget {
  const _Topic({required this.onJoin});

  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '#  DeFi',
            style: GoogleFonts.ibmPlexSans(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: p.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Publications qui en parlent',
            style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted),
          ),
          TextButton(
            onPressed: onJoin,
            style: TextButton.styleFrom(
              foregroundColor: p.accentText,
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
            ),
            child: const Text('Rejoindre la discussion'),
          ),
        ],
      ),
    );
  }
}
