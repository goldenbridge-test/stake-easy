import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/utils/motion.dart';
import '../../shared/widgets/widgets.dart';
import 'feed_mock_data.dart';
import 'feed_providers.dart';
import 'models/feed_models.dart';
import 'widgets/creator_avatar.dart';
import 'widgets/feed_text.dart';
import 'widgets/follow_button.dart';
import 'widgets/post_tile.dart';

enum _Segment {
  all('Tous'),
  quotes('Citations'),
  videos('Vidéos');

  const _Segment(this.label);

  final String label;
}

/// Profil d'un créateur : bannière, avatar chevauchant, Suivre, bio, stats,
/// publications (Tous / Citations / Vidéos) avec l'épinglée en tête.
class CreatorProfileScreen extends ConsumerStatefulWidget {
  const CreatorProfileScreen({super.key, required this.creatorId});

  final String creatorId;

  @override
  ConsumerState<CreatorProfileScreen> createState() => _CreatorProfileScreenState();
}

class _CreatorProfileScreenState extends ConsumerState<CreatorProfileScreen> {
  static const _bannerHeight = 120.0;
  final _scroll = ScrollController();
  bool _collapsed = false;
  _Segment _segment = _Segment.all;

  /// Membre du backend : chargement du profil, nombre de publications, erreur.
  bool _loading = false;
  int? _postsCount;
  String? _error;

  Future<void> _load() async {
    if (int.tryParse(widget.creatorId) == null) return; // Créateur de démonstration.
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final count = await ref.read(feedProvider.notifier).loadProfile(widget.creatorId);
      if (mounted) setState(() => _postsCount = count);
    } catch (e) {
      if (mounted) setState(() => _error = feedErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      final collapsed = _scroll.offset > _bannerHeight + 40;
      if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Creator? _creator() {
    final me = ref.watch(meCreatorProvider);
    if (me.id == widget.creatorId) return ref.watch(feedProvider).creators[me.id] ?? me;
    final known = ref.watch(feedProvider.select((s) => s.creators[widget.creatorId]));
    if (known != null) return known;
    for (final c in FeedMockData.creators) {
      if (c.id == widget.creatorId) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final creator = _creator();
    if (creator == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body:
            _loading
                ? const ListSkeleton(label: 'Chargement du profil')
                : _error != null
                ? ErrorView(message: _error!, onRetry: _load)
                : const EmptyView(
                  icon: CupertinoIcons.person,
                  message: 'Ce profil n\'existe plus.',
                ),
      );
    }
    final posts = ref.watch(feedProvider.select((s) => s.byAuthor(creator.id)));
    final pinned = posts.where((p) => p.id == creator.pinnedPostId).toList();
    final shown = switch (_segment) {
      _Segment.all => [...pinned, ...posts.where((p) => p.id != creator.pinnedPostId)],
      _Segment.quotes => posts.where((p) => p.repostOf != null && !p.isSimpleRepost).toList(),
      _Segment.videos => posts.where((p) => p.media?.kind == MediaKind.video).toList(),
    };
    final top = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: _ProfileHeader(
                    creator: creator,
                    bannerHeight: _bannerHeight + top,
                    postsCount: _postsCount,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _PostsHeader(
                    segment: _segment,
                    onSegment: (s) => setState(() => _segment = s),
                  ),
                ),
                if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyView(
                      icon:
                          _segment == _Segment.videos
                              ? CupertinoIcons.play_rectangle
                              : CupertinoIcons.quote_bubble,
                      message:
                          _segment == _Segment.videos
                              ? 'Aucune vidéo publiée pour l\'instant.'
                              : 'Aucune citation publiée pour l\'instant.',
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: shown.length,
                    separatorBuilder:
                        (_, __) =>
                            Divider(height: 1, thickness: 1, color: context.palette.hairline),
                    itemBuilder:
                        (context, i) => PostTile(
                          key: ValueKey(shown[i].id),
                          post: shown[i],
                          pinned: _segment == _Segment.all && shown[i].id == creator.pinnedPostId,
                        ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
            _TopBar(creator: creator, postCount: posts.length, collapsed: _collapsed),
          ],
        ),
      ),
    );
  }
}

/// Barre du haut : transparente sur la bannière, bleu profond avec nom et
/// Suivre une fois la bannière passée.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.creator, required this.postCount, required this.collapsed});

  final Creator creator;
  final int postCount;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, Motion.base);
    return AnimatedContainer(
      duration: duration,
      curve: Motion.ease,
      color: collapsed ? context.palette.bg : Colors.transparent,
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      height: MediaQuery.paddingOf(context).top + 56,
      child: Row(
        children: [
          const SizedBox(width: 4),
          _RoundIconButton(
            icon: CupertinoIcons.arrow_left,
            tooltip: 'Retour',
            filled: !collapsed,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: AnimatedOpacity(
              opacity: collapsed ? 1 : 0,
              duration: duration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    creator.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: context.palette.text,
                    ),
                  ),
                  Text(
                    '$postCount publication${postCount > 1 ? 's' : ''}',
                    style: GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted),
                  ),
                ],
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: collapsed ? 1 : 0,
            duration: duration,
            child: IgnorePointer(
              ignoring: !collapsed,
              child: ExcludeSemantics(
                excluding: !collapsed,
                child: FollowButton(creatorId: creator.id, dense: true),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.filled,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: filled ? Colors.black.withValues(alpha: 0.28) : Colors.transparent,
        foregroundColor: filled ? AppColors.white : context.palette.text,
      ),
      icon: Icon(icon, size: 22),
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({required this.creator, required this.bannerHeight, this.postsCount});

  final Creator creator;
  final double bannerHeight;

  /// Publications annoncées par le backend (membre réel) ; les J'aime cumulés
  /// n'existent que pour les créateurs de démonstration.
  final int? postsCount;

  static const _avatar = 96.0;
  static const _ring = 4.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final following = ref.watch(feedProvider.select((s) => s.following.contains(creator.id)));
    // Membre réel : le serveur compte déjà mon abonnement (profil rechargé
    // après chaque changement) ; créateur de démonstration : compte local.
    final followers =
        creator.remoteId != null ? creator.followers : creator.followers + (following ? 1 : 0);
    final isMe = creator.id == ref.watch(meCreatorProvider).id;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: bannerHeight,
              width: double.infinity,
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _BannerPainter(
                    // Bannière neutre : la teinte du créateur n'y passe qu'à peine.
                    Color.lerp(context.palette.surface, creator.color, 0.14)!,
                    context.palette.textMuted,
                    creator.id.hashCode,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _OutlinedMore(creator: creator),
                  if (!isMe) ...[const SizedBox(width: 8), FollowButton(creatorId: creator.id)],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    creator.name,
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 23,
                      fontWeight: FontWeight.w500,
                      color: context.palette.text,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (creator.verified) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const VerifiedBadge(size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Créateur vérifié',
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: context.palette.text,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (creator.bio.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(creator.bio, style: FeedText.body(context, size: 14.5)),
                  ],
                  if (creator.attributes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final a in creator.attributes) _AttributeChip(a)],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      _Stat(value: creator.following, label: 'Suivis'),
                      _Stat(value: followers, label: 'Abonnés'),
                      if (creator.remoteId != null)
                        _Stat(value: postsCount ?? 0, label: 'Publications')
                      else
                        _Stat(value: creator.likes, label: 'J\'aime'),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          left: 16 - _ring,
          top: bannerHeight - _avatar / 2 - _ring,
          child: CreatorAvatar(creator: creator, size: _avatar, ring: _ring),
        ),
      ],
    );
  }
}

/// Bannière : couleur du créateur et tracé de cours en filigrane.
class _BannerPainter extends CustomPainter {
  _BannerPainter(this.color, this.ink, this.seed);

  final Color ink;

  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    // Teinte éclaircie : l'avatar (couleur pleine) se détache de sa bannière.
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final rnd = math.Random(seed);
    final path = Path();
    var y = size.height * 0.7;
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      y = (y - size.height * 0.03 + (rnd.nextDouble() - 0.5) * size.height * 0.16).clamp(
        size.height * 0.3,
        size.height * 0.9,
      );
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    final area =
        Path.from(path)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(area, Paint()..color = ink.withValues(alpha: 0.07));
    canvas.drawPath(
      path,
      Paint()
        ..color = ink.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BannerPainter old) =>
      old.color != color || old.ink != ink || old.seed != seed;
}

class _OutlinedMore extends ConsumerWidget {
  const _OutlinedMore({required this.creator});

  final Creator creator;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 40,
      height: 36,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: context.palette.text,
          side: BorderSide(color: context.palette.hairline, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed:
            () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder:
                  (sheetContext) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: Icon(CupertinoIcons.doc_on_doc, color: context.palette.text),
                          title: Text(
                            'Copier le nom du profil',
                            style: FeedText.name(context, size: 15),
                          ),
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            final messenger = ScaffoldMessenger.of(context);
                            await Clipboard.setData(ClipboardData(text: creator.name));
                            messenger.showSnackBar(
                              const SnackBar(content: Text('Nom du profil copié.')),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
            ),
        child: const Icon(CupertinoIcons.ellipsis, size: 20, semanticLabel: 'Plus d\'options'),
      ),
    );
  }
}

class _AttributeChip extends StatelessWidget {
  const _AttributeChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.palette.surface2,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: GoogleFonts.ibmPlexSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: context.palette.text,
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${formatCompactCount(value)} $label',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedCount(
            value: value,
            style: GoogleFonts.ibmPlexSans(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: context.palette.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: FeedText.meta(context, size: 14.5)),
        ],
      ),
    );
  }
}

class _PostsHeader extends StatelessWidget {
  const _PostsHeader({required this.segment, required this.onSegment});

  final _Segment segment;
  final ValueChanged<_Segment> onSegment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: context.palette.surface,
            border: Border(bottom: BorderSide(color: context.palette.hairline)),
          ),
          child: const DefaultTabController(length: 1, child: AccentTabBar(tabs: ['Publications'])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: ChoicePills<_Segment>(
            options: _Segment.values,
            selected: segment,
            labelOf: (s) => s.label,
            onSelected: onSegment,
          ),
        ),
      ],
    );
  }
}
