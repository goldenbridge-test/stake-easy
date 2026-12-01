import 'package:flutter/painting.dart';

import '../../core/models/social.dart';
import 'models/feed_models.dart';

// Passage des modèles de l'API sociale aux modèles d'affichage du fil.

/// Créateur affiché pour un auteur du backend (teinte tirée de l'identifiant).
Creator creatorFrom(SocialAuthor a) {
  final name = a.displayName;
  final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final initials =
      parts.isEmpty
          ? '?'
          : parts.length == 1
          ? parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase()
          : '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  return Creator(
    id: '${a.id}',
    name: name,
    initials: initials,
    color: HSLColor.fromAHSL(1, (a.id * 47) % 360.0, 0.4, 0.45).toColor(),
    followers: a.followersCount,
    following: a.followingCount,
  );
}

/// Mention posée sur l'original montré à la place d'un repartage simple.
const repostLabelPrefix = 'Repartagé par ';

/// Publication affichée (premier élément). Un repartage simple montre
/// l'original (mêmes actions, compteurs inconnus : le backend ne les renvoie
/// pas pour l'original) avec la mention « Repartagé par … » ; une citation
/// garde son texte et pointe vers l'original ([Post.quoteOf]), renvoyé en
/// second pour le pool.
List<Post> postsFrom(SocialPost p) {
  final original = p.repostOfPost;
  if (original != null && p.isSimpleRepost) {
    return [_post(original, label: '$repostLabelPrefix${p.author.displayName}')];
  }
  return [
    _post(p, quoteOf: original == null ? null : '${original.id}'),
    if (original != null) _post(original),
  ];
}

Post _post(SocialPost p, {String? label, String? quoteOf}) {
  final liked = p.isLiked;
  return Post(
    id: '${p.id}',
    author: creatorFrom(p.author),
    createdAt: p.createdAt ?? DateTime.now(),
    text: p.content,
    label: label,
    quoteOf: quoteOf,
    comments: p.commentsCount,
    reposts: p.repostsCount,
    // Le backend ne connaît que J'aime : les autres réactions n'existent pas.
    reactions: {Reaction.like: (p.likesCount - (liked ? 1 : 0)).clamp(0, 1 << 31)},
    myReaction: liked ? Reaction.like : null,
    reposted: p.isReposted,
    saved: p.isBookmarked,
    imageUrls: p.images,
  );
}

Reply replyFrom(SocialComment c, {List<Reply> children = const []}) => Reply(
  id: '${c.id}',
  author: creatorFrom(c.author),
  createdAt: c.createdAt ?? DateTime.now(),
  text: c.content,
  children: children,
  replyCount: c.repliesCount,
);
