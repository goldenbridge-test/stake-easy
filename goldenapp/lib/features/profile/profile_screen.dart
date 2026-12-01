import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/models/user.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../backtest/backtest_screen.dart';
import '../exchanges/exchanges_screen.dart';
import '../feed/feed_navigation.dart';
import '../support/support_sheet.dart';
import 'account_info_screen.dart';
import 'models/profile_data.dart';
import 'profile_providers.dart';
import 'settings_screen.dart';

/// Profil, ouvert depuis l'avatar de l'Accueil et disposé comme le centre
/// utilisateur de la référence : avatar 72 et nom 22/600, identifiant à
/// copier, étiquettes de statut, ligne support, bloc « Mes tâches », deux
/// blocs côte à côte. Réglages par l'engrenage en haut à droite.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    Future<void> refresh() => refreshQuietly(ref, profileProvider.future);
    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        backgroundColor: p.canvas,
        actions: [
          IconButton(
            tooltip: 'Espace créateur',
            icon: const Icon(CupertinoIcons.person_badge_plus, size: 22),
            onPressed: () => openCreatorSpace(context),
          ),
          IconButton(
            tooltip: 'Paramètres',
            icon: const Icon(CupertinoIcons.gear, size: 22),
            onPressed: () => push(const SettingsScreen()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AsyncValueView<ProfileData?>(
        value: ref.watch(profileProvider),
        onRetry: () => ref.invalidate(profileProvider),
        onRefresh: refresh,
        isEmpty: (data) => data == null,
        emptyIcon: Icons.person_off_outlined,
        emptyMessage: 'Session terminée. Reconnectez-vous.',
        loadingMessage: 'Chargement du profil…',
        builder: (context, profile) {
          final data = profile!;
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _Identity(data: data, onOpen: () => push(const AccountInfoScreen())),
                const SizedBox(height: 20),
                BlockCard(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                        child: Icon(CupertinoIcons.headphones, size: 16, color: p.onAccent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Support GoldenBridge',
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: p.text,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: () => showSupportSheet(context),
                        child: const Text('Contacter'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Tasks(onGo: () => push(const BacktestScreen())),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: BlockCard(
                          title: 'Espace créateur',
                          onTitleTap: () => openCreatorSpace(context),
                          child: Text(
                            'Statistiques et publications',
                            style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: BlockCard(
                          title: 'Exchanges',
                          onTitleTap: () async {
                            await Navigator.of(
                              context,
                            ).push(MaterialPageRoute(builder: (_) => const ExchangesScreen()));
                            ref.invalidate(exchangeConnectionsProvider);
                          },
                          child: Text(
                            data.connections.isEmpty
                                ? 'Aucune connexion'
                                : '${data.connections.length} connexion${data.connections.length > 1 ? 's' : ''}',
                            style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Avatar 72, nom 22/600, identifiant copiable, étiquettes ; la ligne
/// entière ouvre les infos du compte (chevron).
class _Identity extends StatelessWidget {
  const _Identity({required this.data, required this.onOpen});

  final ProfileData data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final User user = data.user;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
            child: Text(
              user.initials,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: p.onAccent,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '@${user.username}',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copier l\'identifiant',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(CupertinoIcons.doc_on_doc, size: 15, color: p.textMuted),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: user.username));
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(const SnackBar(content: Text('Identifiant copié')));
                      },
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    if (data.walletAddress == null)
                      StatusBadge(label: 'Wallet non connecté', color: p.down)
                    else
                      StatusBadge(label: shortenAddress(data.walletAddress!), color: p.up),
                    StatusBadge(
                      label: user.isStaff ? 'Administrateur' : 'Standard',
                      color: user.isStaff ? p.violet : p.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_right, size: 16, color: p.textMuted),
        ],
      ),
    );
  }
}

/// « Mes tâches » : série de 7 jours (2 faits, en or), défi du jour avec
/// jalons sur une barre, bouton or plein. Données de démonstration.
class _Tasks extends StatelessWidget {
  const _Tasks({required this.onGo});

  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const done = 2;
    final muted = GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted);
    return BlockCard(
      title: 'Mes tâches',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Gagnez 26 points GLD aujourd\'hui',
            style: GoogleFonts.ibmPlexSans(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: p.text,
            ),
          ),
          Text('Fin dans 15 h 48 min', style: muted),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var day = 1; day <= 7; day++)
                Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: day == done ? p.accent : Colors.transparent,
                        border: Border.all(color: day <= done ? p.accent : p.surface2, width: 1.5),
                      ),
                      child: Text(
                        '$day',
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color:
                              day == done ? p.onAccent : (day < done ? p.accentText : p.textMuted),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(day <= done ? '+0' : '+', style: muted),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Lancez trois backtests cette semaine pour gagner des points',
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text('0', style: muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('3', style: muted),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: onGo,
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                  child: const Text('Go'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
