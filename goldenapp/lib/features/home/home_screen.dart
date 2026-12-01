import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/models/social.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/utils/motion.dart';
import '../../shared/widgets/widgets.dart';
import '../auth/wallet_connection_screen.dart';
import '../backtest/backtest_screen.dart';
import '../dashboard/widgets/quick_actions.dart';
import '../exchanges/exchanges_screen.dart';
import '../feed/feed_providers.dart';
import '../feed/feed_screen.dart';
import '../learn/learn_screen.dart';
import '../markets/market_data.dart';
import '../markets/widgets/pair_rows.dart';
import '../profile/profile_screen.dart';
import '../rewards/rewards_screen.dart';
import '../support/support_sheet.dart';

/// Accueil, zone par zone comme l'accueil de la référence : en-tête (avatar,
/// support, bascule Trading / Wallet, cadeaux, notifications), recherche
/// grise à texte défilant, tâches de démarrage, cartes de jetons, tendances,
/// puis le fil social dont les onglets se collent en haut au défilement.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.scrollController,
    this.onOpenMarkets,
    this.onOpenAssets,
    this.onInFeedChanged,
  });

  /// Défilement extérieur, partagé avec la barre du bas (retour en haut).
  final ScrollController scrollController;
  final VoidCallback? onOpenMarkets;
  final VoidCallback? onOpenAssets;

  /// Prévient la barre du bas quand le fil occupe l'écran (icône flèche).
  final ValueChanged<bool>? onInFeedChanged;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

enum _Mode { trading, wallet }

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _Mode _mode = _Mode.trading;

  /// Le fil occupe l'écran (onglets collés en haut) : bouton + visible.
  bool _inFeed = false;

  /// Les onglets du fil sont sous le bas de l'écran : barre d'aperçu en bas.
  bool _feedBelow = true;

  ScrollController get _scroll => widget.scrollController;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || !mounted) return;
    final pos = _scroll.position;
    // Distance entre le haut de l'écran et la barre d'onglets du fil.
    final headerTop = pos.maxScrollExtent - pos.pixels;
    final inFeed = headerTop <= 1;
    final below = headerTop > pos.viewportDimension - FeedTabsRow.height - 12;
    if (inFeed != _inFeed) widget.onInFeedChanged?.call(inFeed);
    if (inFeed != _inFeed || below != _feedBelow) {
      setState(() {
        _inFeed = inFeed;
        _feedBelow = below;
      });
    }
  }

  void _toFeed() {
    final target = _scroll.position.maxScrollExtent;
    final duration = motionDuration(context, Motion.slide);
    if (duration == Duration.zero) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: duration, curve: Motion.ease);
    }
  }

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  Future<void> _create(BuildContext tabContext) async {
    final published = await startCreate(context);
    if (published && tabContext.mounted) DefaultTabController.of(tabContext).animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduce = reduceMotionOf(context);
    return DefaultTabController(
      length: FeedTab.values.length,
      animationDuration: reduce ? Duration.zero : Motion.slide,
      child: Builder(
        builder:
            (tabContext) => Scaffold(
              backgroundColor: p.canvas,
              appBar: _HomeHeader(
                mode: _mode,
                onMode: (m) => setState(() => _mode = m),
                onAvatar: () => _push(const ProfileScreen()),
                onRewards: () => _push(const RewardsScreen()),
              ),
              body: Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: () {
                      ref.invalidate(unreadNotificationsProvider);
                      return ref.read(feedProvider.notifier).refresh();
                    },
                    child: NestedScrollView(
                      controller: _scroll,
                      headerSliverBuilder:
                          (context, _) => [
                            const SliverToBoxAdapter(child: _SearchBar()),
                            if (_mode == _Mode.trading) ...[
                              SliverToBoxAdapter(child: _OnboardingTasks(onPush: _push)),
                              SliverToBoxAdapter(child: _PendingTasks(onOpen: widget.onOpenAssets)),
                              const SliverToBoxAdapter(child: _TokenCards()),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                                  child: BlockCard(
                                    title: 'Raccourcis',
                                    child: QuickActions(
                                      actions: [
                                        QuickAction(
                                          icon: CupertinoIcons.graph_square,
                                          label: 'Backtest',
                                          onTap: () => _push(const BacktestScreen()),
                                        ),
                                        QuickAction(
                                          icon: CupertinoIcons.link,
                                          label: 'Exchanges',
                                          onTap: () => _push(const ExchangesScreen()),
                                        ),
                                        QuickAction(
                                          icon: CupertinoIcons.book,
                                          label: 'Apprendre',
                                          onTap: () => _push(const LearnPage()),
                                        ),
                                        QuickAction(
                                          icon: CupertinoIcons.gift,
                                          label: 'Récompenses',
                                          onTap: () => _push(const RewardsScreen()),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ] else
                              SliverToBoxAdapter(
                                child: _WalletHero(
                                  onConnect: () => _push(const WalletConnectionScreen()),
                                ),
                              ),
                            SliverToBoxAdapter(child: _Trending(onMore: widget.onOpenMarkets)),
                            SliverOverlapAbsorber(
                              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                              sliver: SliverPersistentHeader(
                                pinned: true,
                                delegate: _FeedHeaderDelegate(color: p.bg),
                              ),
                            ),
                          ],
                      body: ColoredBox(
                        color: p.bg,
                        child: TabBarView(
                          children: [for (final t in FeedTab.values) FeedTabList(tab: t)],
                        ),
                      ),
                    ),
                  ),
                  // Aperçu du fil collé en bas tant que ses onglets sont hors écran.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, Motion.fast),
                      child:
                          _feedBelow
                              ? _FeedPeek(onTap: _toFeed)
                              : const SizedBox(width: double.infinity),
                    ),
                  ),
                ],
              ),
              floatingActionButton: AnimatedScale(
                scale: _inFeed ? 1 : 0,
                duration: motionDuration(context, Motion.base),
                curve: Motion.spring,
                child: ComposeButton(onPressed: () => _create(tabContext)),
              ),
            ),
      ),
    );
  }
}

/// En-tête de 48 : avatar 28 (ouvre le profil), support, bascule centrale
/// 32 de haut (segment actif blanc / surface), cadeaux et notifications
/// avec pastille de compte.
class _HomeHeader extends ConsumerWidget implements PreferredSizeWidget {
  const _HomeHeader({
    required this.mode,
    required this.onMode,
    required this.onAvatar,
    required this.onRewards,
  });

  final _Mode mode;
  final ValueChanged<_Mode> onMode;
  final VoidCallback onAvatar;
  final VoidCallback onRewards;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final user = ref.watch(currentUserProvider);
    return AppBar(
      backgroundColor: p.bg,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      centerTitle: true,
      leadingWidth: 100,
      leading: Row(
        children: [
          const SizedBox(width: 4),
          Tooltip(
            message: 'Profil',
            child: InkResponse(
              onTap: onAvatar,
              radius: 24,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                    child: Text(
                      user?.initials ?? '',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.onAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Aide et support',
            icon: const Icon(CupertinoIcons.headphones, size: 22),
            onPressed: () => showSupportSheet(context),
          ),
        ],
      ),
      title: _ModeToggle(mode: mode, onMode: onMode),
      actions: [
        IconButton(
          tooltip: 'Récompenses',
          icon: const Icon(CupertinoIcons.gift, size: 22),
          onPressed: onRewards,
        ),
        Builder(
          builder: (context) {
            final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
            const bell = Icon(CupertinoIcons.bell, size: 22);
            return IconButton(
              tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread non lues',
              icon: unread == 0 ? bell : _Badged(count: unread, child: bell),
              onPressed: () => _showNotifications(context),
            );
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// Pastille rouge de compte en haut à droite d'une icône.
class _Badged extends StatelessWidget {
  const _Badged({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -4,
          right: -6,
          child: Container(
            constraints: const BoxConstraints(minWidth: 14),
            height: 14,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(7)),
            child: Text(
              '$count',
              style: GoogleFonts.ibmPlexSans(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: p.onAccent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bascule à deux positions, 32 de haut, rayon 8, encart de 3 ; le segment
/// actif glisse (200 ms) sous le libellé.
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onMode});

  final _Mode mode;
  final ValueChanged<_Mode> onMode;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget segment(_Mode m, String label) {
      final selected = m == mode;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onMode(m),
          child: SizedBox(
            width: 72,
            height: 48,
            child: Center(
              child: Text(
                label,
                style: GoogleFonts.ibmPlexSans(
                  fontSize: 16,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  color: selected ? p.text : p.textMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 150,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 32,
            decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(8)),
          ),
          AnimatedAlign(
            alignment: mode == _Mode.trading ? Alignment.centerLeft : Alignment.centerRight,
            duration: motionDuration(context, Motion.base),
            curve: Motion.ease,
            child: Container(
              width: 72,
              height: 26,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(6)),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [segment(_Mode.trading, 'Trading'), segment(_Mode.wallet, 'Wallet')],
          ),
        ],
      ),
    );
  }
}

/// Messages du backend (en anglais) traduits pour les cas connus ; les
/// autres restent tels quels.
@visibleForTesting
String notificationText(String message) {
  const verbs = {
    'liked your post.': 'aime votre publication.',
    'commented on your post.': 'a commenté votre publication.',
    'replied to your comment.': 'a répondu à votre commentaire.',
    'started following you.': 'vous suit.',
    'reposted your post.': 'a repartagé votre publication.',
    'quoted your post.': 'a cité votre publication.',
  };
  for (final e in verbs.entries) {
    if (message.endsWith(' ${e.key}')) {
      return '${message.substring(0, message.length - e.key.length - 1)} ${e.value}';
    }
  }
  return message;
}

/// Notifications du backend (`/api/notifications/`), relues à chaque ouverture.
void _showNotifications(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _NotificationsSheet(),
  );
}

class _NotificationsSheet extends ConsumerWidget {
  const _NotificationsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final api = ref.read(socialServiceProvider);
    Future<void> reload() async {
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadNotificationsProvider);
    }

    Future<void> act(Future<void> Function() call) async {
      try {
        await call();
      } catch (_) {
        // Rien à défaire : la liste relue montre l'état réel.
      }
      await reload();
    }

    final hasUnread = (ref.watch(unreadNotificationsProvider).valueOrNull ?? 0) > 0;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Notifications',
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
                if (hasUnread)
                  TextButton(
                    onPressed: () => act(api.markAllRead),
                    child: const Text('Tout marquer comme lu'),
                  ),
              ],
            ),
          ),
          Flexible(
            child: AsyncValueView<List<AppNotification>>(
              value: ref.watch(notificationsProvider),
              onRetry: reload,
              embedded: true,
              isEmpty: (items) => items.isEmpty,
              emptyIcon: CupertinoIcons.bell,
              emptyMessage: 'Aucune notification pour le moment.',
              loadingMessage: 'Chargement des notifications',
              builder:
                  (context, items) => ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      for (final n in items)
                        ListTile(
                          leading: Icon(
                            n.read ? CupertinoIcons.bell : CupertinoIcons.bell_fill,
                            color: n.read ? p.textMuted : p.accentText,
                            size: 20,
                          ),
                          title: Text(
                            notificationText(n.message),
                            style: GoogleFonts.ibmPlexSans(
                              fontSize: 15,
                              fontWeight: n.read ? FontWeight.w400 : FontWeight.w500,
                              color: p.text,
                            ),
                          ),
                          subtitle:
                              n.createdAt == null ? null : Text(formatRelativeShort(n.createdAt!)),
                          onTap: n.read ? null : () => act(() => api.markRead(n.id)),
                        ),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Recherche grise de 44, rayon 8 : loupe, texte qui défile vers le haut
/// toutes les 3 s (fixe en mouvement réduit), icône scan à droite.
class _SearchBar extends ConsumerStatefulWidget {
  const _SearchBar();

  @override
  ConsumerState<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends ConsumerState<_SearchBar> {
  static const _hints = [
    'SOL en tête des hausses du jour',
    'Analyse \$BTC : la zone des 61 000 tient',
    'Nouveau : sondages dans le fil',
  ];
  int _i = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (!reduceMotionOf(context)) {
      _timer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (mounted) setState(() => _i = (_i + 1) % _hints.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.bg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Semantics(
          button: true,
          label: 'Rechercher',
          excludeSemantics: true,
          child: Material(
            color: p.fill,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => showSearch(context: context, delegate: PostSearchDelegate(ref)),
              child: SizedBox(
                height: 44,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Icon(CupertinoIcons.search, size: 18, color: p.textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRect(
                        child: AnimatedSwitcher(
                          duration: motionDuration(context, Motion.slide),
                          transitionBuilder:
                              (child, a) => SlideTransition(
                                position: Tween(
                                  begin: const Offset(0, 1),
                                  end: Offset.zero,
                                ).animate(CurvedAnimation(parent: a, curve: Motion.ease)),
                                child: FadeTransition(opacity: a, child: child),
                              ),
                          child: Align(
                            key: ValueKey(_i),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _hints[_i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSans(fontSize: 15, color: p.textMuted),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(CupertinoIcons.viewfinder, size: 20, color: p.textMuted),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// « Tâches de démarrage n/3 » : barre en 3 segments de 4, titre 20/600,
/// bouton or plein 40, ligne guide + bouton gris « Voir ».
class _OnboardingTasks extends ConsumerWidget {
  const _OnboardingTasks({required this.onPush});

  final ValueChanged<Widget> onPush;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final connected = ref.watch(exchangeConnectionsProvider).valueOrNull?.isNotEmpty ?? false;
    final done = connected ? 2 : 1;
    final (title, action, screen) =
        connected
            ? ('Lancez votre premier backtest', 'Lancer un backtest', const BacktestScreen())
            : ('Connectez un exchange', 'Connecter', const ExchangesScreen() as Widget);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: BlockCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tâches de démarrage $done/3',
              style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: i < done ? p.accent : p.surface2,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => onPush(screen),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
              child: Text(action),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(CupertinoIcons.book, size: 24, color: p.text),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Premiers pas : comprendre la stratégie par zones',
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: p.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: () => onPush(const LearnPage()), child: const Text('Voir')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// « Tâches en attente » : icône, titre 15/500, sous-titre gris, bouton gris.
class _PendingTasks extends ConsumerWidget {
  const _PendingTasks({this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final open = ref.watch(openPositionsProvider).valueOrNull?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: BlockCard(
        title: 'À suivre',
        child: Row(
          children: [
            Icon(CupertinoIcons.doc_text, size: 26, color: p.accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    open == 0 ? 'Aucune position ouverte' : 'Positions ouvertes à surveiller',
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: p.text,
                    ),
                  ),
                  Text(
                    '$open position${open > 1 ? 's' : ''} en cours',
                    style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                  ),
                ],
              ),
            ),
            FilledButton(onPressed: onOpen, child: const Text('Voir')),
          ],
        ),
      ),
    );
  }
}

/// Cartes de jetons, deux à l'écran, qui défilent : rond + symbole gris,
/// prix 22/600, variation avec flèche, courbe du jour.
class _TokenCards extends StatelessWidget {
  const _TokenCards();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = (MediaQuery.sizeOf(context).width - 32 - 12) / 2;
    return SizedBox(
      height: 168,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        scrollDirection: Axis.horizontal,
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final pair = marketPairs[i];
          final up = pair.change >= 0;
          final color = up ? p.up : p.down;
          return Container(
            width: width,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AssetMonogram(symbol: pair.base, size: 24, tinted: true),
                    const SizedBox(width: 8),
                    Text(
                      pair.base,
                      style: GoogleFonts.ibmPlexSans(fontSize: 14, color: p.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatPrice(pair.price),
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ),
                Text(
                  '${up ? '▲' : '▼'} ${formatPercent(pair.change.abs(), signed: false)}',
                  style: GoogleFonts.ibmPlexSans(fontSize: 13, color: color),
                ),
                const Spacer(),
                Sparkline(values: pair.sparkline, color: color, height: 32),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Mode Wallet : accroche centrée en 2 lignes (le second mot en or) et
/// bouton or « Connecter un wallet ».
class _WalletHero extends StatelessWidget {
  const _WalletHero({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = GoogleFonts.ibmPlexSans(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: p.text,
      height: 1.2,
    );
    return ColoredBox(
      color: p.bg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 48),
        child: Column(
          children: [
            Text('Stakez. Suivez.', textAlign: TextAlign.center, style: style),
            Text('Gardez la main.', textAlign: TextAlign.center, style: style),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: onConnect,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(176, 44),
                padding: const EdgeInsets.symmetric(horizontal: 24),
              ),
              child: const Text('Connecter un wallet'),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TrendTab {
  trending('Tendances'),
  gainers('Hausses'),
  perp('Perpétuels');

  const _TrendTab(this.label);
  final String label;
}

/// Bloc « Tendances » : étoile + onglets texte 16, puces de famille et
/// « 24 h ▾ », cinq lignes de paires, « Voir plus » vers Marchés.
class _Trending extends StatefulWidget {
  const _Trending({this.onMore});

  final VoidCallback? onMore;

  @override
  State<_Trending> createState() => _TrendingState();
}

class _TrendingState extends State<_Trending> {
  _TrendTab _tab = _TrendTab.trending;
  MarketCategory? _category;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var pairs = [
      for (final pair in marketPairs)
        if ((_category == null || pair.category == _category) &&
            (_tab != _TrendTab.perp || pair.leverage != null))
          pair,
    ];
    if (_tab == _TrendTab.gainers) pairs.sort((a, b) => b.change.compareTo(a.change));
    pairs = pairs.take(5).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: BlockCard(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Icon(CupertinoIcons.star_fill, size: 18, color: p.textMuted),
                  for (final t in _TrendTab.values)
                    Semantics(
                      selected: t == _tab,
                      button: true,
                      child: InkWell(
                        onTap: () => setState(() => _tab = t),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                t.label,
                                style: GoogleFonts.ibmPlexSans(
                                  fontSize: 16,
                                  fontWeight: t == _tab ? FontWeight.w600 : FontWeight.w400,
                                  color: t == _tab ? p.text : p.textMuted,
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
            Row(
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
                  '24 h',
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
                Icon(Icons.arrow_drop_down, size: 18, color: p.text),
              ],
            ),
            for (final pair in pairs) TrendingPairRow(pair: pair),
            if (widget.onMore != null)
              TextButton(
                onPressed: widget.onMore,
                style: TextButton.styleFrom(foregroundColor: p.textMuted),
                child: const Text('Voir plus'),
              ),
          ],
        ),
      ),
    );
  }
}

/// En-tête collant du fil : coins hauts arrondis 12, poignée 36 × 4,
/// onglets + loupe + profil.
class _FeedHeaderDelegate extends SliverPersistentHeaderDelegate {
  _FeedHeaderDelegate({required this.color});

  final Color color;

  static const double _extent = FeedTabsRow.height + 12;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: const Column(children: [_Handle(), FeedTabsRow()]),
    );
  }

  @override
  bool shouldRebuild(_FeedHeaderDelegate old) => old.color != color;
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12,
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: context.palette.surface2,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// Barre d'aperçu du fil en bas de l'Accueil : poignée, libellés des
/// onglets et chevron ; la toucher fait défiler jusqu'au fil.
class _FeedPeek extends StatelessWidget {
  const _FeedPeek({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Aller au fil',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Handle(),
              SizedBox(
                height: FeedTabsRow.height,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    for (final (i, t) in FeedTab.values.indexed) ...[
                      if (i > 0) const SizedBox(width: 20),
                      Flexible(
                        child: Text(
                          t.label,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 16,
                            fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                            color: i == 0 ? p.text : p.textMuted,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Icon(CupertinoIcons.chevron_up, size: 18, color: p.text),
                    const SizedBox(width: 16),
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
