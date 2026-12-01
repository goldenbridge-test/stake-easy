import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/utils/motion.dart';
import '../models/feed_models.dart';
import 'creator_avatar.dart';
import 'feed_text.dart';

final _tokenPattern = RegExp(r'(\$[A-Za-z]{2,10}\b|#[\wÀ-ÿ]+)');

/// Découpe le texte : les $cashtags et #hashtags passent en bleu encre.
TextSpan postSpans(String text, TextStyle style, TextStyle linkStyle) {
  final spans = <InlineSpan>[];
  var start = 0;
  for (final m in _tokenPattern.allMatches(text)) {
    if (m.start > start) spans.add(TextSpan(text: text.substring(start, m.start)));
    spans.add(TextSpan(text: m.group(0), style: linkStyle));
    start = m.end;
  }
  if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
  return TextSpan(style: style, children: spans);
}

/// Texte de publication. Replié à [maxLines] lignes avec « Afficher plus » quand
/// il déborde ; déplié dans le détail ([maxLines] nul).
class PostText extends StatefulWidget {
  const PostText(this.text, {super.key, this.maxLines, this.size = 15});

  final String text;
  final int? maxLines;
  final double size;

  @override
  State<PostText> createState() => _PostTextState();
}

class _PostTextState extends State<PostText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final span = postSpans(
      widget.text,
      FeedText.body(context, size: widget.size),
      FeedText.link(context, size: widget.size),
    );
    final maxLines = widget.maxLines;
    if (maxLines == null || _expanded) {
      return AnimatedSize(
        duration: motionDuration(context, Motion.base),
        curve: Motion.ease,
        alignment: Alignment.topCenter,
        child: Text.rich(span),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          maxLines: maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        // Une coupure tombant sur une ligne vide (entre deux paragraphes)
        // laisserait un trou avant « Afficher plus » : on s'arrête avant.
        var visible = maxLines;
        if (overflows) {
          final lines = painter.computeLineMetrics();
          while (visible > 1 && visible <= lines.length && lines[visible - 1].width < 1) {
            visible--;
          }
        }
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(span, maxLines: visible, overflow: TextOverflow.clip),
            if (overflows)
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => setState(() => _expanded = true),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 2, right: 8),
                    child: Text(
                      'Afficher plus',
                      style: FeedText.link(
                        context,
                        size: widget.size,
                      ).copyWith(color: context.palette.accentText),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Étiquette de contexte de l'en-tête : « ⓘ Analyse ».
class PostLabel extends StatelessWidget {
  const PostLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(CupertinoIcons.info_circle, size: 15, color: context.palette.textMuted),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FeedText.meta(context, size: 13),
          ),
        ),
      ],
    );
  }
}

/// Visuel dessiné d'une publication (courbe, bougies, vidéo, citation), 16:9, arrondi.
class PostMediaView extends StatelessWidget {
  const PostMediaView({super.key, required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final label = switch (media.kind) {
      MediaKind.lineChart => 'Graphique : ${media.caption}',
      MediaKind.candles => 'Graphique en chandeliers : ${media.caption}',
      MediaKind.video => 'Vidéo, ${media.caption}',
      MediaKind.quote => 'Citation : ${media.caption}',
    };
    return Semantics(
      image: true,
      label: label,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: switch (media.kind) {
            MediaKind.lineChart => _ChartFrame(media: media, candles: false),
            MediaKind.candles => _ChartFrame(media: media, candles: true),
            MediaKind.video => _VideoFrame(media: media),
            MediaKind.quote => _QuoteFrame(media: media),
          },
        ),
      ),
    );
  }
}

/// Série pseudo-aléatoire stable pour une graine donnée.
List<double> _series(int seed, int length) {
  final rnd = math.Random(seed);
  var v = 50.0;
  final trend = rnd.nextBool() ? 0.6 : -0.4;
  return [
    for (var i = 0; i < length; i++) v = (v + trend + (rnd.nextDouble() - 0.5) * 9).clamp(8, 92),
  ];
}

/// Graphique sur la surface, sans titre incrusté : courbe ou bougies aux
/// couleurs de hausse et de baisse du thème.
class _ChartFrame extends StatelessWidget {
  const _ChartFrame({required this.media, required this.candles});

  final PostMedia media;
  final bool candles;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.surface,
      child: CustomPaint(
        painter:
            candles
                ? _CandlesPainter(_series(media.seed, 28), up: p.up, down: p.down)
                : _LinePainter(_series(media.seed, 40), grid: p.hairline, up: p.up, down: p.down),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, {required this.grid, required this.up, required this.down});

  final List<double> values;
  final Color grid;
  final Color up;
  final Color down;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint =
        Paint()
          ..color = grid
          ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final color = values.last >= values.first ? up : down;
    final top = size.height * 0.12;
    final h = size.height * 0.76;
    Offset at(int i) =>
        Offset(size.width * i / (values.length - 1), top + h * (1 - values[i] / 100));
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area =
        Path.from(line)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values || old.grid != grid || old.up != up || old.down != down;
}

class _CandlesPainter extends CustomPainter {
  _CandlesPainter(this.values, {required this.up, required this.down});

  final List<double> values;
  final Color up;
  final Color down;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * 0.12;
    final h = size.height * 0.76;
    double y(double v) => top + h * (1 - v / 100);
    final step = size.width / values.length;
    final body = step * 0.5;
    for (var i = 1; i < values.length; i++) {
      final open = values[i - 1];
      final close = values[i];
      final paint = Paint()..color = close >= open ? up : down;
      final x = step * i - step / 2;
      final wick = (i * 37 % 7 + 2).toDouble();
      canvas.drawLine(
        Offset(x, y(math.max(open, close) + wick)),
        Offset(x, y(math.min(open, close) - wick)),
        paint..strokeWidth = 1,
      );
      final rect = Rect.fromLTRB(
        x - body / 2,
        y(math.max(open, close)),
        x + body / 2,
        math.max(y(math.min(open, close)), y(math.max(open, close)) + 1.5),
      );
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_CandlesPainter old) =>
      old.values != values || old.up != up || old.down != down;
}

/// Vignette vidéo : surface, courbe en filigrane, bouton lecture discret.
class _VideoFrame extends StatelessWidget {
  const _VideoFrame({required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.surface,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 0.4,
            child: CustomPaint(
              painter: _LinePainter(
                _series(media.seed, 30),
                grid: Colors.transparent,
                up: p.textMuted,
                down: p.textMuted,
              ),
            ),
          ),
          Center(
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: const Icon(CupertinoIcons.play_fill, size: 20, color: AppColors.white),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                media.caption,
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 11,
                  color: AppColors.white,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Citation : texte sur la surface, guillemet or comme seul accent.
class _QuoteFrame extends StatelessWidget {
  const _QuoteFrame({required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('«', style: GoogleFonts.ibmPlexSans(fontSize: 32, height: 1, color: p.accent)),
            const Spacer(),
            Text(
              media.caption,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 18,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: p.text,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Publication citée, encadrée d'un filet.
class QuotedPost extends StatelessWidget {
  const QuotedPost({super.key, required this.post, this.onTap});

  final Post post;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.palette.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CreatorAvatar(creator: post.author, size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      post.author.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FeedText.name(context, size: 13.5),
                    ),
                  ),
                  Text(
                    ' · ${formatRelativeShort(post.createdAt)}',
                    style: FeedText.meta(context, size: 13),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                postSpans(
                  post.text,
                  FeedText.body(context, size: 14),
                  FeedText.link(context, size: 14),
                ),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trade partagé, une seule ligne discrète : « Achat SOL/USDT · Total 1 240,50 USDT ».
class TradeCardView extends StatelessWidget {
  const TradeCardView({super.key, required this.trade});

  final TradeCard trade;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final side = trade.isBuy ? 'Achat' : 'Vente';
    return Semantics(
      label: '$side ${trade.pair}, total ${formatAmount(trade.total, 'USDT')}',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$side ', style: TextStyle(color: trade.isBuy ? p.up : p.down)),
            TextSpan(text: trade.pair, style: TextStyle(color: p.text)),
            TextSpan(text: ' · Total ${formatAmount(trade.total, 'USDT')}'),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.ibmPlexSans(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.textMuted,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}

/// Puces crypto sans fond : symbole gris, variation verte ou rouge.
class CoinChips extends StatelessWidget {
  const CoinChips({super.key, required this.coins});

  final List<CoinTag> coins;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 14, runSpacing: 4, children: [for (final c in coins) CoinChip(coin: c)]);
  }
}

class CoinChip extends StatelessWidget {
  const CoinChip({super.key, required this.coin, this.onRemove});

  final CoinTag coin;

  /// Croix de retrait (rédaction) : la puce prend alors un fond léger, car
  /// elle devient un élément qu'on touche.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color =
        coin.change > 0
            ? p.up
            : coin.change < 0
            ? p.down
            : p.textMuted;
    final style = GoogleFonts.ibmPlexSans(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      fontFeatures: tabularFigures,
    );
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(coin.symbol, style: style.copyWith(color: p.textMuted)),
        const SizedBox(width: 4),
        Text(formatPercent(coin.change), style: style.copyWith(color: color)),
      ],
    );
    if (onRemove == null) return label;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 2, 0, 2),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          IconButton(
            onPressed: onRemove,
            iconSize: 14,
            visualDensity: VisualDensity.compact,
            tooltip: 'Retirer ${coin.symbol}',
            icon: Icon(CupertinoIcons.xmark, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Sondage : options à voter, puis barres de résultat.
class PollView extends StatelessWidget {
  const PollView({super.key, required this.poll, required this.onVote});

  final Poll poll;
  final ValueChanged<int> onVote;

  @override
  Widget build(BuildContext context) {
    final total = poll.totalVotes;
    final voted = poll.myVote != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < poll.options.length; i++) ...[
          _PollOption(
            label: poll.options[i],
            share: total == 0 ? 0 : poll.votes[i] / total,
            showResult: voted,
            mine: poll.myVote == i,
            onTap: voted ? null : () => onVote(i),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          '${formatCompactCount(total)} votes${voted ? '' : ' · touchez une réponse pour voter'}',
          style: FeedText.meta(context, size: 13),
        ),
      ],
    );
  }
}

class _PollOption extends StatelessWidget {
  const _PollOption({
    required this.label,
    required this.share,
    required this.showResult,
    required this.mine,
    this.onTap,
  });

  final String label;
  final double share;
  final bool showResult;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(8);
    final percent = '${(share * 100).round()} %';
    return Semantics(
      button: onTap != null,
      label: showResult ? '$label, $percent${mine ? ', votre vote' : ''}' : 'Voter $label',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: mine ? context.palette.link : context.palette.hairline),
            ),
            child: Stack(
              children: [
                if (showResult)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: share),
                    duration: motionDuration(context, const Duration(milliseconds: 420)),
                    curve: Motion.enter,
                    builder:
                        (context, value, _) => FractionallySizedBox(
                          widthFactor: value,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: (mine ? context.palette.link : context.palette.textMuted)
                                  .withValues(alpha: mine ? 0.14 : 0.10),
                              borderRadius: radius,
                            ),
                          ),
                        ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 14,
                            fontWeight: mine ? FontWeight.w500 : FontWeight.w500,
                            color: context.palette.text,
                          ),
                        ),
                      ),
                      if (showResult)
                        Text(
                          percent,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: mine ? context.palette.link : context.palette.text,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Images d'une publication du backend : une pleine largeur, ou une grille
/// de 2 colonnes, coins arrondis 8 ; repli gris si l'image ne charge pas.
class PostImages extends StatelessWidget {
  const PostImages({super.key, required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tile(String url) => ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: p.surface2,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          semanticLabel: 'Image de la publication',
          errorBuilder:
              (_, __, ___) => Center(
                child: Icon(CupertinoIcons.photo, color: p.textMuted, size: 28),
              ),
        ),
      ),
    );
    if (urls.length == 1) {
      return AspectRatio(aspectRatio: 16 / 10, child: tile(urls.first));
    }
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      children: [for (final u in urls) tile(u)],
    );
  }
}
