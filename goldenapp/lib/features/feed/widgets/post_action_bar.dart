import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/widgets.dart';
import '../feed_providers.dart';
import '../models/feed_models.dart';
import '../feed_navigation.dart';
import 'feed_text.dart';
import 'reaction_picker.dart';

String _countOrEmpty(int n) => n == 0 ? '' : formatCompactCount(n);

/// Barre d'actions d'une publication : commenter, repartager, J'aime (appui
/// long : réactions), vues, enregistrer, partager. Icônes contour fines.
class PostActionBar extends ConsumerWidget {
  const PostActionBar({super.key, required this.post, this.onComment});

  final Post post;

  /// Bouton commenter (fil) ; absent dans le détail, où le champ de réponse suit.
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.read(feedProvider.notifier);
    final reaction = post.myReaction;
    final items = <Widget>[
      if (onComment != null)
        _slot(
          post.comments,
          _ActionItem(
            icon: CupertinoIcons.chat_bubble,
            count: post.comments,
            label: 'Commenter, ${post.comments} réponses',
            onTap: onComment,
          ),
        ),
      _slot(
        post.reposts,
        _ActionItem(
          icon: CupertinoIcons.arrow_2_squarepath,
          count: post.reposts,
          active: post.reposted,
          activeColor: context.palette.up,
          label: post.reposted ? 'Annuler le repartage' : 'Repartager',
          onTap: () => runFeedAction(context, () => feed.toggleRepost(post.id)),
        ),
      ),
      _slot(
        post.reactionCount,
        Builder(
          builder:
              (itemContext) => _ActionItem(
                icon: reaction?.icon ?? CupertinoIcons.hand_thumbsup,
                count: post.reactionCount,
                active: reaction != null,
                activeColor: reaction?.colorIn(context.palette) ?? context.palette.link,
                label: reaction == null ? 'J\'aime' : 'Réaction ${reaction.label}, retirer',
                onTap: () {
                  HapticFeedback.lightImpact();
                  runFeedAction(context, () => feed.toggleLike(post.id));
                },
                // Réactions multiples : publications de démonstration seulement
                // (le backend ne connaît que J'aime).
                onLongPress:
                    post.remoteId != null
                        ? null
                        : () async {
                          final box = itemContext.findRenderObject() as RenderBox?;
                          if (box == null) return;
                          final anchor = box.localToGlobal(Offset.zero) & box.size;
                          final picked = await showReactionPicker(
                            itemContext,
                            anchor: anchor,
                            current: reaction,
                          );
                          if (picked != null) feed.react(post.id, picked);
                        },
              ),
        ),
      ),
      // Vues : seulement pour les publications de démonstration (pas de compteur côté API).
      if (post.remoteId == null)
        _slot(
          post.views,
          _ActionItem(
            icon: CupertinoIcons.chart_bar,
            glyph: _ViewsGlyph(color: context.palette.textMuted),
            count: post.views,
            label: '${formatCompactCount(post.views)} vues',
          ),
        ),
      _ActionItem(
        icon: post.saved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
        active: post.saved,
        activeColor: context.palette.link,
        label: post.saved ? 'Retirer des enregistrements' : 'Enregistrer',
        onTap: () => runFeedAction(context, () => feed.toggleSave(post.id)),
      ),
      _ActionItem(
        icon: CupertinoIcons.arrowshape_turn_up_right,
        label: 'Partager',
        onTap: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: '${post.author.name} : ${post.text}'));
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Texte copié, prêt à partager.')));
        },
      ),
    ];
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: items);
  }
}

/// Action à compteur : elle peut céder de la place, au prorata de sa largeur
/// naturelle (icône + chiffres). Tant que tout tient, rien n'est tronqué ; sur
/// un écran trop étroit ou en très grand texte, le compteur se coupe au lieu
/// de faire déborder la barre.
Widget _slot(int count, Widget child) =>
    Flexible(flex: 31 + 7 * _countOrEmpty(count).length, child: child);

class _ActionItem extends StatelessWidget {
  const _ActionItem({
    required this.icon,
    required this.label,
    this.glyph,
    this.count,
    this.active = false,
    this.activeColor,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;

  /// Pictogramme dessiné à la place de [icon] (vues).
  final Widget? glyph;
  final int? count;
  final bool active;

  /// Couleur de l'état actif (bleu des liens par défaut).
  final Color? activeColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final color = active ? (activeColor ?? context.palette.link) : context.palette.textMuted;
    final reduce = reduceMotionOf(context);
    final glyph =
        this.glyph ??
        AnimatedSwitcher(
          duration: reduce ? Duration.zero : Motion.base,
          switchInCurve: Motion.enter,
          transitionBuilder:
              (child, animation) => ScaleTransition(
                scale: Tween(begin: 0.5, end: 1.0).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
          child: Icon(icon, key: ValueKey((icon, active)), size: 20, color: color),
        );
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          glyph,
          if (count != null) ...[
            const SizedBox(width: 4),
            Flexible(
              child: AnimatedDefaultTextStyle(
                duration: reduce ? Duration.zero : Motion.fast,
                style: FeedText.count(context).copyWith(color: color),
                child: AnimatedCount(value: count!, format: _countOrEmpty),
              ),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child:
          onTap == null && onLongPress == null
              ? content
              : InkResponse(
                onTap: onTap,
                onLongPress: onLongPress,
                radius: 22,
                highlightShape: BoxShape.circle,
                child: content,
              ),
    );
  }
}

/// Pictogramme des vues : quatre barres verticales fines de hauteurs inégales,
/// au même trait que les icônes contour.
class _ViewsGlyph extends StatelessWidget {
  const _ViewsGlyph({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 20, height: 20, child: CustomPaint(painter: _ViewsPainter(color)));
  }
}

class _ViewsPainter extends CustomPainter {
  const _ViewsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
    const heights = [0.62, 0.9, 0.45, 0.75];
    for (var i = 0; i < heights.length; i++) {
      final x = size.width * (0.2 + i * 0.2);
      final top = size.height * (0.95 - heights[i]);
      canvas.drawLine(Offset(x, size.height * 0.95), Offset(x, top), paint);
    }
  }

  @override
  bool shouldRepaint(_ViewsPainter old) => old.color != color;
}
