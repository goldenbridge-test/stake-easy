import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import '../backtest/backtest_screen.dart';
import '../exchanges/exchanges_screen.dart';
import '../learn/learn_screen.dart';
import 'market_data.dart';
import 'widgets/pair_rows.dart';

/// Marchés, à la place de l'écran du même nom sur la référence : recherche
/// grise de 32 en tête, onglets soulignés (Pour vous, Favoris, Crypto),
/// sous-onglets texte, puces, en-tête de colonnes, lignes à pastille pleine.
/// Les cours sont des données de démonstration locales.
class MarketsScreen extends ConsumerStatefulWidget {
  const MarketsScreen({super.key});

  @override
  ConsumerState<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends ConsumerState<MarketsScreen> {
  final _search = TextEditingController();
  String _query = '';
  _Sort _sort = _Sort.volume;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() => _query = _search.text.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<MarketPair> _filter(Iterable<MarketPair> pairs) => [
    for (final pair in pairs)
      if (_query.isEmpty ||
          pair.base.toLowerCase().contains(_query) ||
          pair.name.toLowerCase().contains(_query))
        pair,
  ]..sort(_sort.compare);

  void _toggleFavorite(MarketPair pair) {
    final favorites = ref.read(favoritePairsProvider.notifier);
    final added = !favorites.state.contains(pair.base);
    favorites.state =
        added ? {...favorites.state, pair.base} : ({...favorites.state}..remove(pair.base));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added ? '${pair.base} ajouté aux favoris' : '${pair.base} retiré des favoris',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritePairsProvider);
    return DefaultTabController(
      length: 3,
      initialIndex: 2,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _SearchRow(
                controller: _search,
                sort: _sort,
                onSort: (s) => setState(() => _sort = s),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: AccentTabBar(tabs: ['Pour vous', 'Favoris', 'Crypto']),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    const _ForYouTab(),
                    _PairList(
                      pairs: _filter(marketPairs.where((p) => favorites.contains(p.base))),
                      onLongPress: _toggleFavorite,
                      emptyMessage: 'Appuyez longuement sur une paire pour l\'ajouter aux favoris.',
                    ),
                    _CryptoTab(filter: _filter, onLongPress: _toggleFavorite),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Sort {
  volume('Trier par volume'),
  change('Trier par variation'),
  name('Trier par nom');

  const _Sort(this.label);
  final String label;

  int compare(MarketPair a, MarketPair b) => switch (this) {
    _Sort.volume => b.volume.compareTo(a.volume),
    _Sort.change => b.change.compareTo(a.change),
    _Sort.name => a.base.compareTo(b.base),
  };
}

/// Recherche grise de 32, rayon 6, puis « ⋯ » (tri de la liste).
class _SearchRow extends StatefulWidget {
  const _SearchRow({required this.controller, required this.sort, required this.onSort});

  final TextEditingController controller;
  final _Sort sort;
  final ValueChanged<_Sort> onSort;

  @override
  State<_SearchRow> createState() => _SearchRowState();
}

class _SearchRowState extends State<_SearchRow> {
  final focus = FocusNode();

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
      child: Row(
        children: [
          // Champ visible de 32 (relevé), zone tactile de 48 autour.
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: focus.requestFocus,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  height: 32,
                  child: TextField(
                    focusNode: focus,
                    controller: widget.controller,
                    textInputAction: TextInputAction.search,
                    style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.text),
                    decoration: InputDecoration(
                      hintText: 'Rechercher une crypto',
                      hintStyle: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
                      prefixIcon: Icon(CupertinoIcons.search, size: 17, color: p.textMuted),
                      prefixIconConstraints: const BoxConstraints(minWidth: 36),
                      contentPadding: EdgeInsets.zero,
                      fillColor: p.fill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide(color: p.accent),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          PopupMenuButton<_Sort>(
            tooltip: 'Trier',
            icon: const Icon(CupertinoIcons.ellipsis),
            initialValue: widget.sort,
            onSelected: widget.onSort,
            itemBuilder:
                (_) => [
                  for (final s in _Sort.values) PopupMenuItem(value: s, child: Text(s.label)),
                ],
          ),
        ],
      ),
    );
  }
}

enum _Sub {
  spot('Spot'),
  perp('Perpétuels');

  const _Sub(this.label);
  final String label;
}

class _CryptoTab extends StatefulWidget {
  const _CryptoTab({required this.filter, required this.onLongPress});

  final List<MarketPair> Function(Iterable<MarketPair>) filter;
  final ValueChanged<MarketPair> onLongPress;

  @override
  State<_CryptoTab> createState() => _CryptoTabState();
}

class _CryptoTabState extends State<_CryptoTab> {
  _Sub _sub = _Sub.spot;
  MarketCategory? _category;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pairs = widget.filter(
      marketPairs.where(
        (pair) =>
            (_sub == _Sub.spot || pair.leverage != null) &&
            (_category == null || pair.category == _category),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sous-onglets texte 14 : actif plein 500, autres gris.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              for (final s in _Sub.values)
                Semantics(
                  selected: s == _sub,
                  button: true,
                  child: InkWell(
                    onTap: () => setState(() => _sub = s),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            s.label,
                            style: GoogleFonts.ibmPlexSans(
                              fontSize: 14,
                              fontWeight: s == _sub ? FontWeight.w500 : FontWeight.w400,
                              color: s == _sub ? p.text : p.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 12, right: 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ChoicePills<MarketCategory?>(
                    options: const [null, ...MarketCategory.values],
                    selected: _category,
                    labelOf: (c) => c?.label ?? 'Tous',
                    onSelected: (c) => setState(() => _category = c),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'USDT',
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.text,
                ),
              ),
              Icon(Icons.arrow_drop_down, size: 18, color: p.text),
            ],
          ),
        ),
        Expanded(child: _PairList(pairs: pairs, onLongPress: widget.onLongPress)),
      ],
    );
  }
}

/// En-tête de colonnes gris 12 et lignes ; squelette au premier affichage
/// (400 ms), comme le changement d'onglet de la référence.
class _PairList extends StatefulWidget {
  const _PairList({required this.pairs, required this.onLongPress, this.emptyMessage});

  final List<MarketPair> pairs;
  final ValueChanged<MarketPair> onLongPress;
  final String? emptyMessage;

  @override
  State<_PairList> createState() => _PairListState();
}

class _PairListState extends State<_PairList> {
  late final Future<void> _warmUp = Future.delayed(const Duration(milliseconds: 400));

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.ibmPlexSans(fontSize: 12, color: context.palette.textMuted);
    return FutureBuilder<void>(
      future: _warmUp,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ListSkeleton(label: 'Chargement des marchés');
        }
        if (widget.pairs.isEmpty) {
          return EmptyView(
            icon: CupertinoIcons.star,
            message: widget.emptyMessage ?? 'Aucune paire ne correspond.',
          );
        }
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  Expanded(child: Text('Nom / Vol', style: style)),
                  Text('Dernier prix', style: style),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: TrendPill.width,
                    child: Text('Var. 24h', textAlign: TextAlign.end, style: style),
                  ),
                ],
              ),
            ),
            for (final pair in widget.pairs)
              MarketPairRow(pair: pair, onLongPress: () => widget.onLongPress(pair)),
          ],
        );
      },
    );
  }
}

/// « Pour vous » : bandeau du jour, puis deux blocs côte à côte (plus forte
/// hausse avec courbe, raccourcis), comme Top Movers / Trade Ideas.
class _ForYouTab extends StatelessWidget {
  const _ForYouTab();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sorted = [...marketPairs]..sort((a, b) => b.change.compareTo(a.change));
    final top = sorted.first;
    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    return ColoredBox(
      color: p.canvas,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          BlockCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _BriefTag(),
                      const SizedBox(height: 8),
                      Text(
                        '${top.name} mène la séance, ${formatPercent(top.change)} sur 24 h',
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: p.text,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: BlockCard(
                    title: 'Plus forte hausse',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AssetMonogram(symbol: top.base, size: 24, tinted: true),
                            const SizedBox(width: 8),
                            Text(
                              top.base,
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: p.text,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatPercent(top.change),
                          style: GoogleFonts.ibmPlexSans(fontSize: 16, color: p.up),
                        ),
                        Text(
                          'sur 24 h',
                          style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                        ),
                        const SizedBox(height: 16),
                        Sparkline(values: top.sparkline, color: p.up, height: 48),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BlockCard(
                    title: 'Outils',
                    child: Column(
                      children: [
                        _ToolRow(
                          icon: CupertinoIcons.graph_square,
                          label: 'Backtest',
                          onTap: () => push(const BacktestScreen()),
                        ),
                        _ToolRow(
                          icon: CupertinoIcons.link,
                          label: 'Exchanges',
                          onTap: () => push(const ExchangesScreen()),
                        ),
                        _ToolRow(
                          icon: CupertinoIcons.book,
                          label: 'Apprendre',
                          onTap: () => push(const LearnPage()),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BlockCard(
            title: 'Plus fortes baisses',
            bleed: true,
            child: Column(
              children: [for (final pair in sorted.reversed.take(3)) MarketPairRow(pair: pair)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Étiquette double « Marché | Brief » du bandeau (or plein puis contour).
class _BriefTag extends StatelessWidget {
  const _BriefTag();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = GoogleFonts.ibmPlexSans(fontSize: 12, fontWeight: FontWeight.w600);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: p.violet),
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(4)),
          ),
          child: Text('Marché', style: style.copyWith(color: p.violet)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: p.violet,
            border: Border.all(color: p.violet),
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
          ),
          child: Text('Brief', style: style.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(icon, size: 18, color: p.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: GoogleFonts.ibmPlexSans(fontSize: 15, color: p.text)),
            ),
          ],
        ),
      ),
    );
  }
}
