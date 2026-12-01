// Modèles du réseau social (`/api/social/...`, `/api/notifications/`).
// Lecture tolérante : un champ absent ou mal typé prend une valeur neutre.
import 'json_utils.dart';

/// Auteur d'une publication ou d'un commentaire (SocialAuthorSerializer).
class SocialAuthor {
  const SocialAuthor({
    required this.id,
    required this.username,
    this.firstName = '',
    this.lastName = '',
    this.followersCount = 0,
    this.followingCount = 0,
    this.isFollowed = false,
  });

  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final int followersCount;
  final int followingCount;
  final bool isFollowed;

  /// Prénom Nom, sinon le nom d'utilisateur.
  String get displayName {
    final full = '$firstName $lastName'.trim();
    return full.isEmpty ? username : full;
  }

  factory SocialAuthor.fromJson(Map<String, dynamic> json) => SocialAuthor(
    id: toInt(json['id']),
    username: toStr(json['username']),
    firstName: toStr(json['first_name']),
    lastName: toStr(json['last_name']),
    followersCount: toInt(json['followers_count']),
    followingCount: toInt(json['following_count']),
    isFollowed: toBool(json['is_followed']),
  );
}

/// Publication (PostSerializer). `repostOfPost` est la publication citée ou
/// repartagée ; un repartage simple a un [content] vide.
class SocialPost {
  const SocialPost({
    required this.id,
    required this.author,
    required this.content,
    this.createdAt,
    this.repostOfId,
    this.repostOfPost,
    this.images = const [],
    this.likesCount = 0,
    this.bookmarksCount = 0,
    this.commentsCount = 0,
    this.repostsCount = 0,
    this.isLiked = false,
    this.isBookmarked = false,
    this.isReposted = false,
  });

  final int id;
  final SocialAuthor author;
  final String content;
  final DateTime? createdAt;
  final int? repostOfId;
  final SocialPost? repostOfPost;

  /// URL absolues des images (jusqu'à 4).
  final List<String> images;
  final int likesCount;
  final int bookmarksCount;
  final int commentsCount;
  final int repostsCount;
  final bool isLiked;
  final bool isBookmarked;
  final bool isReposted;

  bool get isSimpleRepost => repostOfPost != null && content.trim().isEmpty;

  factory SocialPost.fromJson(Map<String, dynamic> json) {
    final original = json['repost_of_post'];
    final images = json['images'];
    return SocialPost(
      id: toInt(json['id']),
      author: SocialAuthor.fromJson(toMap(json['author'])),
      content: toStr(json['content']),
      createdAt: toDate(json['created_at']),
      repostOfId: toIntOrNull(json['repost_of']),
      repostOfPost: original is Map ? SocialPost.fromJson(toMap(original)) : null,
      images: [
        if (images is List)
          for (final image in images)
            if (image is Map && image['image'] is String) image['image'] as String,
      ],
      likesCount: toInt(json['likes_count']),
      bookmarksCount: toInt(json['bookmarks_count']),
      commentsCount: toInt(json['comments_count']),
      repostsCount: toInt(json['reposts_count']),
      isLiked: toBool(json['is_liked']),
      isBookmarked: toBool(json['is_bookmarked']),
      isReposted: toBool(json['is_reposted']),
    );
  }
}

/// Commentaire ou réponse (PostCommentSerializer).
class SocialComment {
  const SocialComment({
    required this.id,
    required this.postId,
    required this.author,
    required this.content,
    this.parentId,
    this.createdAt,
    this.repliesCount = 0,
  });

  final int id;
  final int postId;
  final SocialAuthor author;
  final String content;
  final int? parentId;
  final DateTime? createdAt;
  final int repliesCount;

  factory SocialComment.fromJson(Map<String, dynamic> json) => SocialComment(
    id: toInt(json['id']),
    postId: toInt(json['post']),
    author: SocialAuthor.fromJson(toMap(json['author'])),
    content: toStr(json['content']),
    parentId: toIntOrNull(json['parent']),
    createdAt: toDate(json['created_at']),
    repliesCount: toInt(json['replies_count']),
  );
}

/// Profil public (`users/{id}/profile/`) avec ses publications récentes.
class SocialProfile {
  const SocialProfile({
    required this.author,
    this.isBlocked = false,
    this.isMuted = false,
    this.postsCount = 0,
    this.recentPosts = const [],
  });

  final SocialAuthor author;
  final bool isBlocked;
  final bool isMuted;
  final int postsCount;
  final List<SocialPost> recentPosts;

  factory SocialProfile.fromJson(Map<String, dynamic> json) => SocialProfile(
    author: SocialAuthor.fromJson(json),
    isBlocked: toBool(json['is_blocked']),
    isMuted: toBool(json['is_muted']),
    postsCount: toInt(json['posts_count']),
    recentPosts: toList(json['recent_posts'], SocialPost.fromJson),
  );
}

/// Page d'une liste : [next] est le curseur opaque (fil « Pour vous ») ou le
/// numéro de page suivante (listes paginées par page), null en fin de liste.
class SocialPage<T> {
  const SocialPage({required this.items, this.next});

  final List<T> items;
  final String? next;

  bool get hasMore => next != null;
}

/// Notification (`/api/notifications/`).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.message,
    this.createdAt,
    this.read = false,
  });

  final int id;
  final String message;
  final DateTime? createdAt;
  final bool read;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: toInt(json['id']),
    message: toStr(json['message']),
    createdAt: toDate(json['created_at']),
    read: toBool(json['read']),
  );
}

/// Envoi présigné (`/api/storage/uploads/presign/`).
class UploadTicket {
  const UploadTicket({
    required this.uploadId,
    required this.key,
    required this.url,
    this.method = 'PUT',
    this.headers = const {},
  });

  final int uploadId;
  final String key;
  final String url;
  final String method;
  final Map<String, String> headers;

  factory UploadTicket.fromJson(Map<String, dynamic> json) => UploadTicket(
    uploadId: toInt(json['upload_id']),
    key: toStr(json['key']),
    url: toStr(json['url']),
    method: toStr(json['method'], 'PUT'),
    headers: {for (final e in toMap(json['headers']).entries) e.key: toStr(e.value)},
  );
}

/// Motif de signalement accepté par le backend.
enum ReportReason {
  spam('spam', 'Spam'),
  harassment('harassment', 'Harcèlement'),
  misinformation('misinformation', 'Fausse information'),
  inappropriate('inappropriate', 'Contenu inapproprié'),
  other('other', 'Autre');

  const ReportReason(this.value, this.label);

  final String value;
  final String label;
}
