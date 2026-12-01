import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/motion.dart';
import '../models/feed_models.dart';

/// Ouvre le sélecteur de réactions au-dessus de [anchor] (zone du bouton J'aime,
/// en coordonnées globales). Renvoie la réaction choisie, ou null si fermé.
Future<Reaction?> showReactionPicker(
  BuildContext context, {
  required Rect anchor,
  Reaction? current,
}) {
  HapticFeedback.selectionClick();
  final reduce = reduceMotionOf(context);
  return Navigator.of(context).push<Reaction>(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Fermer les réactions',
      barrierColor: Colors.black.withValues(alpha: 0.3),
      transitionDuration: reduce ? Duration.zero : Motion.fast,
      reverseTransitionDuration: reduce ? Duration.zero : Motion.press,
      pageBuilder: (context, animation, _) => _PickerLayer(anchor: anchor, current: current),
      transitionsBuilder:
          (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _PickerLayer extends StatelessWidget {
  const _PickerLayer({required this.anchor, this.current});

  final Rect anchor;
  final Reaction? current;

  static const double _itemWidth = 52;
  static const double _height = 70;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    const width = _itemWidth * 5 + 12;
    final left = (anchor.center.dx - width / 2).clamp(8.0, screen.width - width - 8);
    final above = anchor.top - _height - 8;
    final top = above > padding.top + 8 ? above : anchor.bottom + 8;
    final reduce = reduceMotionOf(context);

    final panel = Material(
      color: context.palette.surface2,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(_height / 2),
      child: SizedBox(
        width: width,
        height: _height,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, r) in Reaction.values.indexed)
              _Choice(reaction: r, selected: r == current, index: i, reduce: reduce),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            label: 'Réactions',
            explicitChildNodes: true,
            child:
                reduce
                    ? panel
                    : panel
                        .animate()
                        .fadeIn(duration: Motion.fast, curve: Motion.ease)
                        .moveY(begin: 6, end: 0, duration: Motion.base, curve: Motion.enter),
          ),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.reaction,
    required this.selected,
    required this.index,
    required this.reduce,
  });

  final Reaction reaction;
  final bool selected;
  final int index;
  final bool reduce;

  @override
  Widget build(BuildContext context) {
    final icon = AnimatedContainer(
      duration: reduce ? Duration.zero : Motion.fast,
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: reaction.colorIn(context.palette).withValues(alpha: selected ? 0.22 : 0.10),
        shape: BoxShape.circle,
        border: selected ? Border.all(color: reaction.colorIn(context.palette), width: 1.5) : null,
      ),
      child: Icon(reaction.icon, size: 19, color: reaction.colorIn(context.palette)),
    );
    final choice = Semantics(
      button: true,
      selected: selected,
      label: reaction.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => Navigator.of(context).pop(reaction),
        radius: 28,
        child: SizedBox(
          width: _PickerLayer._itemWidth,
          height: _PickerLayer._height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 3),
              Text(
                reaction.label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w500,
                  color: context.palette.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (reduce) return choice;
    return choice
        .animate(delay: (30 * index).ms)
        .fadeIn(duration: Motion.fast)
        .scaleXY(begin: 0.6, end: 1, duration: Motion.base, curve: Motion.enter);
  }
}

/// Résumé des réactions : pastilles superposées des plus fréquentes + total.
class ReactionSummary extends StatelessWidget {
  const ReactionSummary({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final top = post.topReactions.take(3).toList();
    final total = post.reactionCount;
    if (total == 0) return const SizedBox.shrink();
    return Semantics(
      label: '$total réactions : ${top.map((r) => r.label).join(', ')}',
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox(
            width: 22.0 + (top.length - 1) * 14,
            height: 22,
            child: Stack(
              children: [
                for (final (i, r) in top.indexed)
                  Positioned(
                    left: i * 14.0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                          r.colorIn(context.palette).withValues(alpha: 0.14),
                          context.palette.bg,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: context.palette.bg, width: 2),
                      ),
                      child: Icon(r.icon, size: 11, color: r.colorIn(context.palette)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$total réaction${total > 1 ? 's' : ''}',
            style: GoogleFonts.ibmPlexSans(fontSize: 13, color: context.palette.textMuted),
          ),
        ],
      ),
    );
  }
}
