import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/core/api/api_client.dart';
import 'package:goldenapp/core/api/api_exception.dart';
import 'package:goldenapp/core/api/token_storage.dart';
import 'package:goldenapp/core/models/social.dart';
import 'package:goldenapp/core/services/sha256.dart';
import 'package:goldenapp/core/services/social_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> _post(int id, {String content = 'Bonjour', Map<String, dynamic>? repostOf}) =>
    {
      'id': id,
      'author': {'id': 3, 'username': 'ana', 'first_name': 'Ana', 'last_name': 'Lima'},
      'content': content,
      'repost_of': repostOf?['id'],
      'repost_of_post': repostOf,
      'images': [
        {'id': 1, 'image': 'http://test/media/a.png'},
      ],
      'created_at': '2026-11-30T09:00:00Z',
      'likes_count': 4,
      'comments_count': 2,
      'is_liked': true,
    };

SocialService _service(
  Future<http.Response> Function(http.Request) handler, {
  http.Client? upload,
}) => SocialService(
  ApiClient(
    baseUrl: 'http://test/api',
    tokenStorage: MemoryTokenStorage(access: 'A', refresh: 'R'),
    httpClient: MockClient(handler),
  ),
  uploadClient: upload,
);

void main() {
  test('sha256Hex : vecteurs de la norme', () {
    expect(
      sha256Hex(Uint8List(0)),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      sha256Hex(Uint8List.fromList(utf8.encode('abc'))),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('feed : curseur opaque, auteur, images, J\'aime', () async {
    final api = _service((req) async {
      expect(req.url.path, '/api/social/posts/feed/');
      expect(req.url.queryParameters, {'cursor': 'abc', 'page_size': '20'});
      expect(req.headers['Authorization'], 'Bearer A');
      return _json({
        'next': 'def',
        'results': [_post(1)],
      });
    });
    final page = await api.feed(cursor: 'abc');
    expect(page.next, 'def');
    final post = page.items.single;
    expect(post.author.displayName, 'Ana Lima');
    expect(post.images, ['http://test/media/a.png']);
    expect(post.isLiked, isTrue);
    expect(post.likesCount, 4);
  });

  test('following : page suivante déduite de `next`', () async {
    final api = _service(
      (req) async => _json({
        'count': 30,
        'next': 'http://test/api/social/posts/following/?page=3',
        'results': [_post(2)],
      }),
    );
    final page = await api.following(page: 2);
    expect(page.next, '3');
  });

  test('repartage simple reconnu ; commentaire avec parent ; désabonnement en DELETE', () async {
    final calls = <String>[];
    final api = _service((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      if (req.url.path.endsWith('/comment/')) {
        return _json({
          'id': 9,
          'post': 1,
          'author': {'id': 3, 'username': 'ana'},
          'parent': 5,
          'content': 'Oui',
          'replies_count': 0,
        }, 201);
      }
      if (req.url.path.endsWith('/1/')) {
        return _json(_post(10, content: '', repostOf: _post(1)));
      }
      return _json({'status': 'ok'});
    });
    expect((await api.post(1)).isSimpleRepost, isTrue);
    final comment = await api.comment(1, 'Oui', parentId: 5);
    expect(comment.parentId, 5);
    await api.unfollow(4);
    expect(calls[1], contains('"parent":5'));
    expect(calls.last, startsWith('DELETE /api/social/users/4/follow/'));
  });

  test('signalement : motif envoyé tel que le backend l\'attend', () async {
    late Map<String, dynamic> body;
    final api = _service((req) async {
      body = jsonDecode(req.body) as Map<String, dynamic>;
      return _json({'status': 'reported'}, 201);
    });
    await api.reportPost(1, ReportReason.misinformation);
    expect(body, {'reason': 'misinformation'});
  });

  test('image : sans stockage objet (503), erreur explicite', () async {
    final api = _service(
      (req) async => _json({'detail': 'Object storage is not configured.'}, 503),
    );
    expect(
      () => api.uploadImage(Uint8List.fromList([1, 2, 3]), 'image/png'),
      throwsA(isA<ImageUploadUnavailable>()),
    );
  });

  test('image : presign, PUT avec les en-têtes signés, complete', () async {
    final bytes = Uint8List.fromList(utf8.encode('png'));
    final api = _service(
      (req) async {
        if (req.url.path.endsWith('/presign/')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['checksum'], sha256Hex(bytes));
          expect(body['size'], 3);
          return _json({
            'upload_id': 5,
            'key': 'social/posts/7/x.png',
            'method': 'PUT',
            'url': 'https://bucket/x.png',
            'headers': {'Content-Type': 'image/png'},
          });
        }
        expect(jsonDecode(req.body), {'upload_id': 5});
        return _json({'upload_id': 5, 'key': 'social/posts/7/x.png', 'status': 'ready'});
      },
      upload: MockClient((req) async {
        expect(req.method, 'PUT');
        expect(req.headers['Content-Type'], 'image/png');
        expect(req.bodyBytes, bytes);
        expect(req.headers.containsKey('Authorization'), isFalse);
        return http.Response('', 200);
      }),
    );
    expect(await api.uploadImage(bytes, 'image/png'), 'social/posts/7/x.png');
  });

  test('compte suspendu : 403 transmis', () async {
    final api = _service(
      (req) async => _json({'detail': 'Account suspended. You can only submit an appeal.'}, 403),
    );
    expect(
      () => api.like(1),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 403)),
    );
  });

  test('notifications : liste et non lues', () async {
    final api = _service((req) async {
      if (req.url.path.endsWith('/unread-count/')) return _json({'unread_count': 3});
      return _json({
        'count': 1,
        'next': null,
        'results': [
          {
            'id': 1,
            'message': 'ana liked your post.',
            'created_at': '2026-11-30T10:00:00Z',
            'read': false,
          },
        ],
      });
    });
    expect(await api.unreadCount(), 3);
    final page = await api.notifications();
    expect(page.items.single.message, 'ana liked your post.');
    expect(page.hasMore, isFalse);
  });
}
