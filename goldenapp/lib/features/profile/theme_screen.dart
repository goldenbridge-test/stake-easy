import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_theme.dart';
import '../../shared/providers/theme_mode_provider.dart';
import 'widgets/settings_tiles.dart';

/// Profil > Thème : réglage de l'appareil, clair ou sombre. Le choix
/// s'applique tout de suite (fondu de 200 ms entre les deux palettes).
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  static const _modes = [ThemeMode.system, ThemeMode.light, ThemeMode.dark];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thème')),
      body: ListView(
        children: [
          for (final mode in _modes)
            Semantics(
              selected: mode == current,
              inMutuallyExclusiveGroup: true,
              child: SettingsTile(
                title: themeModeLabel(mode),
                onTap: () => ref.read(themeModeProvider.notifier).state = mode,
                trailing:
                    mode == current
                        ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: context.palette.text)
                        : const SizedBox(width: 20),
              ),
            ),
        ],
      ),
    );
  }
}
