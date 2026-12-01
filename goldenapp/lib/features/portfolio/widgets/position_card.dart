import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../core/models/position.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';

Color positionStatusColor(AppPalette p, PositionStatus status) => switch (status) {
  PositionStatus.open => p.link,
  PositionStatus.sealed => p.violet,
  PositionStatus.closed => p.textMuted,
};

/// Ligne de position tracée comme la liste des marchés de la référence :
/// pastille ronde de l'actif, « BTC/USDT » + étiquette d'exchange, valeur
/// au centre droit, variation en pastille pleine 76 × 32 à droite. Pas de
/// filet entre les lignes, 64 de haut.
class PositionCard extends StatelessWidget {
  const PositionCard({super.key, required this.position, this.onTap});

  final Position position;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = position;
    final palette = context.palette;
    final muted = GoogleFonts.ibmPlexSans(
      fontSize: 12,
      color: palette.textMuted,
      fontFeatures: tabularFigures,
    );
    final quote = p.quoteAsset;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AssetMonogram(symbol: p.baseAsset),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: p.baseAsset),
                                  if (quote.isNotEmpty)
                                    TextSpan(text: '/$quote', style: muted.copyWith(fontSize: 13)),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: palette.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(child: MiniTag(_capitalized(p.exchange))),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: p.status.label,
                              style: TextStyle(color: positionStatusColor(palette, p.status)),
                            ),
                            TextSpan(text: '  ${p.buyCount} achat${p.buyCount > 1 ? 's' : ''}'),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatUsd(p.marketValue),
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(formatSignedUsd(p.totalPnl), style: muted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                TrendPill(p.pnlPct),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _capitalized(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
