import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/json_utils.dart';
import '../models/social.dart';
import 'sha256.dart';

/// Réseau social : `/social/...` (fil, publications, commentaires, relations),
/// `/storage/uploads/...` (images) et `/notifications/`.
class SocialService {
  SocialService(this._api, {http.Client? uploadClient}) : _upload = uploadClient ?? http.Client();

  final ApiClient _api;

  /// Client nu pour le PUT vers l'URL présignée (hors API, sans jeton).
  final http.Client _upload;

  // --- Fils -----------------------------------------------------------------

  /// Fil « Pour vous » : rangs précalculés, curseur opaque dans `next`.
  Future<SocialPage<SocialPost>> feed({String? cursor, int pageSize = 20}) async {
    final data = toMap(
      await _api.get('/social/posts/feed/', query: {'cursor': cursor, 'page_size': pageSize}),
    );
    return SocialPage(items: toList(data, SocialPost.fromJson), next: toStrOrNull(data['next']));
  }

  /// Abonnements, chronologique, paginé par numéro de page.
  Future<SocialPage<SocialPost>> following({int page = 1, int pageSize = 20}) =>
      _numbered('/social/posts/following/', page, {'page_size': pageSize}, SocialPost.fromJson);

  /// Publications d'un auteur ([authorId]) ou les miennes ([mine]).
  Future<SocialPage<SocialPost>> posts({int? authorId, bool mine = false, int page = 1}) =>
      _numbered('/social/posts/', page, {
        'author': authorId,
        if (mine) 'mine': 1,
      }, SocialPost.fromJson);

  Future<SocialPost> post(int id) async =>
      SocialPost.fromJson(toMap(await _api.get('/social/posts/$id/')));

  /// Nouvelle publication ; avec [repostOf], elle cite cette publication
  /// (le serializer accepte alors aussi des images).
  Future<SocialPost> createPost({
    required String content,
    List<String> imageKeys = const [],
    int? repostOf,
  }) async => SocialPost.fromJson(
    toMap(
      await _api.post(
        '/social/posts/',
        body: {
          'content': content,
          if (imageKeys.isNotEmpty) 'image_keys': imageKeys,
          if (repostOf != null) 'repost_of': repostOf,
        },
      ),
    ),
  );

  Future<void> deletePost(int id) => _api.delete('/social/posts/$id/');

  // --- Interactions (chaque appel renvoie la publication à jour) ------------

  Future<SocialPost> like(int id) => _postAction(id, 'like');
  Future<SocialPost> unlike(int id) => _postAction(id, 'unlike');
  Future<SocialPost> bookmark(int id) => _postAction(id, 'bookmark');
  Future<SocialPost> unbookmark(int id) => _postAction(id, 'unbookmark');

  /// Repartage simple (contenu vide) ou citation.
  Future<SocialPost> repost(int id, {String content = ''}) async => SocialPost.fromJson(
    toMap(await _api.post('/social/posts/$id/repost/', body: {'content': content})),
  );

  Future<void> hide(int id) => _api.post('/social/posts/$id/hide/');
  Future<void> notInterested(int id) => _api.post('/social/posts/$id/not-interested/');

  Future<void> reportPost(int id, ReportReason reason, {String details = ''}) => _api.post(
    '/social/posts/$id/report/',
    body: {'reason': reason.value, if (details.isNotEmpty) 'details': details},
  );

  /// Signal discret d'affichage ou de clic (classement du fil).
  Future<void> impression(int id, {int dwellMs = 0, bool clicked = false}) => _api.post(
    '/social/posts/$id/impression/',
    body: {if (dwellMs > 0) 'dwell_ms': dwellMs.clamp(0, 600000), if (clicked) 'clicked': true},
  );

  Future<SocialPost> _postAction(int id, String action) async =>
      SocialPost.fromJson(toMap(await _api.post('/social/posts/$id/$action/')));

  // --- Commentaires ---------------------------------------------------------

  /// Commentaires de premier niveau, ou réponses à [parentId].
  Future<SocialPage<SocialComment>> comments(int postId, {int? parentId, int page = 1}) =>
      _numbered('/social/posts/$postId/comments/', page, {
        'parent': parentId,
      }, SocialComment.fromJson);

  Future<SocialComment> comment(int postId, String content, {int? parentId}) async =>
      SocialComment.fromJson(
        toMap(
          await _api.post(
            '/social/posts/$postId/comment/',
            body: {'content': content, if (parentId != null) 'parent': parentId},
          ),
        ),
      );

  // --- Personnes ------------------------------------------------------------

  Future<SocialProfile> profile(int userId) async =>
      SocialProfile.fromJson(toMap(await _api.get('/social/users/$userId/profile/')));

  Future<void> follow(int userId) => _api.post('/social/users/$userId/follow/');
  Future<void> unfollow(int userId) => _api.delete('/social/users/$userId/follow/');
  Future<void> block(int userId) => _api.post('/social/users/$userId/block/');
  Future<void> mute(int userId) => _api.post('/social/users/$userId/mute/');

  Future<void> reportUser(int userId, ReportReason reason) =>
      _api.post('/social/users/$userId/report/', body: {'reason': reason.value});

  // --- Notifications --------------------------------------------------------

  Future<SocialPage<AppNotification>> notifications({int page = 1}) =>
      _numbered('/notifications/', page, const {}, AppNotification.fromJson);

  Future<int> unreadCount() async =>
      toInt(toMap(await _api.get('/notifications/unread-count/'))['unread_count']);

  Future<void> markRead(int id) => _api.post('/notifications/$id/read/');
  Future<void> markAllRead() => _api.post('/notifications/read-all/');

  // --- Images ---------------------------------------------------------------

  /// Envoi présigné d'une image : presign → PUT → complete ; renvoie la clé à
  /// passer dans `image_keys`. Sans stockage objet (`USE_S3=False`), le
  /// backend répond 503 : [ImageUploadUnavailable].
  Future<String> uploadImage(Uint8List bytes, String contentType) async {
    final UploadTicket ticket;
    try {
      ticket = UploadTicket.fromJson(
        toMap(
          await _api.post(
            '/storage/uploads/presign/',
            body: {'content_type': contentType, 'size': bytes.length, 'checksum': sha256Hex(bytes)},
          ),
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 503) throw ImageUploadUnavailable();
      rethrow;
    }
    final request =
        http.Request(ticket.method, Uri.parse(ticket.url))
          ..headers.addAll(ticket.headers)
          ..bodyBytes = bytes;
    final http.StreamedResponse response;
    try {
      response = await _upload.send(request);
    } catch (e) {
      throw ApiException.network(e);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'L\'envoi de l\'image a échoué. Réessayez.',
      );
    }
    final done = toMap(
      await _api.post('/storage/uploads/complete/', body: {'upload_id': ticket.uploadId}),
    );
    return toStr(done['key'], ticket.key);
  }

  Future<SocialPage<T>> _numbered<T>(
    String path,
    int page,
    Map<String, dynamic> query,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final data = await _api.get(path, query: {...query, 'page': page});
    final next = data is Map && data['next'] != null ? '${page + 1}' : null;
    return SocialPage(items: toList(data, fromJson), next: next);
  }
}

/// Le serveur n'a pas de stockage objet : l'envoi d'images est indisponible.
class ImageUploadUnavailable implements Exception {
  @override
  String toString() =>
      'L\'envoi d\'images n\'est pas encore disponible sur ce serveur. Publiez sans image.';
}
