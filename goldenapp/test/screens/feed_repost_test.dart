import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/features/feed/post_detail_screen.dart';
import 'package:goldenapp/features/feed/post_image_picker.dart';
import 'package:goldenapp/features/feed/widgets/post_images.dart';
import 'package:goldenapp/features/feed/widgets/post_tile.dart';
import 'package:goldenapp/features/feed/widgets/repost_card.dart';
import 'package:goldenapp/features/home/home_screen.dart';

import '../fake_backend.dart';
import '../helpers.dart';

/// PNG de 1×1 pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _OnePhotoPicker implements PostImagePicker {
  @override
  bool get hasCamera => false;

  @override
  Future<List<PickedImage>> pickFromGallery({required int limit}) async => [
    PickedImage(bytes: _png, name: 'avis.png'),
  ];

  @override
  Future<PickedImage?> takePhoto() async => null;
}

/// Vue partielle d'un original, comme `repost_of_post` (ni images ni compteurs).
Map<String, dynamic> _partial(int id, Map<String, dynamic> author, String content) => {
  'id': id,
  'author': author,
  'content': content,
  'created_at': '2026-11-29T08:00:00Z',
  'repost_of': null,
};

const _camilleText = 'Entrée partielle sur \$SOL après le retest des 182 \$. Stop sous 171 \$.';

/// Fil « Découvrir » fait de repartages :
/// - 201 : Léa repartage 101 (Camille) avec un texte ;
/// - 101 : l'original lui-même ;
/// - 204 : Léa repartage 101 sans texte (il doit apparaître quand même) ;
/// - 103 : mon repartage simple de 104 (version complète avec image) ;
/// - 202 : Léa repartage 105, que le serveur ne montre plus (404).
void _repostFeed(FakeBackend b) {
  final camille = _partial(101, camilleAuthor, _camilleText);
  b
    ..on('GET', '/social/posts/feed/', {
      'next': null,
      'previous': null,
      'results': [
        socialPost(201, leaAuthor, 'Je partage cette lecture.', repostOf: camille),
        socialPost(101, camilleAuthor, _camilleText, likes: 287),
        socialPost(204, leaAuthor, '', repostOf: camille),
        socialPost(103, meAuthor, '', repostOf: _partial(104, camilleAuthor, 'Zone validée.')),
        socialPost(
          202,
          leaAuthor,
          '',
          repostOf: _partial(105, camilleAuthor, 'Texte retiré par la modération.'),
        ),
      ],
    })
    ..on('GET', '/social/posts/105/', {'detail': 'No Post matches the given query.'}, status: 404);
}

Future<FakeBackend> _pumpFeed(
  WidgetTester tester, {
  void Function(FakeBackend backend)? tweak,
}) async {
  final backend = fullBackend();
  _repostFeed(backend);
  addStorageRoutes(backend);
  tweak?.call(backend);
  await pumpWithBackend(
    tester,
    HomeScreen(scrollController: ScrollController()),
    backend,
    overrides: [postImagePickerProvider.overrideWithValue(_OnePhotoPicker())],
  );
  await tester.pump();
  await tester.tap(find.byIcon(CupertinoIcons.chevron_up));
  await settle(tester);
  return backend;
}

Finder _rich(String text) => find.textContaining(text, findRichText: true);

Finder _labelled(String label) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label);

/// Tuile du fil contenant [text].
Finder _tile(String text) =>
    find.ancestor(of: _rich(text).first, matching: find.byType(PostTile)).first;

Finder _inTile(String text, Finder matching) =>
    find.descendant(of: _tile(text), matching: matching);

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 20,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(disableFontFetching);

  testWidgets('repartage avec texte : ma publication, puis la carte de l\'original', (
    tester,
  ) async {
    await _pumpFeed(tester);

    final quote = _tile('Je partage cette lecture.');
    expect(find.descendant(of: quote, matching: find.text('Léa Marchand')), findsOneWidget);
    final card = find.descendant(of: quote, matching: find.byType(RepostCard));
    expect(find.descendant(of: card, matching: find.text('Camille Roux')), findsOneWidget);
    expect(find.descendant(of: card, matching: _rich('Entrée partielle sur')), findsOneWidget);
  });

  testWidgets('repartage simple : « Nom a repartagé », visible même si l\'original est là', (
    tester,
  ) async {
    await _pumpFeed(tester);

    await _scrollTo(tester, _rich('Léa Marchand a repartagé'));
    final simple = _tile('Léa Marchand a repartagé');
    expect(find.descendant(of: simple, matching: find.byType(RepostCard)), findsOneWidget);
    // L'original 101 reste aussi dans le fil, en publication à part.
    expect(find.byType(PostTile), findsAtLeastNWidgets(3));
  });

  testWidgets('original complet chargé une seule fois : ses images apparaissent', (tester) async {
    final backend = await _pumpFeed(tester);

    await _scrollTo(tester, _rich('Mouhsine Golden a repartagé'));
    final card = _inTile('Mouhsine Golden a repartagé', find.byType(RepostCard));
    expect(find.descendant(of: card, matching: find.byType(PostImages)), findsOneWidget);
    expect(find.descendant(of: card, matching: _rich('Zone de support validée')), findsOneWidget);

    await tester.drag(find.byType(Scrollable).last, const Offset(0, 200));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(backend.calls('GET', '/social/posts/104/'), hasLength(1));
  });

  testWidgets('original retiré : « Cette publication n\'est plus disponible »', (tester) async {
    await _pumpFeed(tester);

    await _scrollTo(tester, find.text('Cette publication n\'est plus disponible.'));
    expect(_rich('Texte retiré par la modération.'), findsNothing);
    // Plus rien à repartager : le bouton est inactif.
    final repost = tester.widget<Semantics>(
      _inTile('Cette publication n\'est plus disponible.', _labelled('Repartager')),
    );
    expect(repost.properties.button, isFalse);
  });

  testWidgets('feuille 🔁 : « Repartager » tout de suite, en tête du fil', (tester) async {
    var reposted = false;
    final backend = await _pumpFeed(
      tester,
      tweak:
          (b) =>
              b
                ..handle('POST', '/social/posts/101/repost/', (_) {
                  reposted = true;
                  return jsonResponse(
                    socialPost(
                      300,
                      meAuthor,
                      '',
                      repostOf: _partial(101, camilleAuthor, _camilleText),
                    ),
                    201,
                  );
                })
                ..handle(
                  'GET',
                  '/social/posts/101/',
                  (_) => jsonResponse({
                    ...socialPost(101, camilleAuthor, _camilleText, likes: 287),
                    'reposts_count': reposted ? 1 : 0,
                    'is_reposted': reposted,
                  }),
                ),
    );

    final original = find.ancestor(of: find.text('287'), matching: find.byType(PostTile));
    await tester.tap(find.descendant(of: original, matching: _labelled('Repartager')));
    await tester.pumpAndSettle();
    expect(find.text('Repartager avec un texte'), findsOneWidget);
    await tester.tap(find.text('Tout de suite, sans texte.'));
    await tester.pumpAndSettle();

    expect(backend.calls('POST', '/social/posts/101/repost/').single.body, '{"content":""}');
    expect(
      find.descendant(of: original, matching: _labelled('Repartagé, options de repartage')),
      findsOneWidget,
    );
    expect(_rich('Mouhsine Golden a repartagé'), findsWidgets);
  });

  testWidgets('repartage refusé : retour en arrière et message', (tester) async {
    await _pumpFeed(
      tester,
      tweak:
          (b) => b.on('POST', '/social/posts/101/repost/', {
            'detail': 'Interaction not allowed with this user.',
          }, status: 403),
    );

    final original = find.ancestor(of: find.text('287'), matching: find.byType(PostTile));
    await tester.tap(find.descendant(of: original, matching: _labelled('Repartager')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repartager').last);
    await tester.pumpAndSettle();

    expect(find.text('Action impossible avec ce membre.'), findsOneWidget);
    expect(find.descendant(of: original, matching: _labelled('Repartager')), findsOneWidget);
  });

  testWidgets('annuler mon repartage : il disparaît du fil', (tester) async {
    final backend = await _pumpFeed(
      tester,
      tweak:
          (b) =>
              b
                ..on(
                  'POST',
                  '/social/posts/104/repost/',
                  socialPost(103, meAuthor, '', repostOf: _partial(104, camilleAuthor, 'Zone.')),
                )
                ..on('DELETE', '/social/posts/103/', null, status: 204),
    );

    await _scrollTo(tester, _rich('Mouhsine Golden a repartagé'));
    await tester.tap(
      _inTile('Mouhsine Golden a repartagé', _labelled('Repartagé, options de repartage')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler le repartage'));
    await tester.pumpAndSettle();

    expect(backend.calls('DELETE', '/social/posts/103/'), hasLength(1));
    expect(_rich('Mouhsine Golden a repartagé'), findsNothing);
  });

  testWidgets('repartager avec un texte : la carte en aperçu, puis la route repost/', (
    tester,
  ) async {
    final backend = await _pumpFeed(
      tester,
      tweak:
          (b) => b.handle('POST', '/social/posts/101/repost/', (r) {
            final body = jsonDecode(r.body) as Map<String, dynamic>;
            return jsonResponse(
              socialPost(
                301,
                meAuthor,
                body['content'] as String,
                repostOf: _partial(101, camilleAuthor, _camilleText),
              ),
              201,
            );
          }),
    );

    final original = find.ancestor(of: find.text('287'), matching: find.byType(PostTile));
    await tester.tap(find.descendant(of: original, matching: _labelled('Repartager')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repartager avec un texte'));
    await tester.pumpAndSettle();

    expect(find.text('Repartager'), findsOneWidget); // titre de la rédaction
    final preview = find.byType(RepostCard);
    expect(find.descendant(of: preview, matching: _rich('Entrée partielle sur')), findsOneWidget);
    // Sans texte ni image, rien à publier : ce serait un repartage simple.
    final publish = find.text('Publier');
    await tester.tap(publish);
    await tester.pump();
    expect(backend.calls('POST', '/social/posts/101/repost/'), isEmpty);

    await tester.enterText(find.byType(TextField), 'Je retiens le stop sous 171.');
    await tester.pump();
    await tester.tap(publish);
    await tester.pumpAndSettle();

    final sent = jsonDecode(backend.calls('POST', '/social/posts/101/repost/').single.body);
    expect(sent, {'content': 'Je retiens le stop sous 171.'});
    expect(_rich('Je retiens le stop sous 171.'), findsOneWidget);
  });

  testWidgets('repartager avec texte et image : POST posts/ avec repost_of', (tester) async {
    final backend = await _pumpFeed(tester);

    final original = find.ancestor(of: find.text('287'), matching: find.byType(PostTile));
    await tester.tap(find.descendant(of: original, matching: _labelled('Repartager')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repartager avec un texte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mon graphique en réponse.');
    await tester.tap(find.byTooltip('Ajouter des images (0 sur 4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publier'));
    await tester.pumpAndSettle();

    final sent = jsonDecode(backend.calls('POST', '/social/posts/').single.body) as Map;
    expect(sent['repost_of'], 101);
    expect(sent['content'], 'Mon graphique en réponse.');
    expect(sent['image_keys'], hasLength(1));
  });

  testWidgets('appui sur la carte : ouvre le détail de l\'original', (tester) async {
    await _pumpFeed(tester);

    final card = _inTile('Je partage cette lecture.', find.byType(RepostCard));
    await tester.tap(find.descendant(of: card, matching: _rich('Entrée partielle sur')));
    await tester.pumpAndSettle();

    final detail = tester.widget<PostDetailScreen>(find.byType(PostDetailScreen));
    expect(detail.postId, '101');
  });
}
