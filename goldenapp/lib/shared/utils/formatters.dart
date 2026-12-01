import 'package:intl/intl.dart';

// Formatage des montants, pourcentages et dates en français.
// Les formats de nombres d'intl fonctionnent sans initialisation de locale ;
// les dates sont formatées à la main pour éviter initializeDateFormatting.

final NumberFormat _amount = NumberFormat.decimalPatternDigits(locale: 'fr_FR', decimalDigits: 2);

/// 12 345,67 $ (quote en USDT, affichée en dollars).
// Espace fine insécable avant l'unité : « $ » et « % » ne partent jamais seuls à la ligne.
String formatUsd(double value) => '${_amount.format(value)}\u202F\$';

/// Montant suivi d'un symbole libre : 1 250,00 GLD.
String formatAmount(double value, String symbol, {int decimals = 2}) {
  final f = NumberFormat.decimalPatternDigits(locale: 'fr_FR', decimalDigits: decimals);
  return '${f.format(value)} $symbol';
}

/// +12,34 % / -3,10 % (signe toujours affiché).
String formatPercent(double value, {bool signed = true}) {
  final sign = signed && value > 0 ? '+' : '';
  return '$sign${_amount.format(value)}\u202F%';
}

/// +123,45 $ avec signe, pour les P&L.
String formatSignedUsd(double value) {
  final sign = value > 0 ? '+' : '';
  return '$sign${formatUsd(value)}';
}

/// Quantité d'actif de base, jusqu'à 6 décimales significatives.
String formatQuantity(double value) {
  final f = NumberFormat.decimalPatternDigits(
    locale: 'fr_FR',
    decimalDigits: value.abs() >= 1 ? 4 : 6,
  );
  return f.format(value);
}

const _months = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// 19 nov. 2026
String formatDate(DateTime? date) {
  if (date == null) return '—';
  final d = date.toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// 19 nov. 2026 · 14:05
String formatDateTime(DateTime? date) {
  if (date == null) return '—';
  final d = date.toLocal();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${formatDate(d)} · $hh:$mm';
}

/// Adresse ou clé raccourcie : 0x1234…5678
String shortenAddress(String value, {int head = 6, int tail = 4}) {
  if (value.length <= head + tail + 1) return value;
  return '${value.substring(0, head)}…${value.substring(value.length - tail)}';
}

/// Compteur court pour les réseaux sociaux : 950, 12,4 k, 1,2 M.
/// Espace fine insécable avant l'unité, sans décimale inutile (3 k, pas 3,0 k).
String formatCompactCount(int value) {
  String scaled(double v, String unit) {
    final rounded = (v * 10).round() / 10;
    final text =
        rounded == rounded.roundToDouble()
            ? rounded.toStringAsFixed(0)
            : rounded.toStringAsFixed(1).replaceAll('.', ',');
    return '$text $unit';
  }

  final n = value.abs();
  final sign = value < 0 ? '-' : '';
  if (n < 1000) return '$value';
  if (n < 999950) return '$sign${scaled(n / 1000, 'k')}';
  return '$sign${scaled(n / 1000000, 'M')}';
}

/// Âge court d'une publication : « à l'instant », « 5 min », « 10 h »,
/// puis la date (« 29 nov. », avec l'année si elle diffère).
String formatRelativeShort(DateTime date, {DateTime? now}) {
  final ref = (now ?? DateTime.now()).toLocal();
  final d = date.toLocal();
  final diff = ref.difference(d);
  if (diff.inMinutes < 1) return 'à l\'instant';
  if (diff.inHours < 1) return '${diff.inMinutes} min';
  if (diff.inDays < 1) return '${diff.inHours} h';
  final day = '${d.day} ${_months[d.month - 1]}';
  return d.year == ref.year ? day : '$day ${d.year}';
}

/// Prix d'une paire, sans unité : 2 décimales dès 1, 4 en dessous
/// (67 180,42 / 14,50 / 0,5612).
String formatPrice(double value) {
  final f = NumberFormat.decimalPatternDigits(
    locale: 'fr_FR',
    decimalDigits: value.abs() >= 1 ? 2 : 4,
  );
  return f.format(value);
}

/// Montant en dollars abrégé à 3 chiffres : 6,77 k$, 386 M$, 1,56 Md$.
String formatCompactUsd(double value) {
  final n = value.abs();
  final (scaled, unit) =
      n >= 1e9
          ? (n / 1e9, 'Md')
          : n >= 1e6
          ? (n / 1e6, 'M')
          : n >= 1e3
          ? (n / 1e3, 'k')
          : (n, '');
  final digits = scaled >= 100 ? 0 : (scaled >= 10 ? 1 : 2);
  final f = NumberFormat.decimalPatternDigits(locale: 'fr_FR', decimalDigits: digits);
  return '${value < 0 ? '-' : ''}${f.format(scaled)} $unit\$';
}
