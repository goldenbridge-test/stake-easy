import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../market_data.dart';

/// « BTC/USDT  10x » : base 16/500, quote grise 12, badge de levier.
class _PairName extends StatelessWidget {
  const _PairName({required this.pair, this.showQuote = true});

  final MarketPair pair;
  final bool showQuote;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: pair.base),
                if (showQuote)
                  TextSpan(
                    text: ' /${pair.quote}',
                    style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.ibmPlexSans(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: p.text,
            ),
          ),
        ),
        if (pair.leverage case final x?) ...[
          const SizedBox(width: 6),
          Flexible(child: MiniTag('${x}x')),
        ],
      ],
    );
  }
}

TextStyle _muted(BuildContext context) => GoogleFonts.ibmPlexSans(
  fontSize: 12,
  color: context.palette.textMuted,
  fontFeatures: tabularFigures,
);

/// Ligne de l'écran Marchés : rond de l'actif 24, nom + levier, nom long et
/// volume gris ; dernier prix et équivalent en dollars ; pastille pleine
/// 76 × 32. Pas de filet, 64 de haut (75 px relevés).
class MarketPairRow extends StatelessWidget {
  const MarketPairRow({super.key, required this.pair, this.onLongPress});

  final MarketPair pair;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              AssetMonogram(symbol: pair.base, size: 24, tinted: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PairName(pair: pair),
                    const SizedBox(height: 2),
                    Text(
                      '${pair.name} | ${formatCompactUsd(pair.volume)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _muted(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPrice(pair.price),
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: p.text,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('${formatPrice(pair.price)} \$', style: _muted(context)),
                ],
              ),
              const SizedBox(width: 12),
              TrendPill(pair.change),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne « Tendances » de l'Accueil : rond 32, nom + levier, volume gris ;
/// prix 16/500 et variation colorée 12 en dessous (pas de pastille).
class TrendingPairRow extends StatelessWidget {
  const TrendingPairRow({super.key, required this.pair});

  final MarketPair pair;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color =
        pair.change > 0
            ? p.up
            : pair.change < 0
            ? p.down
            : p.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          AssetMonogram(symbol: pair.base, size: 32, tinted: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PairName(pair: pair, showQuote: false),
                const SizedBox(height: 2),
                Text(
                  '${formatCompactUsd(pair.volume / 24)}   ${formatCompactUsd(pair.volume)}',
                  style: _muted(context),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${formatPrice(pair.price)} \$',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: p.text,
                  fontFeatures: tabularFigures,
                ),
              ),
              const SizedBox(height: 2),
              Text(formatPercent(pair.change), style: _muted(context).copyWith(color: color)),
            ],
          ),
        ],
      ),
    );
  }
}
