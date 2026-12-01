import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_theme.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import 'feed_navigation.dart';
import 'feed_providers.dart';
import 'widgets/creator_avatar.dart';
import 'widgets/feed_text.dart';
import 'widgets/post_tile.dart';

/// Espace créateur : tableau de bord (vues, abonnés, engagement) et
/// publications de l'utilisateur, accès à la rédaction.
class CreatorSpaceScreen extends ConsumerStatefulWidget {
  const CreatorSpaceScreen({super.key});

  @override
  ConsumerState<CreatorSpaceScreen> createState() => _CreatorSpaceScreenState();
}

class _CreatorSpaceScreenState extends ConsumerState<CreatorSpaceScreen> {
  @override
  void initState() {
    super.initState();
    // Mes publications depuis l'API ; l'écran reste utilisable si l'appel échoue.
    ref.read(feedProvider.notifier).loadMine().catchError((_) {});
  }

  // Base de démonstration sur 7 jours, avant les publications faites ici.
  static const _baseViews = 18420;
  static const _newFollowers = 37;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meCreatorProvider);
    final mine = ref.watch(feedProvider.select((s) => s.byAuthor(me.id)));
    final views = _baseViews + mine.fold<int>(0, (sum, p) => sum + p.views);
    final reactions = mine.fold<int>(0, (sum, p) => sum + p.reactionCount + p.comments);
    final engagement = (612 + reactions) / views * 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Espace créateur')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              CreatorAvatar(creator: me, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Votre espace', style: FeedText.name(context, size: 18)),
                    const SizedBox(height: 2),
                    Text(
                      '${formatCompactCount(me.followers)} abonnés · '
                      '${mine.length} publication${mine.length > 1 ? 's' : ''}',
                      style: FeedText.meta(context, size: 13.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const SectionHeader(
            title: 'Sur 7 jours',
            subtitle: 'Chiffres de démonstration, calculés sur l\'appareil',
          ),
          StatGrid(
            children: [
              StatCard(label: 'Vues', value: formatCompactCount(views)),
              StatCard(
                label: 'Nouveaux abonnés',
                value: '+$_newFollowers',
                valueColor: context.palette.up,
              ),
              StatCard(
                label: 'Taux d\'engagement',
                value: formatPercent(engagement, signed: false),
              ),
              StatCard(label: 'Publications', value: '${mine.length}'),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => openCompose(context),
            icon: const Icon(CupertinoIcons.plus),
            label: const Text('Nouvelle publication'),
          ),
          const SizedBox(height: 28),
          const SectionHeader(title: 'Vos publications'),
          if (mine.isEmpty)
            AppCard(
              child: EmptyView(
                icon: CupertinoIcons.square_pencil,
                title: 'Rien de publié pour l\'instant',
                message:
                    'Partagez une analyse ou un trade : la publication apparaît en tête du fil.',
                actionLabel: 'Écrire une publication',
                onAction: () => openCompose(context),
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    for (final (i, p) in mine.indexed) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, color: context.palette.hairline),
                      PostTile(key: ValueKey(p.id), post: p),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
