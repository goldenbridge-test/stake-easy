import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/providers/providers.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/utils/motion.dart';
import '../../shared/widgets/widgets.dart';
import '../rewards/rewards_screen.dart';
import 'models/staking_overview.dart';
import 'staking_providers.dart';
import 'widgets/no_wallet_view.dart';

typedef StakeAction = Future<void> Function(AllowedToken token, String amount);
typedef UnstakeAction = Future<void> Function(AllowedToken token);

/// Staking, disposé comme l'écran Trade de la référence : onglets en tête,
/// token choisi en titre avec flèche, formulaire à gauche (bascule pleine,
/// champs, curseur %, bouton plein), colonne de soldes à droite façon carnet,
/// puis onglets « Positions / Historique » en bas. Lectures on-chain du TokenFarm.
class StakingScreen extends ConsumerWidget {
  const StakingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(stakingActionsProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _TopTabs(),
            Expanded(
              child: AsyncValueView<StakingOverview>(
                value: ref.watch(stakingOverviewProvider),
                onRetry: () => ref.invalidate(stakingOverviewProvider),
                loadingMessage: 'Lecture du contrat de staking…',
                builder:
                    (context, overview) => RefreshIndicator(
                      onRefresh: () => refreshQuietly(ref, stakingOverviewProvider.future),
                      child: _StakingContent(
                        overview: overview,
                        onStake: actions.stake,
                        onUnstake: actions.unstake,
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

/// Onglets texte de tête (« Buy/Sell  Spot  … » sur la référence) :
/// Staking actif, Récompenses ouvre l'écran des récompenses.
class _TopTabs extends ConsumerWidget {
  const _TopTabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    TextStyle style(bool active) => GoogleFonts.ibmPlexSans(
      fontSize: 18,
      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
      color: active ? p.text : p.textMuted,
    );
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Semantics(selected: true, child: Text('Staking', style: style(true))),
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed:
                        () => Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (_) => const RewardsScreen())),
                    style: TextButton.styleFrom(foregroundColor: p.textMuted),
                    child: Text('Récompenses', style: style(false)),
                  ),
                ],
              ),
            ),
          ),
          if (ref.watch(walletAddressProvider) != null)
            IconButton(
              tooltip: 'Changer d\'adresse',
              icon: const Icon(CupertinoIcons.arrow_right_arrow_left, size: 20),
              onPressed: () => showWatchAddressDialog(context, ref),
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _StakingContent extends ConsumerStatefulWidget {
  const _StakingContent({required this.overview, required this.onStake, required this.onUnstake});

  final StakingOverview overview;
  final StakeAction onStake;
  final UnstakeAction onUnstake;

  @override
  ConsumerState<_StakingContent> createState() => _StakingContentState();
}

enum _Mode { stake, unstake }

class _StakingContentState extends ConsumerState<_StakingContent> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  _Mode _mode = _Mode.stake;
  AllowedToken? _token;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _token = widget.overview.tokens.isEmpty ? null : widget.overview.tokens.first;
  }

  @override
  void didUpdateWidget(covariant _StakingContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Après un rafraîchissement, on garde le même token (nouvelles valeurs).
    final tokens = widget.overview.tokens;
    _token =
        tokens.where((t) => t.address == _token?.address).firstOrNull ??
        (tokens.isEmpty ? null : tokens.first);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double get _maxStakeable {
    final t = _token;
    if (t == null) return 0;
    final room = t.maxStake - t.stakingBalance;
    return room < t.walletBalance ? room : t.walletBalance;
  }

  String? _validateAmount(String? raw) {
    final value = double.tryParse((raw ?? '').replaceAll(',', '.').trim());
    if (value == null || value <= 0) return 'Saisissez un montant supérieur à 0';
    final t = _token!;
    if (value > t.walletBalance) return 'Solde insuffisant dans le wallet';
    if (t.stakingBalance + value > t.maxStake) {
      return 'Dépasse le plafond de ${formatAmount(t.maxStake, t.symbol, decimals: 0)}';
    }
    return null;
  }

  void _setPercent(double fraction) {
    final amount = _maxStakeable * fraction;
    _amountController.text = amount == 0 ? '' : amount.toStringAsFixed(4);
    setState(() {});
  }

  double get _percent {
    final value = double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    if (_maxStakeable <= 0) return 0;
    return (value / _maxStakeable).clamp(0, 1);
  }

  Future<void> _submit() async {
    final token = _token;
    if (token == null) return;
    if (_mode == _Mode.stake && !_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final down = context.palette.down;
    setState(() => _submitting = true);
    try {
      if (_mode == _Mode.stake) {
        final text = _amountController.text.trim();
        final amount = double.parse(text.replaceAll(',', '.'));
        await widget.onStake(token, text);
        messenger.showSnackBar(
          SnackBar(
            content: Text('${formatAmount(amount, token.symbol, decimals: 4)} stakés avec succès'),
          ),
        );
        _amountController.clear();
      } else {
        await widget.onUnstake(token);
        messenger.showSnackBar(SnackBar(content: Text('Solde ${token.symbol} retiré du staking')));
      }
    } on WalletRequiredException {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Connectez votre wallet pour signer la transaction. '
            'La signature via WalletConnect arrive bientôt.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: down,
          content: Text(
            e is StateError
                ? e.message
                : 'La transaction a échoué. Vérifiez votre wallet puis réessayez.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickToken() async {
    final picked = await showModalBottomSheet<AllowedToken>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in widget.overview.tokens)
                  ListTile(
                    leading: AssetMonogram(symbol: t.symbol, tinted: true),
                    title: Text(t.symbol),
                    subtitle: Text(t.name),
                    trailing:
                        t.address == _token?.address
                            ? const Icon(CupertinoIcons.checkmark_alt, size: 20)
                            : null,
                    onTap: () => Navigator.pop(context, t),
                  ),
              ],
            ),
          ),
    );
    if (picked != null) setState(() => _token = picked);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.overview;
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PairHeader(
          token: _token,
          network: o.networkName,
          onTap: o.tokens.length > 1 ? _pickToken : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 11, child: o.hasWallet ? _buildForm() : const _NoWalletForm()),
              const SizedBox(width: 12),
              Expanded(flex: 9, child: _Book(overview: o)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(height: 8, color: p.canvas == p.bg ? p.surface : p.canvas),
        _BottomTabs(overview: o),
      ],
    );
  }

  Widget _buildForm() {
    final t = _token;
    final p = context.palette;
    if (t == null) {
      return const EmptyView(
        icon: Icons.token_outlined,
        message: 'Aucun token n\'est autorisé au staking pour le moment.',
      );
    }
    final fill = _mode == _Mode.stake ? p.up : p.down;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ModeToggle(mode: _mode, onChanged: (m) => setState(() => _mode = m)),
          const SizedBox(height: 4),
          _FieldBox(label: 'Token', value: '${t.symbol} · ${t.name}'),
          const SizedBox(height: 8),
          if (_mode == _Mode.stake) ...[
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              validator: _validateAmount,
              onChanged: (_) => setState(() {}),
              textAlign: TextAlign.center,
              style: GoogleFonts.ibmPlexSans(fontSize: 15, color: p.text),
              decoration: InputDecoration(
                hintText: 'Montant',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                suffixText: t.symbol,
                suffixStyle: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
                errorMaxLines: 2,
              ),
            ),
            const SizedBox(height: 4),
            _PercentSlider(value: _percent, onChanged: _setPercent),
          ] else
            _FieldBox(
              label: 'Solde staké',
              value: formatAmount(t.stakingBalance, t.symbol, decimals: 4),
            ),
          const SizedBox(height: 4),
          _InfoLine(
            label: 'Disponible',
            value: formatAmount(t.walletBalance, t.symbol, decimals: 2),
          ),
          _InfoLine(label: 'Max', value: formatAmount(_maxStakeable, t.symbol, decimals: 2)),
          _InfoLine(label: 'Plafond', value: formatAmount(t.maxStake, t.symbol, decimals: 0)),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _submitting || (_mode == _Mode.unstake && !t.isStaked) ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: fill,
              foregroundColor: p.onTrend,
              minimumSize: const Size.fromHeight(40),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w500),
            ),
            child:
                _submitting
                    ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: p.onTrend),
                    )
                    : Text(_mode == _Mode.stake ? 'Staker ${t.symbol}' : 'Tout retirer'),
          ),
          if (!widget.overview.canSign) ...[
            const SizedBox(height: 8),
            Text(
              'Lecture seule : la signature se fera depuis votre wallet.',
              style: GoogleFonts.ibmPlexSans(fontSize: 11.5, color: p.textMuted, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

/// « GOLD ▾ » 20/600 et réseau en gris, comme « BTCUSDT ▾ ».
class _PairHeader extends StatelessWidget {
  const _PairHeader({required this.token, required this.network, this.onTap});

  final AllowedToken? token;
  final String network;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 16, 4),
      child: Row(
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      token == null ? 'Staking' : '${token!.symbol} Pool',
                      style: GoogleFonts.ibmPlexSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    if (onTap != null) Icon(Icons.arrow_drop_down, color: p.text),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              network,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Champ en lecture (fond gris, rayon 6, 40 de haut) : libellé gris à gauche.
class _FieldBox extends StatelessWidget {
  const _FieldBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(6)),
      child: Row(
        children: [
          Text(label, style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: p.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Curseur à losanges 0 / 25 / 50 / 75 / 100 % du montant stakable.
class _PercentSlider extends StatelessWidget {
  const _PercentSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2,
        activeTrackColor: p.text,
        inactiveTrackColor: p.surface2,
        thumbColor: p.bg,
        overlayColor: p.text.withValues(alpha: 0.08),
        thumbShape: _DiamondThumb(border: p.text),
        tickMarkShape: _DiamondTick(color: p.surface2, active: p.text),
        activeTickMarkColor: p.text,
        inactiveTickMarkColor: p.surface2,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: Slider(
        value: value,
        divisions: 4,
        semanticFormatterCallback: (v) => '${(v * 100).round()} % du maximum',
        onChanged: onChanged,
      ),
    );
  }
}

class _DiamondThumb extends SliderComponentShape {
  const _DiamondThumb({required this.border});

  final Color border;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(14, 14);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final path =
        Path()
          ..moveTo(center.dx, center.dy - 7)
          ..lineTo(center.dx + 7, center.dy)
          ..lineTo(center.dx, center.dy + 7)
          ..lineTo(center.dx - 7, center.dy)
          ..close();
    context.canvas
      ..drawPath(path, Paint()..color = sliderTheme.thumbColor!)
      ..drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }
}

class _DiamondTick extends SliderTickMarkShape {
  const _DiamondTick({required this.color, required this.active});

  final Color color;
  final Color active;

  @override
  Size getPreferredSize({required SliderThemeData sliderTheme, required bool isEnabled}) =>
      const Size(8, 8);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    required bool isEnabled,
    required TextDirection textDirection,
  }) {
    final on = center.dx <= thumbCenter.dx;
    final path =
        Path()
          ..moveTo(center.dx, center.dy - 4)
          ..lineTo(center.dx + 4, center.dy)
          ..lineTo(center.dx, center.dy + 4)
          ..lineTo(center.dx - 4, center.dy)
          ..close();
    context.canvas.drawPath(path, Paint()..color = on ? active : color);
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSans(
                fontSize: 12,
                color: p.text,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sans wallet : même emplacement que le formulaire, titre, texte et bouton
/// plein pleine largeur (« Continue Verification » sur la référence).
class _NoWalletForm extends ConsumerWidget {
  const _NoWalletForm();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _ModeToggle(mode: _Mode.stake),
        const SizedBox(height: 12),
        Text(
          'Aucun wallet connecté',
          style: GoogleFonts.ibmPlexSans(fontSize: 16, fontWeight: FontWeight.w600, color: p.text),
        ),
        const SizedBox(height: 6),
        Text(
          'Consultez une adresse pour lire ses soldes et ses dépôts.',
          style: GoogleFonts.ibmPlexSans(fontSize: 13, color: p.textMuted, height: 1.4),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => showWatchAddressDialog(context, ref),
          style: ElevatedButton.styleFrom(
            backgroundColor: p.up,
            foregroundColor: p.onTrend,
            minimumSize: const Size.fromHeight(40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: GoogleFonts.ibmPlexSans(fontSize: 15, fontWeight: FontWeight.w500),
          ),
          child: const Text('Consulter une adresse'),
        ),
      ],
    );
  }
}

/// Colonne de droite façon carnet d'ordres : soldes du wallet en haut,
/// valeur totale stakée au milieu (gros chiffre), montants stakés en vert
/// dessous, chacun avec sa barre de profondeur (part du plafond).
class _Book extends StatelessWidget {
  const _Book({required this.overview});

  final StakingOverview overview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tokens = overview.tokens;
    final head = GoogleFonts.ibmPlexSans(fontSize: 11, color: p.textMuted, height: 1.3);
    double share(double v, double max) => max <= 0 ? 0 : (v / max).clamp(0, 1).toDouble();
    final staked = tokens.fold<double>(0, (s, t) => s + t.stakingBalance);
    final wallet = tokens.fold<double>(0, (s, t) => s + t.walletBalance);
    final ratio = staked + wallet == 0 ? 0.5 : staked / (staked + wallet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [Expanded(child: Text('Token', style: head)), Text('Wallet', style: head)]),
        const SizedBox(height: 4),
        for (final t in tokens)
          _BookRow(
            left: t.symbol,
            right: formatPrice(t.walletBalance),
            color: p.down,
            depth: share(t.walletBalance, t.maxStake),
          ),
        if (tokens.isEmpty) _BookRow(left: '—', right: '—', color: p.textMuted, depth: 0),
        const SizedBox(height: 8),
        Text('Valeur totale stakée', style: head),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatPrice(overview.userTotalValue),
            style: GoogleFonts.ibmPlexSans(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: p.up,
              fontFeatures: tabularFigures,
            ),
          ),
        ),
        Text('≈ ${overview.valueUnit}', style: head),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: Text('Staké', style: head)), Text('Montant', style: head)]),
        const SizedBox(height: 4),
        for (final t in tokens)
          _BookRow(
            left: t.symbol,
            right: formatPrice(t.stakingBalance),
            color: p.up,
            depth: share(t.stakingBalance, t.maxStake),
          ),
        if (tokens.isEmpty) _BookRow(left: '—', right: '—', color: p.textMuted, depth: 0),
        const SizedBox(height: 10),
        // Barre de répartition staké / wallet, comme le ratio achats / ventes.
        Row(
          children: [
            Text(
              formatPercent(ratio * 100, signed: false),
              style: GoogleFonts.ibmPlexSans(fontSize: 11, color: p.up),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: Row(
                    children: [
                      Expanded(flex: (ratio * 100).round(), child: ColoredBox(color: p.up)),
                      Expanded(flex: 100 - (ratio * 100).round(), child: ColoredBox(color: p.down)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({
    required this.left,
    required this.right,
    required this.color,
    required this.depth,
  });

  final String left;
  final String right;
  final Color color;
  final double depth;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 24,
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerRight,
              widthFactor: depth,
              child: ColoredBox(color: color.withValues(alpha: 0.12)),
            ),
          ),
          Row(
            children: [
              Flexible(
                child: Text(
                  left,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: GoogleFonts.ibmPlexSans(fontSize: 12.5, color: color),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  right,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 12.5,
                    color: p.text,
                    fontFeatures: tabularFigures,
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

/// Onglets du bas « Positions (n) / Historique » soulignés.
class _BottomTabs extends StatefulWidget {
  const _BottomTabs({required this.overview});

  final StakingOverview overview;

  @override
  State<_BottomTabs> createState() => _BottomTabsState();
}

class _BottomTabsState extends State<_BottomTabs> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final staked = widget.overview.tokens.where((t) => t.isStaked).toList();
    final labels = ['Positions (${staked.length})', 'Historique'];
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
                                  AnimatedOpacity(
                                    opacity: i == _tab ? 1 : 0,
                                    duration: motionDuration(context, Motion.fast),
                                    child: Container(
                                      width: 16,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: p.accent,
                                        borderRadius: BorderRadius.circular(1.5),
                                      ),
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
          ],
        ),
        if (_tab == 1)
          const EmptyView(
            icon: CupertinoIcons.doc_text,
            message: 'Aucune opération signée depuis cet appareil.',
          )
        else if (staked.isEmpty)
          const EmptyView(icon: CupertinoIcons.doc_text, message: 'Aucune position stakée.')
        else
          for (final t in staked)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  AssetMonogram(symbol: t.symbol, tinted: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.symbol,
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: p.text,
                          ),
                        ),
                        Text(
                          t.name,
                          style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatAmount(t.stakingBalance, t.symbol, decimals: 2),
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: p.text,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      Text(
                        '≈ ${formatAmount(t.stakedValue, widget.overview.valueUnit, decimals: 2)}',
                        style: GoogleFonts.ibmPlexSans(fontSize: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Bascule Staker / Retirer de l'écran Trade : deux moitiés de 32, rayon 6 ;
/// l'active pleine (vert pour staker, rouge pour retirer), l'autre grise.
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, this.onChanged});

  final _Mode mode;
  final ValueChanged<_Mode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget half(_Mode m, String label, Color fill) {
      final selected = m == mode;
      return Expanded(
        child: Semantics(
          selected: selected,
          inMutuallyExclusiveGroup: true,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null ? null : () => onChanged!(m),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AnimatedContainer(
                duration: motionDuration(context, Motion.fast),
                curve: Motion.ease,
                constraints: const BoxConstraints(minHeight: 32),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? fill : p.fill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: selected ? p.onTrend : p.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        half(_Mode.stake, 'Staker', p.up),
        const SizedBox(width: 8),
        half(_Mode.unstake, 'Retirer', p.down),
      ],
    );
  }
}
