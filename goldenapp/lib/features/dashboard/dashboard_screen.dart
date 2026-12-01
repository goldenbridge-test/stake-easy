import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/models/performance.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../backtest/backtest_screen.dart';
import '../exchanges/exchanges_screen.dart';
import '../learn/learn_screen.dart';
import '../portfolio/widgets/position_card.dart';
import 'dashboard_providers.dart';
import 'models/dashboard_data.dart';
import 'widgets/market_chart_card.dart';

/// Tableau de bord : KPIs de performance, graphique de marché, aperçu des positions.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, this.onOpenPortfolio});

  /// Bascule vers l'onglet Portfolio (fourni par MainNavigation).
  final VoidCallback? onOpenPortfolio;

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    TextStyle tab(bool active) => GoogleFonts.ibmPlexSans(
      fontSize: 18,
      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
      color: active ? p.text : p.textMuted,
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Onglets de tête de l'écran Futures de la référence.
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          const SizedBox(width: 16),
                          Semantics(selected: true, child: Text('Tableau', style: tab(true))),
                          const SizedBox(width: 4),
                          TextButton(
                            onPressed: () => _push(context, const BacktestScreen()),
                            style: TextButton.styleFrom(foregroundColor: p.textMuted),
                            child: Text('Backtest', style: tab(false)),
                          ),
                          TextButton(
                            onPressed: () => _push(context, const LearnPage()),
                            style: TextButton.styleFrom(foregroundColor: p.textMuted),
                            child: Text('Apprendre', style: tab(false)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Exchanges',
                    icon: const Icon(CupertinoIcons.link, size: 20),
                    onPressed: () => _push(context, const ExchangesScreen()),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            Expanded(
              child: AsyncValueView<DashboardData>(
                value: ref.watch(dashboardProvider),
                onRetry: () => invalidateDashboard(ref),
                loadingMessage: 'Chargement du tableau de bord…',
                builder:
                    (context, data) => RefreshIndicator(
                      onRefresh: () => refreshDashboard(ref),
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 32),
                        children: [
                          _Banner(
                            active: data.performance != null,
                            onTap: () => _push(context, const BacktestScreen()),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child:
                                data.performance != null
                                    ? _PerformanceHero(performance: data.performance!)
                                    : _NoStrategy(
                                      onBacktest: () => _push(context, const BacktestScreen()),
                                      onLearn: () => _push(context, const LearnPage()),
                                    ),
                          ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
                            child: MarketChartCard(),
                          ),
                          const SizedBox(height: 16),
                          Container(height: 8, color: p.canvas == p.bg ? p.surface : p.canvas),
                          _BottomTabs(data: data, onOpenPortfolio: onOpenPortfolio),
                        ],
                      ),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau teinté d'or de 40 (« Hot Campaign » sur la référence).
class _Banner extends StatelessWidget {
  const _Banner({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.accent.withValues(alpha: 0.12),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(CupertinoIcons.flame, size: 16, color: p.accentText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    active
                        ? 'Stratégie par zones active : comparez-la à un nouveau backtest'
                        : 'Testez la stratégie sur l\'historique avant de la lancer',
                    style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.text),
                  ),
                ),
                Icon(CupertinoIcons.chevron_right, size: 14, color: p.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Onglets du bas « Positions (n) / Performance », comme Positions / Open
/// Orders sous le carnet de la référence.
class _BottomTabs extends StatefulWidget {
  const _BottomTabs({required this.data, this.onOpenPortfolio});

  final DashboardData data;
  final VoidCallback? onOpenPortfolio;

  @override
  State<_BottomTabs> createState() => _BottomTabsState();
}

class _BottomTabsState extends State<_BottomTabs> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final open = widget.data.openPositions;
    final perf = widget.data.performance;
    final labels = ['Positions (${open.length})', if (perf != null) 'Performance'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    for (final (i, label) in labels.indexed)
                      Semantics(
                        selected: i == _tab,
                        button: true,
                        child: InkWell(
                          onTap: () => setState(() => _tab = i),
                          child: SizedBox(
                            height: 48,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    label,
                                    style: GoogleFonts.ibmPlexSans(
                                      fontSize: 15,
                                      fontWeight: i == _tab ? FontWeight.w600 : FontWeight.w400,
                                      color: i == _tab ? p.text : p.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: 16,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: i == _tab ? p.accent : Colors.transparent,
                                      borderRadius: BorderRadius.circular(1.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.onOpenPortfolio != null)
              IconButton(
                tooltip: 'Voir tous les actifs',
                icon: Icon(CupertinoIcons.doc_text, size: 20, color: p.textMuted),
                onPressed: widget.onOpenPortfolio,
              ),
            const SizedBox(width: 4),
          ],
        ),
        if (_tab == 1 && perf != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _PerformanceGrid(performance: perf),
          )
        else if (open.isEmpty)
          const EmptyView(
            icon: Icons.pie_chart_outline_rounded,
            message: 'Aucune position ouverte pour le moment.',
          )
        else
          for (final pos in open.take(3))
            PositionCard(position: pos, onTap: widget.onOpenPortfolio),
      ],
    );
  }
}

/// Aucune stratégie : bloc d'amorce tracé comme les tâches d'accueil de la
/// référence (titre, bouton or plein 40, ligne « guide » + bouton gris).
class _NoStrategy extends StatelessWidget {
  const _NoStrategy({required this.onBacktest, required this.onLearn});

  final VoidCallback onBacktest;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Aucune stratégie active',
          style: GoogleFonts.ibmPlexSans(fontSize: 20, fontWeight: FontWeight.w600, color: p.text),
        ),
        const SizedBox(height: 4),
        Text(
          'Testez la stratégie sur l\'historique avant de la lancer.',
          style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: onBacktest,
          style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
          child: const Text('Lancer un backtest'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(CupertinoIcons.book, size: 22, color: p.text),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Comprendre la stratégie par zones',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.text,
                ),
              ),
            ),
            FilledButton(onPressed: onLearn, child: const Text('Voir')),
          ],
        ),
      ],
    );
  }
}

class _PerformanceHero extends StatelessWidget {
  const _PerformanceHero({required this.performance});

  final Performance performance;

  @override
  Widget build(BuildContext context) {
    final p = performance;
    return HeroBalanceCard(
      label: 'Capital investi',
      value: formatUsd(p.totalInvested),
      change: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PnlText(p.realizedPnl, fontSize: 14),
          const SizedBox(width: 6),
          PnlText(p.realizedPnlPct, percent: true, fontSize: 14),
          Text('  P&L réalisé', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: HeroStat(label: 'Récupéré', value: formatUsd(p.totalRecoveredFromSells)),
              ),
              Expanded(
                child: HeroStat(
                  label: 'Réussite',
                  value: formatPercent(p.winRatePct, signed: false),
                ),
              ),
              Expanded(child: HeroStat(label: 'Ouvertes', value: '${p.openPositions}')),
            ],
          ),
        ],
      ),
    );
  }
}

class _PerformanceGrid extends StatelessWidget {
  const _PerformanceGrid({required this.performance});

  final Performance performance;

  @override
  Widget build(BuildContext context) {
    final p = performance;
    return StatGrid(
      children: [
        StatCard(
          label: 'Ratio de Sharpe',
          value: p.sharpeRatio.toStringAsFixed(2).replaceAll('.', ','),
          caption: 'Taux sans risque ${formatPercent(p.riskFreeRate * 100, signed: false)}',
        ),
        StatCard(
          label: 'Drawdown max',
          value: formatPercent(-p.maxDrawdownPct.abs()),
          valueColor: context.palette.down,
        ),
        StatCard(
          label: 'Trades',
          value: '${p.totalBuys} / ${p.totalSells}',
          caption: 'Achats / ventes',
        ),
        StatCard(
          label: 'Positions',
          value: '${p.openPositions} / ${p.sealedPositions} / ${p.closedPositions}',
          caption: 'Ouvertes / scellées / clôturées',
        ),
      ],
    );
  }
}
