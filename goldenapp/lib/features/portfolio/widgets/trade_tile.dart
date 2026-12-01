import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/formatters.dart';
import '../../../core/models/trade.dart';

/// Ligne d'historique : sens (achat/vente), prix, montants, date.
class TradeTile extends StatelessWidget {
  const TradeTile({super.key, required this.trade, this.symbol});

  final Trade trade;

  /// Actif (`BTC/USDT`), absent de TradeSerializer : déduit de la position.
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final t = trade;
    final color = t.isBuy ? context.palette.up : context.palette.down;
    final symbol = this.symbol;
    final base = symbol?.split('/').first ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t.sideLabel}${symbol != null ? ' · $symbol' : ''}',
                  style: GoogleFonts.ibmPlexSans(
                    fontWeight: FontWeight.w500,
                    color: context.palette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatQuantity(t.amountBase)} $base à ${formatUsd(t.price)}',
                  style: GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${t.isBuy ? '-' : '+'}${formatUsd(t.amountQuote)}',
                style: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w500, color: color),
              ),
              const SizedBox(height: 2),
              Text(
                formatDate(t.executedAt),
                style: GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
