import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../core/models/social.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/utils/motion.dart';
import '../feed_navigation.dart';
import '../feed_providers.dart';
import '../models/feed_models.dart';
import 'creator_avatar.dart';
import 'feed_text.dart';
import 'post_action_bar.dart';
import 'post_content.dart';
import 'post_images.dart';
import 'repost_card.dart';

/// Publication dans une liste : avatar à gauche, colonne de contenu décalée,
/// barre d'actions en pied. Toucher la publication ouvre le détail.
class PostTile extends ConsumerWidget {
  const PostTile({super.key, required this.post, this.pinned = false, this.animateIn = false});

  final Post post;

  /// Libellé « Épinglé » au-dessus (profil créateur).
  final bool pinned;

  /// Entrée en scène (publication qu'on vient de poster).
  final bool animateIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void openAuthor() => openCreator(context, post.author.id);
    void openComments() => openPost(context, post.id, focusReply: true);
    final simple = post.isSimpleRepost;

    final tile = Material(
      color: context.palette.bg,
      child: InkWell(
        onTap: () => openPost(context, post.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pinned) const _PinnedLabel(),
              if (simple)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // L'icône prend la place de l'avatar : la carte s'aligne
                    // sur la colonne de contenu des autres publications.
                    SizedBox(
                      width: 36,
                      height: 28,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          CupertinoIcons.arrow_2_squarepath,
                          size: 16,
                          color: context.palette.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RepostedByLine(post: post, trailing: PostMoreButton(post: post)),
                          const SizedBox(height: 4),
                          RepostCard(originalId: post.repostOf!, prominent: true),
                          const SizedBox(height: 2),
                          PostActionBar(post: post, onComment: openComments),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CreatorAvatar(creator: post.author, onTap: openAuthor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PostHeader(post: post, onAuthorTap: openAuthor),
                          const SizedBox(height: 2),
                          PostText(post.text, maxLines: 6),
                          if (post.imageUrls.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            PostImages(urls: post.imageUrls),
                          ],
                          if (post.media case final media?) ...[
                            const SizedBox(height: 10),
                            PostMediaView(media: media),
                          ],
                          if (post.repostOf case final original?) ...[
                            const SizedBox(height: 10),
                            RepostCard(originalId: original),
                          ],
                          if (post.poll case final poll?) ...[
                            const SizedBox(height: 10),
                            PollView(
                              poll: poll,
                              onVote: (i) => ref.read(feedProvider.notifier).vote(post.id, i),
                            ),
                          ],
                          if (post.trade case final trade?) ...[
                            const SizedBox(height: 10),
                            TradeCardView(trade: trade),
                          ],
                          if (post.coins.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            CoinChips(coins: post.coins),
                          ],
                          const SizedBox(height: 2),
                          PostActionBar(post: post, onComment: openComments),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    if (!animateIn || reduceMotionOf(context)) return tile;
    return tile
        .animate()
        .fadeIn(duration: Motion.base, curve: Motion.ease)
        .moveY(begin: -12, end: 0, duration: Motion.slide, curve: Motion.enter);
  }
}

/// « Nom · 10 h  ⓘ Étiquette  ••• » : le nom se tronque, l'âge reste lisible.
class PostHeader extends StatelessWidget {
  const PostHeader({super.key, required this.post, required this.onAuthorTap});

  final Post post;
  final VoidCallback onAuthorTap;

  @override
  Widget build(BuildContext context) {
    final name = GestureDetector(
      onTap: onAuthorTap,
      child: Text(
        post.author.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FeedText.name(context),
      ),
    );
    return SizedBox(
      height: 28,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                // Priorité : l'âge reste entier, puis le nom ; l'étiquette prend
                // ce qui reste et disparaît sous 48 dp.
                final scaler = MediaQuery.textScalerOf(context);
                final base = DefaultTextStyle.of(context).style;
                double widthOf(String text, TextStyle style) {
                  final painter = TextPainter(
                    text: TextSpan(text: text, style: base.merge(style)),
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    textScaler: scaler,
                  )..layout();
                  final w = painter.width;
                  painter.dispose();
                  return w;
                }

                final age = ' · ${formatRelativeShort(post.createdAt)}';
                final ageWidth = widthOf(age, FeedText.meta(context)).ceilToDouble();
                final nameMax = (c.maxWidth - ageWidth).clamp(0.0, double.infinity);
                final nameWidth = widthOf(post.author.name, FeedText.name(context)).ceilToDouble();
                final labelMax = nameMax - nameWidth - 8 - 2; // 2 dp de marge d'arrondi
                return Row(
                  children: [
                    ConstrainedBox(constraints: BoxConstraints(maxWidth: nameMax), child: name),
                    Text(age, maxLines: 1, softWrap: false, style: FeedText.meta(context)),
                    if (post.label case final label? when labelMax >= 48) ...[
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: labelMax),
                        child: PostLabel(label),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          PostMoreButton(post: post),
        ],
      ),
    );
  }
}

/// ••• : options de la publication (voir [_PostOptionsSheet]).
class PostMoreButton extends ConsumerWidget {
  const PostMoreButton({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 40,
      height: 28,
      child: IconButton(
        padding: EdgeInsets.zero,
        iconSize: 20,
        tooltip: 'Plus d\'options',
        style: IconButton.styleFrom(alignment: Alignment.centerRight),
        icon: Icon(CupertinoIcons.ellipsis, color: context.palette.textMuted),
        onPressed:
            () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (sheetContext) => _PostOptionsSheet(post: post, hostContext: context),
            ),
      ),
    );
  }
}

/// Options d'une publication : suivre, enregistrer, profil ; pour une
/// publication du backend, aussi « Pas intéressé », masquer, signaler,
/// masquer ou bloquer l'auteur ; supprimer pour les miennes.
class _PostOptionsSheet extends ConsumerWidget {
  const _PostOptionsSheet({required this.post, required this.hostContext});

  final Post post;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.read(feedProvider.notifier);
    final following = ref.watch(feedProvider.select((s) => s.following.contains(post.author.id)));
    final saved = ref.watch(feedProvider.select((s) => s.byId(post.id)?.saved ?? false));
    final isMe = post.author.id == ref.watch(meCreatorProvider).id;
    final remote = post.remoteId != null;
    final name = post.author.name;
    final style = GoogleFonts.ibmPlexSans(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: context.palette.text,
    );

    Widget option(IconData icon, String label, VoidCallback onTap, {Color? color}) => ListTile(
      leading: Icon(icon, color: color ?? context.palette.text, size: 22),
      title: Text(label, style: color == null ? style : style.copyWith(color: color)),
      onTap: () {
        Navigator.of(context).pop();
        onTap();
      },
    );
    void run(Future<void> Function() action, String done) {
      runFeedAction(hostContext, () async {
        await action();
        if (hostContext.mounted) {
          ScaffoldMessenger.of(hostContext)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(done)));
        }
      });
    }

    Future<void> report(Future<void> Function(ReportReason) send, String done) async {
      final reason = await showReportReasonSheet(hostContext);
      if (reason != null) run(() => send(reason), done);
    }

    final down = context.palette.down;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isMe)
              option(
                following ? CupertinoIcons.person_badge_minus : CupertinoIcons.person_badge_plus,
                following ? 'Ne plus suivre $name' : 'Suivre $name',
                () => runFeedAction(hostContext, () => feed.toggleFollow(post.author.id)),
              ),
            option(
              saved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
              saved ? 'Retirer des enregistrements' : 'Enregistrer',
              () => runFeedAction(hostContext, () => feed.toggleSave(post.id)),
            ),
            if (!isMe)
              option(
                CupertinoIcons.person,
                'Voir le profil',
                () => openCreator(hostContext, post.author.id),
              ),
            if (remote && isMe)
              option(
                CupertinoIcons.trash,
                'Supprimer ma publication',
                () => run(() => feed.deletePost(post.id), 'Publication supprimée.'),
                color: down,
              ),
            if (remote && !isMe) ...[
              option(
                CupertinoIcons.hand_thumbsdown,
                'Pas intéressé',
                () => run(
                  () => feed.notInterested(post.id),
                  'Compris : moins de publications de ce genre.',
                ),
              ),
              option(
                CupertinoIcons.eye_slash,
                'Masquer cette publication',
                () => run(() => feed.hide(post.id), 'Publication masquée.'),
              ),
              option(
                CupertinoIcons.speaker_slash,
                'Masquer les publications de $name',
                () => run(() => feed.mute(post.author.id), 'Publications de $name masquées.'),
              ),
              option(
                CupertinoIcons.flag,
                'Signaler la publication',
                () => report(
                  (r) => feed.reportPost(post.id, r),
                  'Merci, la publication est signalée.',
                ),
                color: down,
              ),
              option(
                CupertinoIcons.person_crop_circle_badge_exclam,
                'Signaler $name',
                () => report(
                  (r) => feed.reportUser(post.author.id, r),
                  'Merci, le membre est signalé.',
                ),
                color: down,
              ),
              option(
                CupertinoIcons.nosign,
                'Bloquer $name',
                () => run(() => feed.block(post.author.id), '$name est bloqué.'),
                color: down,
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// Choix du motif de signalement ; null si annulé.
Future<ReportReason?> showReportReasonSheet(BuildContext context) {
  return showModalBottomSheet<ReportReason>(
    context: context,
    builder:
        (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Pourquoi signaler ?', style: FeedText.name(context, size: 17)),
              ),
              for (final r in ReportReason.values)
                ListTile(title: Text(r.label), onTap: () => Navigator.of(context).pop(r)),
              const SizedBox(height: 8),
            ],
          ),
        ),
  );
}

class _PinnedLabel extends StatelessWidget {
  const _PinnedLabel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 27, bottom: 6),
      child: Row(
        children: [
          Icon(CupertinoIcons.pin_fill, size: 15, color: context.palette.link),
          const SizedBox(width: 6),
          Text(
            'Épinglé',
            style: GoogleFonts.ibmPlexSans(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: context.palette.link,
            ),
          ),
        ],
      ),
    );
  }
}
