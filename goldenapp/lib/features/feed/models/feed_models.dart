import 'package:flutter/cupertino.dart';

import '../../../app_theme.dart';

/// Créateur de contenu : membre réel (identifiant numérique, API sociale) ou
/// créateur fictif des onglets sans route (Actualités, Classement).
class Creator {
  const Creator({
    required this.id,
    required this.name,
    required this.initials,
    required this.color,
    this.verified = false,
    this.bio = '',
    this.attributes = const [],
    this.following = 0,
    this.followers = 0,
    this.likes = 0,
    this.pinnedPostId,
  });

  final String id;
  final String name;
  final String initials;

  /// Teinte d'identité, toujours désaturée à l'affichage (avatar, bannière).
  final Color color;
  final bool verified;
  final String bio;
  final List<String> attributes;
  final int following;
  final int followers;
  final int likes;
  final String? pinnedPostId;

  /// Identifiant backend, null pour un créateur fictif.
  int? get remoteId => int.tryParse(id);
}

/// Réaction à une publication. Le pouce est la réaction par défaut (appui court).
enum Reaction {
  like('J\'aime', CupertinoIcons.hand_thumbsup_fill),
  bullish('Haussier', CupertinoIcons.arrow_up_right),
  bearish('Baissier', CupertinoIcons.arrow_down_right),
  insightful('Instructif', CupertinoIcons.lightbulb_fill),
  hot('Brûlant', CupertinoIcons.flame_fill);

  const Reaction(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Couleur de la réaction dans le thème courant.
  Color colorIn(AppPalette p) => switch (this) {
    Reaction.like => p.link,
    Reaction.bullish => p.up,
    Reaction.bearish => p.down,
    Reaction.insightful => p.accent,
    Reaction.hot => p.warning,
  };
}

/// Visuel d'une publication, dessiné en code (aucune photo).
enum MediaKind { lineChart, candles, video, quote }

class PostMedia {
  const PostMedia({required this.kind, required this.seed, this.caption = ''});

  final MediaKind kind;

  /// Graine des séries dessinées : un même visuel est stable d'un rendu à l'autre.
  final int seed;

  /// Texte porté par le visuel (paire de cotation, durée de vidéo, citation).
  final String caption;
}

/// Puce crypto sous une publication : « BTC -0,92 % ».
class CoinTag {
  const CoinTag(this.symbol, this.change);

  final String symbol;
  final double change;
}

/// Carte de trade partagée : sens, paire, total.
class TradeCard {
  const TradeCard({required this.pair, required this.isBuy, required this.total});

  final String pair;
  final bool isBuy;
  final double total;
}

class Poll {
  const Poll({required this.options, required this.votes, this.myVote});

  final List<String> options;
  final List<int> votes;
  final int? myVote;

  int get totalVotes => votes.fold(0, (a, b) => a + b);

  Poll vote(int index) {
    if (myVote != null) return this;
    final next = [...votes];
    next[index]++;
    return Poll(options: options, votes: next, myVote: index);
  }
}

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.createdAt,
    required this.text,
    this.label,
    this.media,
    this.trade,
    this.coins = const [],
    this.poll,
    this.repostOf,
    this.partial = false,
    this.isNews = false,
    this.comments = 0,
    this.reposts = 0,
    this.views = 0,
    this.reactions = const {},
    this.myReaction,
    this.reposted = false,
    this.saved = false,
    this.imageUrls = const [],
  });

  /// Numérique pour une publication du backend, `nX`/`pX` pour les fictives.
  final String id;
  final Creator author;
  final DateTime createdAt;
  final String text;

  /// Étiquette de contexte affichée dans l'en-tête (« Analyse », « À vérifier »…).
  final String? label;
  final PostMedia? media;
  final TradeCard? trade;
  final List<CoinTag> coins;
  final Poll? poll;

  /// Publication repartagée (identifiant), affichée dans une carte sous mon
  /// texte. Sans texte ni image, c'est un repartage simple ([isSimpleRepost]).
  final String? repostOf;

  /// Original vu à travers un repartage : l'API n'en donne ni les images ni
  /// les compteurs. Une version complète le remplace dès qu'elle est chargée.
  final bool partial;
  final bool isNews;
  final int comments;
  final int reposts;
  final int views;

  /// Réactions des autres membres (la mienne est dans [myReaction]).
  final Map<Reaction, int> reactions;
  final Reaction? myReaction;
  final bool reposted;
  final bool saved;

  /// Images envoyées avec la publication (URL du backend).
  final List<String> imageUrls;

  /// Identifiant backend, null pour une publication fictive (Actualités).
  int? get remoteId => int.tryParse(id);

  /// Repartage simple : « X a repartagé » au-dessus de l'original.
  bool get isSimpleRepost => repostOf != null && text.trim().isEmpty && imageUrls.isEmpty;

  int get reactionCount => reactions.values.fold(0, (a, b) => a + b) + (myReaction == null ? 0 : 1);

  /// Réactions présentes, la plus fréquente d'abord (la mienne comptée).
  List<Reaction> get topReactions {
    final counts = {...reactions};
    if (myReaction case final r?) counts[r] = (counts[r] ?? 0) + 1;
    final list =
        counts.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in list) e.key];
  }

  Post copyWith({
    int? comments,
    int? reposts,
    Reaction? Function()? myReaction,
    bool? reposted,
    bool? saved,
    Poll? poll,
  }) {
    return Post(
      id: id,
      author: author,
      createdAt: createdAt,
      text: text,
      label: label,
      media: media,
      trade: trade,
      coins: coins,
      poll: poll ?? this.poll,
      repostOf: repostOf,
      partial: partial,
      isNews: isNews,
      comments: comments ?? this.comments,
      reposts: reposts ?? this.reposts,
      views: views,
      reactions: reactions,
      myReaction: myReaction != null ? myReaction() : this.myReaction,
      reposted: reposted ?? this.reposted,
      saved: saved ?? this.saved,
      imageUrls: imageUrls,
    );
  }
}

/// Réponse à une publication ; un seul niveau d'imbrication.
class Reply {
  const Reply({
    required this.id,
    required this.author,
    required this.createdAt,
    required this.text,
    this.likes = 0,
    this.liked = false,
    this.children = const [],
    this.replyCount = 0,
  });

  final String id;
  final Creator author;
  final DateTime createdAt;
  final String text;
  final int likes;
  final bool liked;
  final List<Reply> children;

  /// Réponses annoncées par le backend (chargées dans [children]).
  final int replyCount;

  /// Identifiant backend, null pour une réponse fictive.
  int? get remoteId => int.tryParse(id);

  int get likeCount => likes + (liked ? 1 : 0);

  Reply copyWith({bool? liked, List<Reply>? children}) => Reply(
    id: id,
    author: author,
    createdAt: createdAt,
    text: text,
    likes: likes,
    liked: liked ?? this.liked,
    children: children ?? this.children,
    replyCount: replyCount,
  );
}
