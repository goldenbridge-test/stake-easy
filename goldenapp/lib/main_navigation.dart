import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:goldenapp/features/dashboard/dashboard_screen.dart';
import 'package:goldenapp/features/home/home_screen.dart';
import 'package:goldenapp/features/markets/markets_screen.dart';
import 'package:goldenapp/features/portfolio/portfolio_screen.dart';
import 'package:goldenapp/features/staking/staking_screen.dart';

import 'app_theme.dart';
import 'shared/utils/motion.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

/// Les cinq emplacements de la barre du bas de la référence : Accueil,
/// Marchés, Staking au centre (place de Trade), Tableau (place de Futures),
/// Actifs. Le profil s'ouvre depuis l'avatar de l'Accueil.
class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  static const int _marketsIndex = 1;
  static const int _assetsIndex = 4;

  /// Défilement de l'Accueil : la barre du bas en déduit l'état « dans le
  /// fil » (icône flèche vers le haut) et s'en sert pour remonter.
  final _homeScroll = ScrollController();
  bool _homeInFeed = false;

  late final List<Widget> _screens = [
    HomeScreen(
      scrollController: _homeScroll,
      onOpenMarkets: () => _select(_marketsIndex),
      onOpenAssets: () => _select(_assetsIndex),
      onInFeedChanged: (inFeed) => setState(() => _homeInFeed = inFeed),
    ),
    const MarketsScreen(),
    const StakingScreen(),
    DashboardScreen(onOpenPortfolio: () => _select(_assetsIndex)),
    const PortfolioScreen(),
  ];

  @override
  void dispose() {
    _homeScroll.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _selectedIndex) {
      // Accueil déjà ouvert et fil à l'écran : retour en haut, comme la référence.
      if (index == 0 && _homeInFeed && _homeScroll.hasClients) {
        final duration = motionDuration(context, Motion.slide);
        if (duration == Duration.zero) {
          _homeScroll.jumpTo(0);
        } else {
          _homeScroll.animateTo(0, duration: duration, curve: Motion.ease);
        }
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: _BottomBar(
        selected: _selectedIndex,
        homeInFeed: _homeInFeed,
        onSelect: _select,
      ),
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const _backToTop = _Destination(
  'Haut de page',
  CupertinoIcons.chevron_up,
  CupertinoIcons.chevron_up,
);

const _destinations = [
  _Destination('Accueil', CupertinoIcons.house, CupertinoIcons.house_fill),
  _Destination('Marchés', Icons.show_chart_rounded, Icons.show_chart_rounded),
  _Destination('Staking', CupertinoIcons.arrow_2_circlepath, CupertinoIcons.arrow_2_circlepath),
  _Destination('Tableau', CupertinoIcons.doc_chart, CupertinoIcons.doc_chart_fill),
  _Destination('Actifs', CupertinoIcons.creditcard, CupertinoIcons.creditcard_fill),
];

/// Barre du bas relevée sur la référence : fond de l'app, filet fin en haut,
/// 5 icônes au trait de 24, libellés 11. Onglet actif : icône pleine à
/// l'encre du texte avec un point or, libellé plein en 500 ; inactifs gris.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.homeInFeed, required this.onSelect});

  final int selected;
  final bool homeInFeed;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(color: p.bg, border: Border(top: BorderSide(color: p.hairline))),
      child: SafeArea(
        top: false,
        // Hauteur fixe de barre d'onglets : le texte grandit jusqu'à 1,3×.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                for (final (i, d) in _destinations.indexed)
                  Expanded(
                    child: _BarItem(
                      // Fil de l'Accueil à l'écran : l'onglet devient « retour en haut ».
                      destination: i == 0 && selected == 0 && homeInFeed ? _backToTop : d,
                      selected: i == selected,
                      onTap: () => onSelect(i),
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

class _BarItem extends StatelessWidget {
  const _BarItem({required this.destination, required this.selected, required this.onTap});

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final duration = motionDuration(context, Motion.fast);
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 30,
              height: 26,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: duration,
                    child: Icon(
                      selected ? destination.activeIcon : destination.icon,
                      key: ValueKey((selected, destination.label)),
                      size: 24,
                      color: selected ? p.text : p.textMuted,
                    ),
                  ),
                  // Point or de l'onglet actif, en haut à droite de l'icône.
                  Positioned(
                    top: 1,
                    right: 1,
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: duration,
                      curve: Motion.spring,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              identical(destination, _backToTop) ? 'Accueil' : destination.label,
              maxLines: 1,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? p.text : p.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
