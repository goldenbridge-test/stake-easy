import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../feed_navigation.dart';
import '../feed_providers.dart';
import '../models/feed_models.dart';
import 'creator_avatar.dart';
import 'feed_text.dart';
import 'post_content.dart';
import 'post_images.dart';

/// Publication d'origine d'un repartage, dans une carte bordée (filet,
/// rayon 12) : auteur, texte coupé, images. Un appui ouvre son détail.
///
/// `repost_of_post` n'a ni images ni compteurs : la version complète est
/// demandée une fois, après l'affichage ([FeedController.ensureFull]) ; en
/// attendant, la carte montre le texte seul. Un original que le serveur ne
/// montre plus est annoncé comme tel.
class RepostCard extends ConsumerWidget {
  const RepostCard({
    super.key,
    required this.originalId,
    this.prominent = false,
    this.interactive = true,
  });

  /// Identifiant de la publication repartagée.
  final String originalId;

  /// Repartage simple : la carte est le contenu principal (avatar et texte
  /// un peu plus grands, plus de lignes).
  final bool prominent;

  /// Faux dans la rédaction : la carte est un aperçu, sans navigation.
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(feedProvider.select((s) => s.repostTarget(originalId)));
    final unavailable = ref.watch(
      feedProvider.select(
        (s) =>
            s.unavailable.contains(originalId) ||
            (target != null && s.unavailable.contains(target.id)),
      ),
    );
    if (!unavailable && (target == null || target.partial)) {
      final id = target?.id ?? originalId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) ref.read(feedProvider.notifier).ensureFull(id);
      });
    }

    final radius = BorderRadius.circular(12);
    final Widget body;
    if (unavailable) {
      body = const _Unavailable();
    } else if (target == null) {
      body = const _Loading();
    } else {
      body = _Original(post: target, prominent: prominent, interactive: interactive);
    }
    final onTap =
        interactive && target != null && !unavailable ? () => openPost(context, target.id) : null;
    return Semantics(
      container: true,
      hint: onTap == null ? null : 'Ouvrir la publication d\'origine',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Ink(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: context.palette.hairline),
            ),
            child: body,
          ),
        ),
      ),
    );
  }
}

class _Original extends StatelessWidget {
  const _Original({required this.post, required this.prominent, required this.interactive});

  final Post post;
  final bool prominent;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final size = prominent ? 15.0 : 14.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CreatorAvatar(
                creator: post.author,
                size: prominent ? 28 : 20,
                onTap: interactive ? () => openCreator(context, post.author.id) : null,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  post.author.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FeedText.name(context, size: prominent ? 14.5 : 13.5),
                ),
              ),
              Text(
                ' · ${formatRelativeShort(post.createdAt)}',
                style: FeedText.meta(context, size: 13),
              ),
            ],
          ),
          if (post.text.trim().isNotEmpty) ...[
            SizedBox(height: prominent ? 8 : 6),
            Text.rich(
              postSpans(
                post.text,
                FeedText.body(context, size: size),
                FeedText.link(context, size: size),
              ),
              maxLines: prominent ? 6 : 4,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (post.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            IgnorePointer(ignoring: !interactive, child: PostImages(urls: post.imageUrls)),
          ],
        ],
      ),
    );
  }
}

/// Original introuvable : supprimé, retiré par la modération ou masqué.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        children: [
          Icon(CupertinoIcons.eye_slash, size: 18, color: muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cette publication n\'est plus disponible.',
              style: FeedText.meta(context, size: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(12),
      child: SkeletonGroup(
        label: 'Chargement de la publication d\'origine',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(height: 20, circle: true),
                SizedBox(width: 8),
                SkeletonBox(width: 120, height: 10),
              ],
            ),
            SizedBox(height: 10),
            SkeletonBox(height: 10),
            SizedBox(height: 8),
            SkeletonBox(width: 180, height: 10),
          ],
        ),
      ),
    );
  }
}

/// « ↻ Nom a repartagé · 2 h », en tête d'un repartage simple. Le nom
/// ouvre le profil de celui qui repartage.
class RepostedByLine extends StatelessWidget {
  const RepostedByLine({super.key, required this.post, this.trailing});

  final Post post;

  /// Menu ⋯ du repartage (fil).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.textMuted;
    final style = GoogleFonts.ibmPlexSans(fontSize: 13.5, color: muted);
    return SizedBox(
      height: 28,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '${post.author.name} a repartagé, ${formatRelativeShort(post.createdAt)}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => openCreator(context, post.author.id),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: post.author.name,
                        style: style.copyWith(
                          fontWeight: FontWeight.w500,
                          color: context.palette.text,
                        ),
                      ),
                      const TextSpan(text: ' a repartagé'),
                      TextSpan(text: ' · ${formatRelativeShort(post.createdAt)}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
            ),
          ),
          if (trailing case final t?) t,
        ],
      ),
    );
  }
}
