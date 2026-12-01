import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/shared/utils/formatters.dart';

// Supprime les espaces insécables utilisés par la locale fr_FR.
String _plain(String s) => s.replaceAll(RegExp(r'[  ]'), ' ');

void main() {
  test('formatUsd utilise la virgule décimale', () {
    expect(_plain(formatUsd(1234.5)), '1 234,50 \$');
  });

  test('formatPercent affiche le signe des gains', () {
    expect(_plain(formatPercent(12.345)), '+12,35 %');
    expect(_plain(formatPercent(-3.1)), '-3,10 %');
    expect(_plain(formatPercent(5, signed: false)), '5,00 %');
  });

  test('formatDate en français', () {
    expect(formatDate(DateTime(2026, 11, 19)), '19 nov. 2026');
    expect(formatDate(null), '—');
  });

  test('shortenAddress raccourcit les adresses', () {
    expect(shortenAddress('0x8f3A21cD94b7E0a5C61fD0B2e4A9c7D13e5B9a42'), '0x8f3A…9a42');
    expect(shortenAddress('abc'), 'abc');
  });

  test('formatCompactCount abrège les compteurs', () {
    expect(_plain(formatCompactCount(950)), '950');
    expect(_plain(formatCompactCount(3000)), '3 k');
    expect(_plain(formatCompactCount(12400)), '12,4 k');
    expect(_plain(formatCompactCount(999960)), '1 M');
    expect(_plain(formatCompactCount(1250000)), '1,3 M');
  });

  test('formatRelativeShort : minutes, heures puis date', () {
    final now = DateTime(2026, 11, 30, 12);
    expect(formatRelativeShort(now, now: now), 'à l\'instant');
    expect(formatRelativeShort(now.subtract(const Duration(minutes: 5)), now: now), '5 min');
    expect(formatRelativeShort(now.subtract(const Duration(hours: 10)), now: now), '10 h');
    expect(formatRelativeShort(DateTime(2026, 11, 29, 9), now: now), '29 nov.');
    expect(formatRelativeShort(DateTime(2025, 3, 2), now: now), '2 mars 2025');
  });

  test('formatPrice : décimales selon l\'ordre de grandeur', () {
    expect(_plain(formatPrice(67180.42)), '67 180,42');
    expect(_plain(formatPrice(14.5)), '14,50');
    expect(_plain(formatPrice(0.56123)), '0,5612');
  });

  test('formatCompactUsd : k, M, Md', () {
    expect(_plain(formatCompactUsd(6770)), '6,77 k\$');
    expect(_plain(formatCompactUsd(386e6)), '386 M\$');
    expect(_plain(formatCompactUsd(1.56e9)), '1,56 Md\$');
  });
}
