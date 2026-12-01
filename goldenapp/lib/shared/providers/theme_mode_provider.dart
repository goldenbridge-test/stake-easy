import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Thème choisi dans Profil > Thème : Système, Clair ou Sombre.
/// Sombre par défaut ; gardé en mémoire le temps de la session.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

/// Libellé affiché dans Profil et sur l'écran Thème.
String themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.system => 'Réglage de l\'appareil',
  ThemeMode.light => 'Clair',
  ThemeMode.dark => 'Sombre',
};
