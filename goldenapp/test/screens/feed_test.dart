import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/features/home/home_screen.dart';

import '../fake_backend.dart';
import '../helpers.dart';

/// Ouvre l'Accueil (faux backend social) puis descend jusqu'au fil par la
/// barre d'aperçu du bas.
Future<FakeBackend> _pumpFeed(
  WidgetTester tester, {
  bool reduceMotion = false,
  void Function(FakeBackend backend)? tweak,
}) async {
  final backend = fullBackend();
  tweak?.call(backend);
  final home = HomeScreen(scrollController: ScrollController());
  final Widget screen =
      reduceMotion
          ? Builder(
            builder:
                (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: home,
                ),
          )
          : home;
  await pumpWithBackend(tester, screen, backend);
  await tester.pump();
  await tester.tap(find.byIcon(CupertinoIcons.chevron_up));
  await settle(tester);
  return backend;
}

Finder _rich(String text) => find.textContaining(text, findRichText: true);

void main() {
  setUpAll(disableFontFetching);

  testWidgets('Fil : publications de l\'API, onglets, Actualités marquées en exemple', (
    tester,
  ) async {
    final backend = await _pumpFeed(tester);

    expect(
      backend.calls('GET', '/social/posts/feed/').first.url.queryParameters['page_size'],
      '20',
    );
    for (final tab in ['Découvrir', 'Abonnements', 'Actualités', 'Classement']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Camille Roux'), findsWidgets);
    expect(_rich('Entrée partielle sur'), findsOneWidget);
    expect(find.byTooltip('Créer'), findsOneWidget);

    await tester.ensureVisible(find.text('Actualités'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actualités'));
    await tester.pumpAndSettle();
    expect(find.textContaining('pas encore relié au réseau'), findsOneWidget);
    expect(_rich('Entrée partielle sur'), findsNothing);
  });

  testWidgets('Défilement infini : la page suivante suit le curseur', (tester) async {
    final backend = await _pumpFeed(tester);

    await tester.drag(find.byType(NestedScrollView), const Offset(0, -3000));
    await settle(tester);
    expect(backend.calls('GET', '/social/posts/feed/').last.url.queryParameters['cursor'], 'c2');
    expect(find.textContaining('Repartagé par Mouhsine Golden'), findsOneWidget);
  });

  testWidgets('J\'aime : mise à jour immédiate puis confirmée par l\'API', (tester) async {
    final backend = await _pumpFeed(tester);

    expect(find.text('287'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.hand_thumbsup).first);
    await tester.pumpAndSettle();
    expect(find.text('288'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.hand_thumbsup_fill), findsOneWidget);
    expect(backend.calls('POST', '/social/posts/101/like/'), hasLength(1));
  });

  testWidgets('J\'aime refusé : retour en arrière et message', (tester) async {
    await _pumpFeed(
      tester,
      tweak:
          (b) => b.on('POST', '/social/posts/101/like/', {
            'detail': 'Interaction not allowed with this user.',
          }, status: 403),
    );

    await tester.tap(find.byIcon(CupertinoIcons.hand_thumbsup).first);
    await tester.pumpAndSettle();
    expect(find.text('287'), findsOneWidget);
    expect(find.text('Action impossible avec ce membre.'), findsOneWidget);
  });

  testWidgets('Publier envoie le texte et l\'ajoute en tête du fil', (tester) async {
    final backend = await _pumpFeed(tester);

    await tester.tap(find.byTooltip('Créer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publication'));
    await tester.pumpAndSettle();
    expect(find.text('Rédiger'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Premier test du fil branché');
    await tester.pump();
    await tester.tap(find.text('Publier'));
    await tester.pumpAndSettle();

    expect(find.text('Rédiger'), findsNothing);
    final sent = backend.calls('POST', '/social/posts/').single;
    expect(sent.body, contains('Premier test du fil branché'));
    expect(_rich('Premier test du fil branché'), findsOneWidget);
  });

  testWidgets('Feuille Créer : Graphique et Sondage marqués « Bientôt »', (tester) async {
    await _pumpFeed(tester);

    await tester.tap(find.byTooltip('Créer'));
    await tester.pumpAndSettle();
    expect(find.text('Mon profil'), findsOneWidget);
    expect(find.text('Graphique · Bientôt'), findsOneWidget);
    await tester.tap(find.text('Sondage · Bientôt'));
    await tester.pumpAndSettle();
    expect(find.text('Rédiger'), findsNothing);
  });

  testWidgets('Profil créateur : chargé depuis l\'API, Suivre appelle le serveur', (tester) async {
    final backend = await _pumpFeed(tester);

    await tester.tap(find.text('Camille Roux').first);
    await settle(tester);
    expect(backend.calls('GET', '/social/users/21/profile/'), isNotEmpty);
    expect(find.text('Publications'), findsWidgets);

    await tester.tap(find.text('Suivre').first);
    await settle(tester);
    expect(find.text('Suivi'), findsWidgets);
    expect(backend.calls('POST', '/social/users/21/follow/'), hasLength(1));
  });

  testWidgets('Détail : réponses de l\'API, puis répondre', (tester) async {
    final backend = await _pumpFeed(tester);

    await tester.tap(_rich('Entrée partielle sur'));
    await settle(tester);
    expect(backend.calls('POST', '/social/posts/101/impression/'), isNotEmpty);
    await tester.dragUntilVisible(
      find.text('Réponses 4'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(_rich('Plutôt 170 pour garder de la marge.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Merci pour le niveau du stop.');
    await tester.pump();
    await tester.tap(find.text('Répondre').first);
    await settle(tester);
    expect(backend.calls('POST', '/social/posts/101/comment/'), hasLength(1));
    expect(find.text('Réponses 5'), findsOneWidget);
    expect(_rich('Merci pour le niveau du stop.'), findsOneWidget);
  });

  testWidgets('Menu ⋯ : masquer retire la publication', (tester) async {
    final backend = await _pumpFeed(tester);

    expect(_rich('Les réserves de'), findsOneWidget);
    await tester.tap(find.byTooltip('Plus d\'options').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masquer cette publication'));
    await settle(tester);
    expect(backend.calls('POST', '/social/posts/102/hide/'), hasLength(1));
    expect(_rich('Les réserves de'), findsNothing);
  });

  testWidgets('Erreur de chargement : message et nouvel essai', (tester) async {
    await _pumpFeed(
      tester,
      tweak: (b) => b.on('GET', '/social/posts/feed/', {'detail': 'Erreur interne.'}, status: 500),
    );
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('Mouvement réduit : le compteur change sans transition', (tester) async {
    await _pumpFeed(tester, reduceMotion: true);

    await tester.tap(find.byIcon(CupertinoIcons.hand_thumbsup).first);
    await tester.pump();
    expect(find.text('288'), findsOneWidget);
    expect(find.text('287'), findsNothing);
  });

  testWidgets('Avec animations, l\'ancien compteur sort en glissant', (tester) async {
    await _pumpFeed(tester);

    await tester.tap(find.byIcon(CupertinoIcons.hand_thumbsup).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('287'), findsOneWidget);
    expect(find.text('288'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('287'), findsNothing);
  });

  test('Notifications : messages du backend traduits', () {
    expect(notificationText('lea liked your post.'), 'lea aime votre publication.');
    expect(notificationText('ana started following you.'), 'ana vous suit.');
    expect(notificationText('Maintenance ce soir.'), 'Maintenance ce soir.');
  });
}
