import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Famille d'actifs (puces de l'écran Marchés).
enum MarketCategory {
  layer1('Layer 1'),
  defi('DeFi'),
  stable('Stables'),
  ours('GoldenBridge');

  const MarketCategory(this.label);
  final String label;
}

/// Paire affichée dans Marchés et sur l'Accueil. Données fictives, locales :
/// l'app n'a pas encore de flux de prix (voir la note de l'écran).
class MarketPair {
  const MarketPair({
    required this.base,
    required this.name,
    required this.price,
    required this.change,
    required this.volume,
    required this.category,
    this.quote = 'USDT',
    this.leverage,
  });

  final String base;
  final String quote;
  final String name;
  final double price;

  /// Variation sur 24 h, en %.
  final double change;

  /// Volume sur 24 h, en dollars.
  final double volume;
  final MarketCategory category;

  /// Effet de levier proposé par les stratégies (badge « 5x »), si l'actif en a.
  final int? leverage;

  String get symbol => '$base/$quote';

  /// 24 points de cours sur la journée, reproductibles, finissant sur [price].
  List<double> get sparkline {
    final rnd = math.Random(base.codeUnits.fold<int>(7, (a, c) => a * 31 + c));
    final start = price / (1 + change / 100);
    return [
      for (var i = 0; i < 24; i++)
        i == 23
            ? price
            : start + (price - start) * i / 23 + price * 0.006 * (rnd.nextDouble() - 0.5),
    ];
  }
}

/// Paires de démonstration, de la plus échangée à la moins échangée.
const marketPairs = [
  MarketPair(
    base: 'BTC',
    name: 'Bitcoin',
    price: 67180.42,
    change: 1.57,
    volume: 1.56e9,
    category: MarketCategory.layer1,
    leverage: 10,
  ),
  MarketPair(
    base: 'ETH',
    name: 'Ethereum',
    price: 2704.18,
    change: 0.82,
    volume: 842e6,
    category: MarketCategory.layer1,
    leverage: 10,
  ),
  MarketPair(
    base: 'SOL',
    name: 'Solana',
    price: 182.36,
    change: 1.88,
    volume: 386e6,
    category: MarketCategory.layer1,
    leverage: 5,
  ),
  MarketPair(
    base: 'GOLD',
    name: 'GoldenBridge',
    price: 0.8171,
    change: 4.84,
    volume: 6.77e6,
    category: MarketCategory.ours,
  ),
  MarketPair(
    base: 'XRP',
    name: 'XRP',
    price: 0.5612,
    change: -1.26,
    volume: 215e6,
    category: MarketCategory.layer1,
    leverage: 5,
  ),
  MarketPair(
    base: 'ADA',
    name: 'Cardano',
    price: 0.4503,
    change: 4.01,
    volume: 15.78e6,
    category: MarketCategory.layer1,
    leverage: 5,
  ),
  MarketPair(
    base: 'LINK',
    name: 'Chainlink',
    price: 14.52,
    change: -0.47,
    volume: 61.2e6,
    category: MarketCategory.defi,
    leverage: 5,
  ),
  MarketPair(
    base: 'AAVE',
    name: 'Aave',
    price: 97.29,
    change: 3.47,
    volume: 6.77e6,
    category: MarketCategory.defi,
  ),
  MarketPair(
    base: 'LDO',
    name: 'Lido',
    price: 1.124,
    change: -2.41,
    volume: 9.3e6,
    category: MarketCategory.defi,
  ),
  MarketPair(
    base: 'DAI',
    name: 'Dai',
    price: 1.0002,
    change: 0.01,
    volume: 48e6,
    category: MarketCategory.stable,
  ),
  MarketPair(
    base: 'USDC',
    name: 'USD Coin',
    price: 0.9999,
    change: -0.01,
    volume: 1.02e9,
    category: MarketCategory.stable,
  ),
];

/// Bases mises en favori (étoile), gardées en mémoire le temps de la session.
final favoritePairsProvider = StateProvider<Set<String>>((ref) => {'BTC', 'ETH', 'SOL', 'GOLD'});
