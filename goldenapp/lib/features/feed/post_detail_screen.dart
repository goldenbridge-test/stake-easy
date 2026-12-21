import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/utils/motion.dart';
import '../../shared/widgets/widgets.dart';
import 'feed_navigation.dart';
import 'feed_providers.dart';
import 'models/feed_models.dart';
import 'widgets/creator_avatar.dart';
import 'widgets/feed_text.dart';
import 'widgets/post_action_bar.dart';
import 'widgets/post_content.dart';
import 'widgets/post_images.dart';
import 'widgets/post_tile.dart';
import 'widgets/reaction_picker.dart';
import 'widgets/repost_card.dart';

/// Détail d'une publication : contenu complet, actions, champ de réponse, réponses.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId, this.focusReply = false});

  final String postId;

  /// Ouvert depuis l'icône commenter : le champ de réponse prend le focus.
  final bool focusReply;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _composerKey = GlobalKey();
  final _justAdded = <String>{};
  Reply? _replyTo;
  ReplySort _sort = ReplySort.relevant;
  final _opened = Stopwatch()..start();
  late final FeedController _feed = ref.read(feedProvider.notifier);
  bool _loading = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    if (widget.focusReply) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
    _feed.impression(widget.postId, clicked: true);
    _load();
  }

  /// Publication (si absente du fil) et réponses depuis l'API.
  Future<void> _load() async {
    if (int.tryParse(widget.postId) == null) return; // Publication de démonstration.
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (ref.read(feedProvider).byId(widget.postId) == null) {
        await _feed.loadPost(widget.postId);
      }
      await _feed.loadReplies(widget.postId);
    } catch (e) {
      if (mounted) setState(() => _error = feedErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    // Temps de lecture, envoyé discrètement (classement du fil).
    _feed.impression(widget.postId, dwellMs: _opened.elapsedMilliseconds);
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startReply([Reply? to]) {
    setState(() => _replyTo = to);
    final target = _composerKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        alignment: 0.2,
        duration: motionDuration(context, Motion.slide),
        curve: Motion.ease,
      );
    }
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final before =
        (ref.read(feedProvider).replies[widget.postId] ?? const <Reply>[])
            .expand((r) => [r.id, ...r.children.map((c) => c.id)])
            .toSet();
    setState(() => _sending = true);
    try {
      await _feed.addReply(widget.postId, text, parentId: _replyTo?.id);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(feedErrorMessage(e))));
      }
      return;
    }
    if (!mounted) return;
    final after = ref.read(feedProvider).replies[widget.postId] ?? const <Reply>[];
    _justAdded.addAll(
      after
          .expand((r) => [r.id, ...r.children.map((c) => c.id)])
          .where((id) => !before.contains(id)),
    );
    _input.clear();
    _focus.unfocus();
    setState(() {
      _replyTo = null;
      _sending = false;
    });
  }

  List<Reply> _sorted(List<Reply> replies) {
    final list = [...replies];
    switch (_sort) {
      case ReplySort.recent:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case ReplySort.relevant:
        // Mes réponses fraîches d'abord, puis les plus aimées.
        list.sort((a, b) {
          final mine = (_justAdded.contains(b.id) ? 1 : 0) - (_justAdded.contains(a.id) ? 1 : 0);
          return mine != 0 ? mine : b.likeCount.compareTo(a.likeCount);
        });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final post = ref.watch(feedProvider.select((s) => s.byId(widget.postId)));
    final replies = ref.watch(feedProvider.select((s) => s.replies[widget.postId])) ?? const [];
    if (post == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Publication')),
        body:
            _loading
                ? const ListSkeleton(label: 'Chargement de la publication')
                : _error != null
                ? ErrorView(message: _error!, onRetry: _load)
                : const EmptyView(
                  icon: CupertinoIcons.doc_text,
                  message: 'Cette publication n\'est plus disponible.',
                ),
      );
    }
    final simple = post.isSimpleRepost;
    final feed = ref.read(feedProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(post.media?.kind == MediaKind.video ? 'Vidéo' : 'Publication'),
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(CupertinoIcons.arrow_left),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (simple) ...[
                  // Repartage simple : qui a repartagé, puis l'original.
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.arrow_2_squarepath,
                        size: 16,
                        color: context.palette.textMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RepostedByLine(post: post, trailing: PostMoreButton(post: post)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RepostCard(originalId: post.repostOf!, prominent: true),
                ] else ...[
                  _AuthorRow(post: post),
                  if (post.label case final label?) ...[
                    const SizedBox(height: 10),
                    PostLabel(label),
                  ],
                  const SizedBox(height: 12),
                  if (post.media case final media?) ...[
                    PostMediaView(media: media),
                    const SizedBox(height: 14),
                  ],
                  PostText(post.text, size: 16),
                  if (post.imageUrls.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    PostImages(urls: post.imageUrls),
                  ],
                  if (post.repostOf case final original?) ...[
                    const SizedBox(height: 12),
                    RepostCard(originalId: original),
                  ],
                ],
                if (post.poll case final poll?) ...[
                  const SizedBox(height: 12),
                  PollView(poll: poll, onVote: (i) => feed.vote(post.id, i)),
                ],
                if (post.trade case final trade?) ...[
                  const SizedBox(height: 12),
                  TradeCardView(trade: trade),
                ],
                if (post.coins.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CoinChips(coins: post.coins),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: ReactionSummary(post: post)),
                    Text(
                      formatRelativeShort(post.createdAt),
                      style: FeedText.meta(context, size: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(),
                PostActionBar(post: post),
                const Divider(),
              ],
            ),
          ),
          _Composer(
            key: _composerKey,
            controller: _input,
            focusNode: _focus,
            replyTo: _replyTo,
            onCancelReplyTo: () => setState(() => _replyTo = null),
            onSend: _send,
          ),
          const Divider(),
          _RepliesHeader(
            count: post.comments,
            sort: _sort,
            onSort: (s) => setState(() => _sort = s),
          ),
          if (replies.isEmpty && _loading)
            const SkeletonGroup(label: 'Chargement des réponses', child: _ReplySkeleton())
          else if (replies.isEmpty && _error != null)
            ErrorView(message: _error!, onRetry: _load)
          else if (replies.isEmpty)
            _RepliesEmpty(onReplyNow: _startReply)
          else
            for (final r in _sorted(replies))
              _ReplyThread(
                key: ValueKey(r.id),
                postId: post.id,
                reply: r,
                fresh: _justAdded,
                onReply: _startReply,
              ),
        ],
      ),
    );
  }
}

class _AuthorRow extends StatelessWidget {
  const _AuthorRow({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    void open() => openCreator(context, post.author.id);
    return Row(
      children: [
        CreatorAvatar(creator: post.author, onTap: open),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.author.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FeedText.name(context),
                ),
                const SizedBox(height: 2),
                Text(formatDateTime(post.createdAt), style: FeedText.meta(context, size: 13)),
              ],
            ),
          ),
        ),
        PostMoreButton(post: post),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.replyTo,
    required this.onCancelReplyTo,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Reply? replyTo;
  final VoidCallback onCancelReplyTo;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final enabled = controller.text.trim().isNotEmpty;
    final duration = motionDuration(context, Motion.fast);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: duration,
            child:
                replyTo == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'En réponse à ${replyTo!.author.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FeedText.meta(context, size: 13),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Annuler la réponse ciblée',
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            onPressed: onCancelReplyTo,
                            icon: Icon(CupertinoIcons.xmark, color: context.palette.textMuted),
                          ),
                        ],
                      ),
                    ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  style: FeedText.body(context),
                  decoration: InputDecoration(
                    hintText: 'Publiez votre réponse',
                    hintStyle: FeedText.meta(context, size: 15),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                button: true,
                enabled: enabled,
                label: 'Répondre',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: enabled ? onSend : null,
                  child: AnimatedContainer(
                    duration: duration,
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          enabled
                              ? context.palette.accent
                              : context.palette.accent.withValues(alpha: 0.38),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Répondre',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: enabled ? context.palette.onAccent : context.palette.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RepliesHeader extends StatelessWidget {
  const _RepliesHeader({required this.count, required this.sort, required this.onSort});

  final int count;
  final ReplySort sort;
  final ValueChanged<ReplySort> onSort;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 4, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: DefaultTabController(length: 1, child: AccentTabBar(tabs: ['Réponses $count'])),
          ),
          PopupMenuButton<ReplySort>(
            tooltip: 'Trier les réponses',
            initialValue: sort,
            onSelected: onSort,
            itemBuilder:
                (_) => [
                  for (final s in ReplySort.values)
                    PopupMenuItem(value: s, child: Text(s.label, style: FeedText.body(context))),
                ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      sort.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FeedText.meta(context, size: 14),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_drop_down_rounded, size: 22, color: context.palette.textMuted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RepliesEmpty extends StatelessWidget {
  const _RepliesEmpty({required this.onReplyNow});

  final VoidCallback onReplyNow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
      child: Column(
        children: [
          SizedBox(
            width: 64,
            height: 58,
            child: CustomPaint(
              painter: _BubblesPainter(
                ink: context.palette.text,
                fill: context.palette.bg,
                dot: context.palette.accent,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Dans l\'attente de vos réponses',
            textAlign: TextAlign.center,
            style: FeedText.meta(context, size: 14.5),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: onReplyNow,
            style: TextButton.styleFrom(
              backgroundColor: context.palette.surface2,
              foregroundColor: context.palette.text,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              textStyle: GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            child: const Text('Répondre maintenant'),
          ),
        ],
      ),
    );
  }
}

/// Deux bulles de discussion au trait, trois points d'accent dans la seconde.
class _BubblesPainter extends CustomPainter {
  const _BubblesPainter({required this.ink, required this.fill, required this.dot});

  final Color ink;
  final Color fill;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke =
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round;
    final fillPaint = Paint()..color = fill;
    final w = size.width;
    final h = size.height;

    Path bubble(Rect r, {required bool tailLeft}) {
      final path = Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)));
      final tx = tailLeft ? r.left + 8 : r.right - 8;
      final dir = tailLeft ? -1 : 1;
      path
        ..moveTo(tx - 4 * dir, r.bottom)
        ..lineTo(tx + 2 * dir, r.bottom + 7)
        ..lineTo(tx + 4 * dir, r.bottom);
      return path;
    }

    final back = Rect.fromLTWH(0, 0, w * 0.62, h * 0.5);
    canvas.drawPath(bubble(back, tailLeft: true), stroke);
    canvas.drawLine(
      Offset(back.left + 9, back.center.dy),
      Offset(back.right - 9, back.center.dy),
      stroke,
    );
    final front = Rect.fromLTWH(w * 0.32, h * 0.36, w * 0.66, h * 0.48);
    canvas.drawRRect(RRect.fromRectAndRadius(front, const Radius.circular(5)), fillPaint);
    canvas.drawPath(bubble(front, tailLeft: false), stroke);
    final dotPaint = Paint()..color = dot;
    for (var i = -1; i <= 1; i++) {
      canvas.drawCircle(Offset(front.center.dx + i * 9, front.center.dy), 2.4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.ink != ink || old.fill != fill || old.dot != dot;
}

class _ReplyThread extends StatelessWidget {
  const _ReplyThread({
    super.key,
    required this.postId,
    required this.reply,
    required this.fresh,
    required this.onReply,
  });

  final String postId;
  final Reply reply;
  final Set<String> fresh;
  final ValueChanged<Reply> onReply;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReplyTile(
          postId: postId,
          reply: reply,
          avatar: 32,
          fresh: fresh,
          onReply: () => onReply(reply),
        ),
        for (final child in reply.children)
          Padding(
            padding: const EdgeInsets.only(left: 42),
            child: _ReplyTile(
              postId: postId,
              reply: child,
              avatar: 24,
              fresh: fresh,
              onReply: () => onReply(reply),
            ),
          ),
      ],
    );
  }
}

class _ReplyTile extends ConsumerWidget {
  const _ReplyTile({
    required this.postId,
    required this.reply,
    required this.avatar,
    required this.fresh,
    required this.onReply,
  });

  final String postId;
  final Reply reply;
  final double avatar;
  final Set<String> fresh;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likeColor = reply.liked ? context.palette.link : context.palette.textMuted;
    final tile = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CreatorAvatar(
            creator: reply.author,
            size: avatar,
            onTap: () => openCreator(context, reply.author.id),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        reply.author.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FeedText.name(context, size: 14),
                      ),
                    ),
                    Text(
                      ' · ${formatRelativeShort(reply.createdAt)}',
                      style: FeedText.meta(context, size: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text.rich(
                  postSpans(
                    reply.text,
                    FeedText.body(context, size: 14.5),
                    FeedText.link(context, size: 14.5),
                  ),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: onReply,
                      style: TextButton.styleFrom(
                        foregroundColor: context.palette.textMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
                        minimumSize: const Size(48, 40),
                        textStyle: GoogleFonts.ibmPlexSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text('Répondre'),
                    ),
                    const Spacer(),
                    // J'aime sur une réponse : pas de route, démonstration seulement.
                    if (reply.remoteId == null)
                      Semantics(
                        button: true,
                        label: reply.liked ? 'Je n\'aime plus' : 'J\'aime',
                        excludeSemantics: true,
                        child: InkResponse(
                          radius: 20,
                          onTap:
                              () =>
                                  ref.read(feedProvider.notifier).toggleReplyLike(postId, reply.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  reply.liked
                                      ? CupertinoIcons.hand_thumbsup_fill
                                      : CupertinoIcons.hand_thumbsup,
                                  size: 17,
                                  color: likeColor,
                                ),
                                const SizedBox(width: 4),
                                DefaultTextStyle(
                                  style: FeedText.count(context).copyWith(color: likeColor),
                                  child: AnimatedCount(
                                    value: reply.likeCount,
                                    format: (n) => n == 0 ? '' : formatCompactCount(n),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!fresh.contains(reply.id) || reduceMotionOf(context)) return tile;
    return tile
        .animate()
        .fadeIn(duration: Motion.base)
        .moveY(begin: -8, end: 0, duration: Motion.slide, curve: Motion.enter);
  }
}

/// Squelette de deux réponses pendant leur chargement.
class _ReplySkeleton extends StatelessWidget {
  const _ReplySkeleton();

  @override
  Widget build(BuildContext context) {
    Widget one() => const Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(height: 28, circle: true),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120, height: 10),
                SizedBox(height: 10),
                SkeletonBox(height: 10),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(children: [one(), one()]);
  }
}
