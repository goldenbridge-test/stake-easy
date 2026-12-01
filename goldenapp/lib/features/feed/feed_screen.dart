import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import 'feed_mock_data.dart';
import 'feed_navigation.dart';
import 'feed_providers.dart';
import 'widgets/create_sheet.dart';
import 'widgets/creator_avatar.dart';
import 'widgets/feed_skeleton.dart';
import 'widgets/post_tile.dart';

// Fil social intégré en bas de l'Accueil, comme sur la référence : barre
// d'onglets qui se colle en haut au défilement, publications, bouton +.

/// Barre du fil : onglets soulignés à gauche (ils défilent s'ils manquent de
/// place), loupe et espace créateur à droite. Utilise le DefaultTabController
/// parent.
class FeedTabsRow extends ConsumerWidget {
  const FeedTabsRow({super.key});

  static const double height = 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: AccentTabBar(
                tabs: [for (final t in FeedTab.values) t.label],
                fontSize: MediaQuery.sizeOf(context).width < 380 ? 15 : 16,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Rechercher',
            icon: const Icon(CupertinoIcons.search, size: 22),
            onPressed: () => showSearch(context: context, delegate: PostSearchDelegate(ref)),
          ),
          IconButton(
            tooltip: 'Espace créateur',
            icon: const Icon(CupertinoIcons.person_crop_circle, size: 23),
            onPressed: () => openCreatorSpace(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/// Feuille « Créer » puis rédaction ; renvoie true si une publication est partie.
Future<bool> startCreate(BuildContext context) async {
  final write = await showCreateSheet(context);
  if (write != true || !context.mounted) return false;
  return openCompose(context);
}

/// Contenu d'un onglet du fil, dans le corps d'un NestedScrollView : il
/// réserve la place de l'en-tête collant puis liste les publications.
class FeedTabList extends ConsumerWidget {
  const FeedTabList({super.key, required this.tab});

  final FeedTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(feedProvider);
    final feed = ref.read(feedProvider.notifier);
    final page = state.tab(tab);
    final posts = state.visible(tab);
    final Widget body;
    if (tab == FeedTab.leaderboard) {
      body = const SliverToBoxAdapter(child: _Leaderboard());
    } else if (page.isLoading && posts.isEmpty) {
      body = const SliverToBoxAdapter(child: FeedSkeleton());
    } else if (page.error != null && posts.isEmpty) {
      body = SliverToBoxAdapter(
        child: ErrorView(message: page.error!, onRetry: () => feed.retry(tab)),
      );
    } else if (posts.isEmpty) {
      body = SliverToBoxAdapter(
        child:
            tab == FeedTab.following
                ? EmptyView(
                  icon: CupertinoIcons.person_2,
                  title: 'Aucun abonnement',
                  message:
                      'Suivez des créateurs depuis leur profil pour retrouver ici leurs publications.',
                  actionLabel: 'Voir les recommandations',
                  onAction: () => DefaultTabController.of(context).animateTo(0),
                )
                : EmptyView(
                  icon: CupertinoIcons.square_pencil,
                  title: 'Rien à lire pour l\'instant',
                  message: 'Soyez le premier à publier une analyse ou une question.',
                  actionLabel: 'Écrire une publication',
                  onAction: () => startCreate(context),
                ),
      );
    } else {
      body = SliverList.separated(
        itemCount: posts.length + 1,
        separatorBuilder: (_, __) => const Divider(),
        itemBuilder: (context, i) {
          if (i == posts.length) {
            return _ListFooter(
              loadingMore: page.isLoadingMore,
              hasMore: page.hasMore,
              onReachEnd: () => feed.loadMore(tab),
            );
          }
          final post = posts[i];
          return PostTile(
            key: ValueKey(post.id),
            post: post,
            animateIn: post.id == state.lastPublishedId,
          );
        },
      );
    }
    return CustomScrollView(
      key: PageStorageKey(tab),
      slivers: [
        SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context)),
        if (!tab.isLive) const SliverToBoxAdapter(child: _DemoNote()),
        body,
        const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
      ],
    );
  }
}

/// Mention en tête des onglets sans route (Actualités, Classement) : leur
/// contenu est un exemple, pas des données du réseau.
class _DemoNote extends StatelessWidget {
  const _DemoNote();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Row(
        children: [
          Icon(CupertinoIcons.info_circle, size: 14, color: p.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Exemples : cet onglet n\'est pas encore relié au réseau.',
              style: GoogleFonts.ibmPlexSans(fontSize: 12.5, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Classement des créateurs (abonnés), rang en or pour le podium.
class _Leaderboard extends StatelessWidget {
  const _Leaderboard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ranked = [...FeedMockData.creators]..sort((a, b) => b.followers.compareTo(a.followers));
    return Column(
      children: [
        for (final (i, c) in ranked.indexed)
          InkWell(
            onTap: () => openCreator(context, c.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: i < 3 ? p.accentText : p.textMuted,
                      ),
                    ),
                  ),
                  CreatorAvatar(creator: c, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                  ),
                  Text(
                    '${formatCompactCount(c.followers)} abonnés',
                    style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Bouton + or, ombre douce décalée vers le bas, léger écrasement à l'appui.
class ComposeButton extends StatelessWidget {
  const ComposeButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Créer une publication',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Créer',
        child: PressScale(
          scale: 0.92,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.accent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onPressed();
                },
                child: Icon(CupertinoIcons.plus, size: 22, color: p.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Recherche locale dans les publications : texte, nom du créateur, \$cashtag.
class PostSearchDelegate extends SearchDelegate<void> {
  PostSearchDelegate(this.ref) : super(searchFieldLabel: 'Publication, créateur, \$BTC…');

  final WidgetRef ref;

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        tooltip: 'Effacer',
        icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 20),
        onPressed: () => query = '',
      ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: 'Retour',
    icon: const Icon(CupertinoIcons.arrow_left),
    onPressed: () => close(context, null),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return EmptyView(
        icon: CupertinoIcons.search,
        message: 'Cherchez un sujet, un créateur ou une crypto, par exemple \$SOL.',
      );
    }
    final posts =
        ref
            .read(feedProvider)
            .posts
            .where(
              (p) => p.text.toLowerCase().contains(q) || p.author.name.toLowerCase().contains(q),
            )
            .toList();
    if (posts.isEmpty) {
      return EmptyView(icon: CupertinoIcons.search, message: 'Aucun résultat pour « $query ».');
    }
    return ListView.separated(
      itemCount: posts.length,
      separatorBuilder: (_, __) => const Divider(),
      itemBuilder: (_, i) => PostTile(key: ValueKey(posts[i].id), post: posts[i]),
    );
  }
}

/// Pied de liste : il déclenche la page suivante dès qu'il est construit
/// (donc proche de l'écran), affiche un squelette pendant le chargement, puis
/// « Vous êtes à jour » quand tout est chargé.
class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.loadingMore, required this.hasMore, required this.onReachEnd});

  final bool loadingMore;
  final bool hasMore;
  final VoidCallback onReachEnd;

  @override
  Widget build(BuildContext context) {
    if (hasMore && !loadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onReachEnd());
    }
    if (loadingMore || hasMore) {
      return const SkeletonGroup(
        label: 'Chargement de publications plus anciennes',
        child: PostSkeleton(),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(CupertinoIcons.checkmark_alt_circle, size: 18, color: context.palette.textMuted),
          const SizedBox(width: 6),
          Text(
            'Vous êtes à jour',
            style: GoogleFonts.ibmPlexSans(fontSize: 13.5, color: context.palette.textMuted),
          ),
        ],
      ),
    );
  }
}
