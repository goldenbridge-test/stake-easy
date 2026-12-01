import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/main_navigation.dart';

import '../fake_backend.dart';
import '../helpers.dart';

void main() {
  setUpAll(disableFontFetching);

  testWidgets('Les cinq onglets de la barre du bas ouvrent leur écran', (tester) async {
    await pumpWithBackend(tester, const MainNavigation(), fullBackend());
    await settle(tester);

    for (final label in ['Accueil', 'Marchés', 'Staking', 'Tableau', 'Actifs']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Profil'), findsNothing);
    expect(find.textContaining('Tâches de démarrage'), findsOneWidget);

    await tester.tap(find.text('Marchés'));
    await settle(tester);
    expect(find.text('Nom / Vol'), findsOneWidget);

    await tester.tap(find.text('Tableau').last);
    await settle(tester);
    expect(find.text('Capital investi'), findsOneWidget);

    await tester.tap(find.text('Actifs'));
    await settle(tester);
    expect(find.text('Valeur totale estimée'), findsOneWidget);
  });

  testWidgets('L\'avatar ouvre le profil, l\'engrenage les paramètres', (tester) async {
    await pumpWithBackend(tester, const MainNavigation(), fullBackend());
    await settle(tester);

    await tester.tap(find.byTooltip('Profil'));
    await settle(tester);
    expect(find.text('Mouhsine Golden'), findsOneWidget);
    expect(find.text('Mes tâches'), findsOneWidget);

    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.text('Thème'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('Accueil : la barre d\'aperçu mène au fil, l\'onglet ramène en haut', (tester) async {
    await pumpWithBackend(tester, const MainNavigation(), fullBackend());
    await settle(tester);

    // Aperçu du fil en bas, au-dessus de la barre de navigation.
    await tester.tap(find.byIcon(CupertinoIcons.chevron_up));
    await settle(tester);
    expect(find.byTooltip('Créer'), findsOneWidget);
    // Onglet Accueil devenu « retour en haut » : seule flèche à l'écran.
    expect(find.byIcon(CupertinoIcons.chevron_up), findsOneWidget);

    await tester.tap(find.text('Accueil'));
    await settle(tester);
    expect(find.byIcon(CupertinoIcons.house_fill), findsOneWidget);
    expect(find.textContaining('Tâches de démarrage'), findsOneWidget);
  });
}
