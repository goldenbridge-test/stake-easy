import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../exchanges/exchanges_screen.dart';
import 'models/profile_data.dart';
import 'profile_providers.dart';
import 'widgets/settings_tiles.dart';

/// Infos du compte, comme Account Info sur la référence : bloc bordé (filet
/// de 1, rayon 12) avec avatar, nom, étiquette dans le coin et lignes
/// libellé / valeur ; lignes à icône ; gros bouton gris de déconnexion en pied.
class AccountInfoScreen extends ConsumerStatefulWidget {
  const AccountInfoScreen({super.key});

  @override
  ConsumerState<AccountInfoScreen> createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends ConsumerState<AccountInfoScreen> {
  bool _showEmail = false;

  Future<void> _logout() async {
    final confirmed = await showNoticeDialog(
      context,
      title: 'Se déconnecter ?',
      message: 'Vous devrez vous reconnecter pour accéder à votre compte.',
      confirmLabel: 'Déconnexion',
      cancelLabel: 'Annuler',
    );
    if (!confirmed || !mounted) return;
    // Efface les jetons : l'AuthGate (premier écran de la pile) repasse sur l'onboarding.
    final navigator = Navigator.of(context, rootNavigator: true);
    await ref.read(authStateProvider.notifier).logout();
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Infos du compte')),
      body: AsyncValueView<ProfileData?>(
        value: ref.watch(profileProvider),
        onRetry: () => ref.invalidate(profileProvider),
        isEmpty: (data) => data == null,
        emptyMessage: 'Session terminée. Reconnectez-vous.',
        builder: (context, profile) {
          final data = profile!;
          final connections = data.connections.length;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _AccountCard(
                        data: data,
                        showEmail: _showEmail,
                        onToggleEmail: () => setState(() => _showEmail = !_showEmail),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SettingsTile(
                      icon: CupertinoIcons.person,
                      title: 'Wallet',
                      value:
                          data.walletAddress == null
                              ? 'Non connecté'
                              : shortenAddress(data.walletAddress!),
                    ),
                    SettingsTile(
                      icon: CupertinoIcons.link,
                      title: 'Connexions exchange',
                      value: connections == 0 ? 'Aucune' : '$connections',
                      onTap: () async {
                        await Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (_) => const ExchangesScreen()));
                        ref.invalidate(exchangeConnectionsProvider);
                      },
                    ),
                    for (final c in data.connections)
                      SettingsTile(
                        title: c.label.isEmpty ? c.exchangeName : c.label,
                        value: c.exchangeName,
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: FilledButton(
                    onPressed: _logout,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      textStyle: GoogleFonts.ibmPlexSans(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    child: const Text('Déconnexion'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.data, required this.showEmail, required this.onToggleEmail});

  final ProfileData data;
  final bool showEmail;
  final VoidCallback onToggleEmail;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = data.user;
    final label = GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted);
    final value = GoogleFonts.ibmPlexSans(fontSize: 14, color: p.text);
    final email = user.email.isEmpty ? 'Non renseigné' : user.email;
    String masked(String e) {
      final at = e.indexOf('@');
      return at <= 2 ? e : '${e.substring(0, 2)}•••${e.substring(at)}';
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: p.fill,
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(8)),
              ),
              child: Text(
                user.isStaff ? 'Administrateur' : 'Standard',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: p.text,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 8, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      child: Text(
                        user.initials,
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          color: p.onAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        user.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Identifiant', style: label),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        '@${user.username}',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: value,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copier l\'identifiant',
                      icon: Icon(CupertinoIcons.doc_on_doc, size: 16, color: p.textMuted),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: user.username));
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(const SnackBar(content: Text('Identifiant copié')));
                      },
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text('Email', style: label),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        showEmail ? email : masked(email),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: value,
                      ),
                    ),
                    IconButton(
                      tooltip: showEmail ? 'Masquer l\'email' : 'Afficher l\'email',
                      icon: Icon(
                        showEmail ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                        size: 16,
                        color: p.textMuted,
                      ),
                      onPressed: onToggleEmail,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
