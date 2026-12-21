import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/features/feed/feed_navigation.dart';
import 'package:goldenapp/features/feed/post_image_picker.dart';
import 'package:goldenapp/features/feed/widgets/post_images.dart';
import 'package:http/http.dart' as http;

import '../fake_backend.dart';
import '../helpers.dart';

/// PNG de 1×1 pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

PickedImage _image(String name, [Uint8List? bytes]) =>
    PickedImage(bytes: bytes ?? _png, name: name);

/// Sélecteur de photos injecté : rend les lots prévus, dans l'ordre.
class _FakePicker implements PostImagePicker {
  _FakePicker(this.batches, {this.photo});

  final List<List<PickedImage>> batches;
  final PickedImage? photo;
  final limits = <int>[];

  @override
  bool get hasCamera => photo != null;

  @override
  Future<List<PickedImage>> pickFromGallery({required int limit}) async {
    limits.add(limit);
    return batches.removeAt(0);
  }

  @override
  Future<PickedImage?> takePhoto() async => photo;
}

/// Semantics portant exactement [label].
Finder _labelled(String label) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label);

Future<void> _pumpImages(WidgetTester tester, int count) async {
  await pumpApp(
    tester,
    Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topLeft,
          child: PostImages(urls: [for (var i = 1; i <= count; i++) 'http://test/media/$i.jpg']),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<Rect> _tiles(WidgetTester tester) => [
  for (final e in find.byType(Hero).evaluate()) tester.getRect(find.byWidget(e.widget)),
];

/// Écran hôte qui ouvre la rédaction ; renvoie le faux backend.
Future<FakeBackend> _pumpCompose(
  WidgetTester tester,
  PostImagePicker picker, {
  void Function(FakeBackend backend)? storage,
}) async {
  final backend = fullBackend();
  (storage ?? addStorageRoutes)(backend);
  await pumpWithBackend(
    tester,
    Scaffold(
      body: Builder(
        builder:
            (context) => Center(
              child: TextButton(
                onPressed: () => openCompose(context),
                child: const Text('Ouvrir la rédaction'),
              ),
            ),
      ),
    ),
    backend,
    overrides: [postImagePickerProvider.overrideWithValue(picker)],
  );
  await tester.tap(find.text('Ouvrir la rédaction'));
  await tester.pumpAndSettle();
  return backend;
}

Future<void> _addFromGallery(WidgetTester tester, int alreadyAttached) async {
  await tester.tap(find.byTooltip('Ajouter des images ($alreadyAttached sur 4)'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(disableFontFetching);

  group('Grille du fil', () {
    testWidgets('1 image : pleine largeur, puis repli discret si elle ne charge pas', (
      tester,
    ) async {
      await _pumpImages(tester, 1);
      final tiles = _tiles(tester);
      expect(tiles, hasLength(1));
      expect(tiles.single.width, closeTo(1080 / 2.75 - 32, 0.5));
      expect(tiles.single.height, lessThanOrEqualTo(420));
      expect(_labelled('Image de la publication'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.photo), findsOneWidget);
    });

    testWidgets('2 images : côte à côte, même taille', (tester) async {
      await _pumpImages(tester, 2);
      final t = _tiles(tester);
      expect(t, hasLength(2));
      expect(t[0].top, t[1].top);
      expect(t[0].size, t[1].size);
      expect(t[1].left, greaterThan(t[0].right));
      expect(_labelled('Image 2 sur 2'), findsOneWidget);
    });

    testWidgets('3 images : une grande à gauche, deux petites empilées', (tester) async {
      await _pumpImages(tester, 3);
      final t = _tiles(tester);
      expect(t, hasLength(3));
      expect(t[0].height, greaterThan(t[1].height));
      expect(t[0].width, greaterThan(t[1].width));
      expect(t[1].left, t[2].left);
      expect(t[2].top, greaterThan(t[1].bottom));
    });

    testWidgets('4 images : grille 2×2', (tester) async {
      await _pumpImages(tester, 4);
      final t = _tiles(tester);
      expect(t, hasLength(4));
      expect(t[0].top, t[1].top);
      expect(t[2].top, t[3].top);
      expect(t[0].left, t[2].left);
      expect(t[2].top, greaterThan(t[0].bottom));
      for (final r in t) {
        expect(r.size, t.first.size);
      }
    });
  });

  group('Visionneuse', () {
    testWidgets('ouverte sur l\'image touchée, balayage, « 2/3 », croix', (tester) async {
      await _pumpImages(tester, 3);
      await tester.tap(_labelled('Image 2 sur 3'));
      await tester.pumpAndSettle();
      expect(find.text('2/3'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('3/3'), findsOneWidget);

      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
      expect(find.text('3/3'), findsNothing);
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('zoom au double toucher : le balayage ne change plus d\'image', (tester) async {
      await _pumpImages(tester, 2);
      await tester.tap(_labelled('Image 1 sur 2'));
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byType(PageView));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
      expect(viewer.transformationController!.value.getMaxScaleOnAxis(), greaterThan(1));

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('balayage vers le bas : fermeture', (tester) async {
      await _pumpImages(tester, 2);
      await tester.tap(_labelled('Image 1 sur 2'));
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(0, 300), 1200);
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('balayage court vers le bas : l\'image revient en place', (tester) async {
      await _pumpImages(tester, 2);
      await tester.tap(_labelled('Image 1 sur 2'));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(PageView), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
    });
  });

  group('Rédaction avec images', () {
    testWidgets('galerie : vignettes, croix de retrait, 4 au maximum', (tester) async {
      final picker = _FakePicker([
        [_image('a.png'), _image('b.png'), _image('c.png')],
        [_image('d.png'), _image('e.png')],
      ]);
      await _pumpCompose(tester, picker);

      await _addFromGallery(tester, 0);
      expect(picker.limits, [4]);
      for (var i = 1; i <= 3; i++) {
        expect(_labelled('Image $i sur 3'), findsOneWidget);
      }

      await tester.tap(find.byTooltip('Retirer l\'image 2'));
      await tester.pumpAndSettle();
      expect(_labelled('Image 3 sur 3'), findsNothing);
      expect(_labelled('Image 2 sur 2'), findsOneWidget);

      await _addFromGallery(tester, 2);
      expect(picker.limits.last, 2);
      expect(_labelled('Image 4 sur 4'), findsOneWidget);
      final add = tester.widget<IconButton>(
        find.ancestor(of: find.byTooltip('4 images au maximum'), matching: find.byType(IconButton)),
      );
      expect(add.onPressed, isNull);
    });

    testWidgets('format et poids contrôlés avant l\'envoi', (tester) async {
      final heavy = Uint8List(600 * 1024)..setAll(0, [0xFF, 0xD8, 0xFF]);
      final gif = Uint8List.fromList(utf8.encode('GIF89a......'));
      await _pumpCompose(
        tester,
        _FakePicker([
          [_image('lourde.jpg', heavy)],
          [_image('anim.gif', gif), _image('ok.png')],
        ]),
      );

      await _addFromGallery(tester, 0);
      expect(
        find.text('« lourde.jpg » pèse 600 Ko : 500 Ko au maximum par image.'),
        findsOneWidget,
      );
      expect(_labelled('Image 1 sur 1'), findsNothing);
      // Le message couvre la barre d'outils le temps de son affichage.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await _addFromGallery(tester, 0);
      expect(
        find.textContaining('« anim.gif » n\'est pas au format JPEG, PNG ou WebP'),
        findsOneWidget,
      );
      expect(_labelled('Image 1 sur 1'), findsOneWidget);
    });

    testWidgets('mobile : appareil photo proposé à côté de la galerie', (tester) async {
      await _pumpCompose(tester, _FakePicker(const [], photo: _image('photo.jpg')));

      await _addFromGallery(tester, 0);
      expect(find.text('Choisir dans la galerie'), findsOneWidget);
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      expect(_labelled('Image 1 sur 1'), findsOneWidget);
    });

    testWidgets('envoi : progression par image, puis publication avec image_keys', (tester) async {
      final gate = Completer<void>();
      final backend = await _pumpCompose(
        tester,
        _FakePicker([
          [_image('a.png'), _image('b.png')],
        ]),
        storage:
            (b) => addStorageRoutes(
              b,
              put: (_) async {
                await gate.future;
                return http.Response('', 200);
              },
            ),
      );
      await _addFromGallery(tester, 0);

      // Images seules, sans texte : permis par le backend.
      await tester.tap(find.text('Publier'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Envoi de l\'image 1 sur 2…'), findsOneWidget);
      expect(_labelled('Image 1 sur 2, envoi en cours'), findsOneWidget);
      expect(_labelled('Image 2 sur 2, en attente d\'envoi'), findsOneWidget);
      expect(find.byTooltip('Retirer l\'image 1'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Rédiger'), findsNothing);
      expect(backend.calls('POST', '/storage/uploads/presign/'), hasLength(2));
      final presign =
          jsonDecode(backend.calls('POST', '/storage/uploads/presign/').first.body) as Map;
      expect(presign['content_type'], 'image/png');
      expect(presign['size'], _png.length);
      expect(backend.calls('PUT', '/uploads/1').single.bodyBytes, _png);
      expect(backend.calls('POST', '/storage/uploads/complete/'), hasLength(2));
      final post = jsonDecode(backend.calls('POST', '/social/posts/').single.body) as Map;
      expect(post['content'], '');
      expect(post['image_keys'], ['social/posts/7/img1.png', 'social/posts/7/img2.png']);
    });

    testWidgets('serveur sans stockage (503) : message clair, texte gardé, retrait des images', (
      tester,
    ) async {
      final backend = await _pumpCompose(
        tester,
        _FakePicker([
          [_image('a.png')],
        ]),
        storage: (b) => addStorageRoutes(b, available: false),
      );
      await tester.enterText(find.byType(TextField), 'Analyse \$BTC');
      await _addFromGallery(tester, 0);

      await tester.tap(find.text('Publier'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('L\'envoi d\'images n\'est pas encore disponible sur ce serveur'),
        findsOneWidget,
      );
      expect(find.text('Analyse \$BTC'), findsOneWidget);
      // Aucune image n'est en cause : pas de marque d'échec sur la vignette.
      expect(_labelled('Image 1 sur 1'), findsOneWidget);
      expect(backend.calls('POST', '/social/posts/'), isEmpty);

      await tester.tap(find.text('Retirer les images'));
      await tester.pumpAndSettle();
      expect(_labelled('Image 1 sur 1'), findsNothing);
      await tester.tap(find.text('Publier'));
      await tester.pumpAndSettle();
      final post = jsonDecode(backend.calls('POST', '/social/posts/').single.body) as Map;
      expect(post, {'content': 'Analyse \$BTC'});
    });

    testWidgets('échec d\'envoi : « Réessayer » ne renvoie que l\'image manquante', (tester) async {
      var failing = true;
      final backend = await _pumpCompose(
        tester,
        _FakePicker([
          [_image('a.png'), _image('b.png')],
        ]),
        storage:
            (b) => addStorageRoutes(
              b,
              put: (r) => http.Response('', failing && r.url.path.endsWith('/2') ? 500 : 200),
            ),
      );
      await tester.enterText(find.byType(TextField), 'Deux graphiques');
      await _addFromGallery(tester, 0);

      await tester.tap(find.text('Publier'));
      await tester.pumpAndSettle();
      expect(find.textContaining('L\'image 2 n\'a pas été envoyée.'), findsOneWidget);
      expect(_labelled('Image 1 sur 2, envoyée'), findsOneWidget);
      expect(_labelled('Image 2 sur 2, échec de l\'envoi'), findsOneWidget);
      expect(find.text('Deux graphiques'), findsOneWidget);

      failing = false;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Rédiger'), findsNothing);
      expect(backend.calls('POST', '/storage/uploads/presign/'), hasLength(3));
      final post = jsonDecode(backend.calls('POST', '/social/posts/').single.body) as Map;
      expect(post['image_keys'], ['social/posts/7/img1.png', 'social/posts/7/img3.png']);
    });
  });
}
