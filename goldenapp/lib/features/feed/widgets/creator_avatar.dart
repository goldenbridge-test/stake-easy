import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../models/feed_models.dart';

/// Avatar rond à initiales (pas de photo), badge vérifié or superposé en bas à droite.
class CreatorAvatar extends StatelessWidget {
  const CreatorAvatar({
    super.key,
    required this.creator,
    this.size = 36,
    this.ring = 0,
    this.onTap,
  });

  final Creator creator;
  final double size;

  /// Anneau blanc autour de l'avatar (profil, sur la bannière).
  final double ring;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = (size * 0.4).clamp(12.0, 30.0);
    final avatar = Container(
      width: size + ring * 2,
      height: size + ring * 2,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(color: context.palette.bg, shape: BoxShape.circle),
      child: Container(
        alignment: Alignment.center,
        // Teinte du créateur très désaturée : l'avatar reste neutre, jamais en or plein.
        decoration: BoxDecoration(
          color: Color.lerp(context.palette.surface2, creator.color, 0.16),
          shape: BoxShape.circle,
        ),
        child: Text(
          creator.initials,
          style: GoogleFonts.ibmPlexSans(
            fontSize: size * 0.36,
            fontWeight: FontWeight.w500,
            color: context.palette.text.withValues(alpha: 0.86),
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
    final content = Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (creator.verified)
          Positioned(right: ring - 1, bottom: ring - 1, child: VerifiedBadge(size: badge)),
      ],
    );
    return Semantics(
      label: creator.verified ? '${creator.name}, compte vérifié' : creator.name,
      button: onTap != null,
      excludeSemantics: true,
      child:
          onTap == null
              ? content
              : GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content),
    );
  }
}

/// Pastille or à coche bleu profond, cerclée de blanc.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.palette.surface2,
        shape: BoxShape.circle,
        border: Border.all(color: context.palette.bg, width: size > 20 ? 2.5 : 1.5),
      ),
      child: Icon(Icons.check_rounded, size: size * 0.62, color: context.palette.accent),
    );
  }
}
