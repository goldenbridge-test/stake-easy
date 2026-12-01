import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../backtest/backtest_screen.dart';
import '../exchanges/exchanges_screen.dart';
import 'models/portfolio_data.dart';
import 'portfolio_providers.dart';
import '../../core/models/position.dart';
import 'widgets/position_card.dart';
import 'widgets/trade_tile.dart';

/// Actifs (Portfolio), disposé comme l'écran Assets de la référence :
/// « Valeur totale estimée » avec œil, gros solde, rangée de boutons
/// (or puis gris), puis un bloc de lignes d'actifs à puces de filtre.
class PortfolioScreen extends ConsumerStatefulWidget {
  const PortfolioScreen({super.key});

  @override
  ConsumerState<PortfolioScreen> createState() => _PortfolioScreenState();
}

enum _View {
  open('En cours'),
  closed('Clôturées'),
  history('Historique');

  const _View(this.label);
  final String label;
}

class _PortfolioScreenState extends ConsumerState<PortfolioScreen> {
  _View _view = _View.open;
  bool _hidden = false;

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(backgroundColor: p.bg, title: const Text('Actifs')),
      body: AsyncValueView<PortfolioData>(
        value: ref.watch(portfolioProvider),
        onRetry: () {
          ref.invalidate(positionsProvider);
          ref.invalidate(tradesProvider);
        },
        loadingMessage: 'Chargement des actifs…',
        builder: (context, data) {
          final open = data.openPositions;
          final marketValue = open.fold<double>(0, (sum, p) => sum + p.marketValue);
          final pnl = data.positions.fold<double>(0, (sum, p) => sum + p.totalPnl);
          String mask(String v) => _hidden ? '••••••' : v;
          return RefreshIndicator(
            onRefresh: () => refreshPortfolio(ref),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                ColoredBox(
                  color: p.bg,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Valeur totale estimée',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
                              ),
                            ),
                            IconButton(
                              tooltip: _hidden ? 'Afficher les montants' : 'Masquer les montants',
                              icon: Icon(
                                _hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                                size: 16,
                                color: p.textMuted,
                              ),
                              onPressed: () => setState(() => _hidden = !_hidden),
                            ),
                          ],
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            mask(formatUsd(marketValue)),
                            style: GoogleFonts.ibmPlexSans(
                              fontSize: 32,
                              fontWeight: FontWeight.w600,
                              color: p.text,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              'P&L total ',
                              style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                            ),
                            if (_hidden)
                              Text('••••', style: GoogleFonts.ibmPlexSans(color: p.textMuted))
                            else
                              PnlText(pnl, fontSize: 13),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _push(const BacktestScreen()),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(36),
                                  padding: EdgeInsets.zero,
                                  textStyle: GoogleFonts.ibmPlexSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                child: const Text('Backtest'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                onPressed: () => _push(const ExchangesScreen()),
                                style: _grey,
                                child: const Text('Exchanges'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                onPressed: () => setState(() => _view = _View.history),
                                style: _grey,
                                child: const Text('Trades'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: BlockCard(
                    bleed: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: ChoicePills<_View>(
                            options: _View.values,
                            selected: _view,
                            labelOf: (v) => v.label,
                            onSelected: (v) => setState(() => _view = v),
                          ),
                        ),
                        ..._list(context, data),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static final _grey = FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(36),
    padding: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    textStyle: GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w500),
  );

  List<Widget> _list(BuildContext context, PortfolioData data) {
    switch (_view) {
      case _View.history:
        final trades = data.trades;
        final buys = trades.where((t) => t.isBuy).length;
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SectionHeader(
              title: 'Historique des trades',
              subtitle:
                  '$buys achat${buys > 1 ? 's' : ''}, ${trades.length - buys} vente${trades.length - buys > 1 ? 's' : ''}',
            ),
          ),
          if (trades.isEmpty)
            const EmptyView(
              icon: Icons.receipt_long_outlined,
              message: 'Aucun trade exécuté pour le moment.',
            )
          else
            for (final t in trades)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TradeTile(trade: t, symbol: data.symbolOf(t)),
              ),
        ];
      case _View.open || _View.closed:
        final positions = _view == _View.open ? data.openPositions : data.closedPositions;
        if (positions.isEmpty) {
          return [
            EmptyView(
              icon: Icons.pie_chart_outline,
              message:
                  _view == _View.open
                      ? 'Aucune position ouverte pour le moment.'
                      : 'Aucune position clôturée.',
            ),
          ];
        }
        return [for (final p in positions) _AssetRow(position: p)];
    }
  }
}

/// Ligne d'actif tracée comme la liste Crypto d'Assets : rond, paire 16/500
/// et exchange gris, statut à droite ; dessous la valeur 16/500 (« Valeur »)
/// et le P&L % coloré (« P&L »), alignés sur le nom.
class _AssetRow extends StatelessWidget {
  const _AssetRow({required this.position});

  final Position position;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pos = position;
    final caption = GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted);
    final big = GoogleFonts.ibmPlexSans(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: p.text,
      fontFeatures: tabularFigures,
    );
    final pnlColor =
        pos.pnlPct > 0
            ? p.up
            : pos.pnlPct < 0
            ? p.down
            : p.textMuted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AssetMonogram(symbol: pos.baseAsset, tinted: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pos.symbol, style: big),
                    Text(
                      '${pos.exchange.isEmpty ? '' : pos.exchange[0].toUpperCase() + pos.exchange.substring(1)}'
                      '  ${pos.buyCount} achat${pos.buyCount > 1 ? 's' : ''}',
                      style: caption,
                    ),
                  ],
                ),
              ),
              StatusBadge(label: pos.status.label, color: positionStatusColor(p, pos.status)),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatUsd(pos.marketValue), style: big),
                      Text('Valeur', style: caption),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(formatPercent(pos.pnlPct), style: big.copyWith(color: pnlColor)),
                    Text('P&L ${formatSignedUsd(pos.totalPnl)}', style: caption),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
