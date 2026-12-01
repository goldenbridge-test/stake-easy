import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/providers/theme_mode_provider.dart';
import '../support/support_sheet.dart';
import 'theme_screen.dart';
import 'widgets/settings_tiles.dart';

/// Paramètres, comme Settings sur la référence : groupe « Préférences »
/// (langue, devise, thème), bande grise, groupe « Autres », version en pied.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const version = '1.0.0';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        children: [
          const SettingsSectionTitle('Préférences'),
          const SettingsTile(title: 'Langue', value: 'Français'),
          const SettingsTile(title: 'Devise', value: 'USD'),
          SettingsTile(
            title: 'Thème',
            value: themeModeLabel(ref.watch(themeModeProvider)),
            onTap:
                () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ThemeScreen())),
          ),
          const SizedBox(height: 8),
          const SectionBand(),
          const SettingsSectionTitle('Autres'),
          SettingsTile(title: 'Aide et support', onTap: () => showSupportSheet(context)),
          SettingsTile(
            title: 'Vider le cache des images',
            onTap: () {
              PaintingBinding.instance.imageCache.clear();
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Cache des images vidé')));
            },
          ),
          SettingsTile(
            title: 'À propos',
            onTap:
                () => showAboutDialog(
                  context: context,
                  applicationName: 'GoldenBridge',
                  applicationVersion: version,
                ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Version de l\'app',
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: p.text,
                        ),
                      ),
                      Text(
                        'Version de démonstration, sans mise à jour en ligne.',
                        style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                Text('v$version', style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
