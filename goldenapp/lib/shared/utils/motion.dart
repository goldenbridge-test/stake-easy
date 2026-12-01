import 'package:flutter/widgets.dart';

// Mouvement réduit : réglage système « Supprimer les animations » (Android),
// « Réduire les animations » (iOS) ou prefers-reduced-motion (web).
// Les animations décoratives s'arrêtent ; l'état final reste toujours affiché.

/// true quand l'utilisateur a demandé moins d'animations.
bool reduceMotionOf(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [duration], ou zéro en mouvement réduit.
Duration motionDuration(BuildContext context, Duration duration) =>
    reduceMotionOf(context) ? Duration.zero : duration;

/// Jetons de durée et de courbe partagés (sobres, sans rebond).
abstract final class Motion {
  static const Duration press = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slide = Duration(milliseconds: 240);
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);
  static const Curve enter = Cubic(0.22, 1, 0.36, 1);

  /// Ressort court : léger dépassement (~4 %) puis retour, pour les appuis et
  /// l'onglet actif. Jamais pour les entrées de contenu.
  static const Curve spring = Cubic(0.34, 1.36, 0.64, 1);
}
