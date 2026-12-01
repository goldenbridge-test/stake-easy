import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../app_theme.dart';
import '../utils/motion.dart';

/// Bloc de squelette (barre, vignette ou pastille ronde).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 4,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: circle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.surface2,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Groupe de [SkeletonBox] balayé par un seul reflet (aucun en mouvement réduit),
/// annoncé « Chargement » aux lecteurs d'écran.
class SkeletonGroup extends StatelessWidget {
  const SkeletonGroup({super.key, required this.child, this.label = 'Chargement'});

  final Widget child;
  final String label;

  @override
  Widget build(BuildContext context) {
    final body = ExcludeSemantics(child: child);
    return Semantics(
      label: label,
      liveRegion: true,
      child:
          reduceMotionOf(context)
              ? body
              : body
                  .animate(onPlay: (c) => c.repeat())
                  .shimmer(duration: 1200.ms, color: context.palette.text.withValues(alpha: 0.07)),
    );
  }
}

/// Squelette de liste tracé comme celui de la référence (écran des marchés) :
/// par ligne, trois barres de 20 de haut (gauche, milieu, droite), lignes
/// tous les 60, sans filet. Remplit la hauteur disponible.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.label});

  /// Annonce aux lecteurs d'écran (par défaut « Chargement »).
  final String? label;

  static const double _row = 60;

  @override
  Widget build(BuildContext context) {
    return SkeletonGroup(
      label: label ?? 'Chargement',
      child: LayoutBuilder(
        builder: (context, c) {
          final count = c.hasBoundedHeight ? (c.maxHeight / _row).floor().clamp(1, 14) : 8;
          return ClipRect(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < count; i++)
                    const SizedBox(
                      height: _row,
                      child: Row(
                        children: [
                          Flexible(child: SkeletonBox(width: 88, height: 20)),
                          Spacer(),
                          Flexible(child: SkeletonBox(width: 100, height: 20)),
                          SizedBox(width: 12),
                          Flexible(child: SkeletonBox(width: 80, height: 20)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
