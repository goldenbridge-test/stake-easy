import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/social.dart';
import '../../core/providers/providers.dart';
import 'feed_mock_data.dart';
import 'models/feed_models.dart';
import 'social_mapping.dart';

/// Onglets du fil. Découvrir et Abonnements viennent de l'API sociale ;
/// Actualités et Classement n'ont pas de route : contenu de démonstration.
enum FeedTab {
  recommended('Découvrir'),
  following('Abonnements'),
  news('Actualités'),
  leaderboard('Classement');

  const FeedTab(this.label);

  final String label;

  /// Faux quand l'onglet montre des données de démonstration (pas de route).
  bool get isLive => this == recommended || this == following;
}

/// Tri des réponses.
enum ReplySort {
  relevant('Plus pertinents'),
  recent('Plus récents');

  const ReplySort(this.label);

  final String label;
}

/// État d'un onglet paginé : identifiants affichés, page suivante, erreur.
class TabFeed {
  const TabFeed({
    this.ids = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.next,
    this.error,
  });

  final List<String> ids;
  final bool isLoading;
  final bool isLoadingMore;

  /// Curseur (Découvrir) ou numéro de page (Abonnements) ; null en fin de liste.
  final String? next;
  final String? error;

  bool get hasMore => next != null;

  TabFeed copyWith({
    List<String>? ids,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? next,
    String? Function()? error,
  }) => TabFeed(
    ids: ids ?? this.ids,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    next: next != null ? next() : this.next,
    error: error != null ? error() : this.error,
  );
}

class FeedState {
  const FeedState({
    required this.posts,
    required this.replies,
    required this.following,
    this.creators = const {},
    this.tabs = const {},
    this.lastPublishedId,
    this.unavailable = const {},
  });

  /// Toutes les publications connues (API et démonstration), par identifiant.
  final List<Post> posts;
  final Map<String, List<Reply>> replies;

  /// Identifiants des créateurs suivis.
  final Set<String> following;

  /// Créateurs du backend rencontrés (fil, profils).
  final Map<String, Creator> creators;
  final Map<FeedTab, TabFeed> tabs;

  /// Dernière publication rédigée ici : elle entre en scène dans le fil.
  final String? lastPublishedId;

  /// Originaux repartagés que le serveur ne montre plus (supprimés, retirés
  /// par la modération, auteur bloqué) : la carte le dit.
  final Set<String> unavailable;

  TabFeed tab(FeedTab t) => tabs[t] ?? const TabFeed();

  List<Post> visible(FeedTab t) {
    final byId = {for (final p in posts) p.id: p};
    return [
      for (final id in tab(t).ids)
        if (byId[id] case final p?) p,
    ];
  }

  Post? byId(String id) {
    for (final p in posts) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Publications d'un membre, repartages compris (un original partiel, vu
  /// seulement à travers un repartage, n'y figure pas).
  List<Post> byAuthor(String creatorId) =>
      posts.where((p) => p.author.id == creatorId && !p.partial).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Publication à montrer dans la carte d'un repartage de [id] : l'original
  /// le plus profond connu (un repartage simple renvoie à son original), sans
  /// aller au-delà de trois niveaux. Null s'il n'est pas (encore) connu.
  Post? repostTarget(String id) {
    var post = byId(id);
    for (var depth = 0; depth < 3 && post != null && post.isSimpleRepost; depth++) {
      post = byId(post.repostOf!);
    }
    return post;
  }

  /// Publication sur laquelle agit le bouton Repartager de [postId] :
  /// l'original pour un repartage simple (le backend fait de même).
  String repostTargetId(String postId) {
    final post = byId(postId);
    return post != null && post.isSimpleRepost ? post.repostOf! : postId;
  }

  /// Ai-je repartagé la publication montrée par [postId] ? Pour mon propre
  /// repartage simple, oui, même si l'original est encore partiel.
  bool isRepostedByMe(String postId, String meId) {
    final post = byId(postId);
    if (post == null) return false;
    if (post.isSimpleRepost && post.author.id == meId) return true;
    return byId(repostTargetId(postId))?.reposted ?? false;
  }

  FeedState copyWith({
    List<Post>? posts,
    Map<String, List<Reply>>? replies,
    Set<String>? following,
    Map<String, Creator>? creators,
    Map<FeedTab, TabFeed>? tabs,
    String? lastPublishedId,
    Set<String>? unavailable,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      replies: replies ?? this.replies,
      following: following ?? this.following,
      creators: creators ?? this.creators,
      tabs: tabs ?? this.tabs,
      lastPublishedId: lastPublishedId ?? this.lastPublishedId,
      unavailable: unavailable ?? this.unavailable,
    );
  }
}

/// Message affichable pour une erreur d'action.
String feedErrorMessage(Object error) {
  if (error is ApiException) {
    if (error.statusCode == 403) {
      return error.message.contains('suspend')
          ? 'Votre compte est suspendu : vous ne pouvez pas interagir pour le moment.'
          : 'Action impossible avec ce membre.';
    }
    if (error.statusCode == 429) return 'Trop d\'actions d\'affilée. Réessayez dans un moment.';
    return error.message;
  }
  return 'L\'action a échoué. Réessayez.';
}

/// Fil social : Découvrir (`posts/feed/`, curseur) et Abonnements
/// (`posts/following/`) depuis l'API ; actions en mise à jour optimiste,
/// annulées si le serveur refuse. Actualités et Classement restent des
/// données de démonstration ([FeedMockData]).
class FeedController extends Notifier<FeedState> {
  static const pageSize = 20;

  @override
  FeedState build() {
    final now = DateTime.now();
    // Démonstration : seules les publications « actualités » restent fictives.
    final news = [
      for (final p in FeedMockData.posts(now))
        if (p.isNews) p,
    ];
    Future.microtask(() {
      _load(FeedTab.recommended);
      _load(FeedTab.following);
    });
    return FeedState(
      posts: news,
      replies: {
        for (final e in FeedMockData.replies(now).entries)
          if (news.any((p) => p.id == e.key)) e.key: e.value,
      },
      following: {},
      tabs: {
        FeedTab.recommended: const TabFeed(),
        FeedTab.following: const TabFeed(),
        FeedTab.news: TabFeed(ids: [for (final p in news) p.id], isLoading: false),
        FeedTab.leaderboard: const TabFeed(isLoading: false),
      },
    );
  }

  // --- Fusion des données du serveur ---------------------------------------

  /// Ajoute ou remplace des publications ; un original partiel (vu à travers
  /// un repartage) ne remplace jamais la version complète.
  void _merge(Iterable<SocialPost> items) {
    final byId = {for (final p in state.posts) p.id: p};
    final creators = {...state.creators};
    final following = {...state.following};
    for (final item in items) {
      for (final author in [item.author, if (item.repostOfPost case final o?) o.author]) {
        creators['${author.id}'] = creatorFrom(author);
      }
      if (item.author.isFollowed) {
        following.add('${item.author.id}');
      }
      for (final post in postsFrom(item)) {
        final existing = byId[post.id];
        if (existing != null && post.partial && !existing.partial) continue;
        byId[post.id] = post;
      }
    }
    state = state.copyWith(posts: byId.values.toList(), creators: creators, following: following);
  }

  /// Identifiant affiché pour un élément de liste : la publication elle-même,
  /// repartage simple compris (il apparaît même si l'original est déjà dans
  /// la liste).
  String _displayId(SocialPost p) => '${p.id}';

  void _setTab(FeedTab t, TabFeed Function(TabFeed) change) {
    state = state.copyWith(tabs: {...state.tabs, t: change(state.tab(t))});
  }

  Future<SocialPage<SocialPost>> _fetch(FeedTab t, String? next) {
    final api = ref.read(socialServiceProvider);
    return switch (t) {
      FeedTab.recommended => api.feed(cursor: next, pageSize: pageSize),
      _ => api.following(page: int.tryParse(next ?? '') ?? 1, pageSize: pageSize),
    };
  }

  Future<void> _load(FeedTab t) async {
    if (!t.isLive) return;
    _setTab(t, (s) => s.copyWith(isLoading: s.ids.isEmpty, error: () => null));
    try {
      final page = await _fetch(t, null);
      _merge(page.items);
      final ids = <String>[];
      for (final p in page.items) {
        final id = _displayId(p);
        if (!ids.contains(id)) ids.add(id);
      }
      _setTab(
        t,
        (s) => s.copyWith(ids: ids, isLoading: false, next: () => page.next, error: () => null),
      );
    } catch (e) {
      _setTab(t, (s) => s.copyWith(isLoading: false, error: () => feedErrorMessage(e)));
    }
  }

  /// Tirer-pour-rafraîchir : recharge la première page des onglets branchés.
  Future<void> refresh() => Future.wait([_load(FeedTab.recommended), _load(FeedTab.following)]);

  /// Nouvel essai après une erreur de chargement.
  Future<void> retry(FeedTab t) => _load(t);

  /// Défilement infini : page suivante de l'onglet.
  Future<void> loadMore(FeedTab t) async {
    final current = state.tab(t);
    if (!t.isLive || current.isLoading || current.isLoadingMore || !current.hasMore) return;
    _setTab(t, (s) => s.copyWith(isLoadingMore: true));
    try {
      final page = await _fetch(t, current.next);
      _merge(page.items);
      _setTab(t, (s) {
        final ids = [...s.ids];
        for (final p in page.items) {
          final id = _displayId(p);
          if (!ids.contains(id)) ids.add(id);
        }
        return s.copyWith(ids: ids, isLoadingMore: false, next: () => page.next);
      });
    } catch (e) {
      // La page suivante sera redemandée au prochain passage en bas de liste.
      _setTab(t, (s) => s.copyWith(isLoadingMore: false, next: () => null));
    }
  }

  // --- Actions optimistes --------------------------------------------------

  void _update(String postId, Post Function(Post p) change) {
    state = state.copyWith(posts: [for (final p in state.posts) p.id == postId ? change(p) : p]);
  }

  /// Applique [change] tout de suite, appelle [call] et annule si le serveur
  /// refuse (l'erreur remonte pour être affichée).
  Future<void> _optimistic(
    String postId,
    Post Function(Post p) change,
    Future<SocialPost> Function(int id)? call,
  ) async {
    final before = state.byId(postId);
    if (before == null) return;
    _update(postId, change);
    final id = before.remoteId;
    if (id == null || call == null) return; // Publication de démonstration.
    try {
      // Le serveur renvoie l'état exact (compteurs, version complète).
      _merge([await call(id)]);
    } catch (e) {
      _update(postId, (_) => before);
      rethrow;
    }
  }

  /// J'aime / je n'aime plus (le backend ne connaît que J'aime).
  Future<void> toggleLike(String postId) {
    final liked = state.byId(postId)?.myReaction != null;
    final api = ref.read(socialServiceProvider);
    return _optimistic(
      postId,
      (p) => p.copyWith(myReaction: () => liked ? null : Reaction.like),
      liked ? api.unlike : api.like,
    );
  }

  /// Réaction des publications de démonstration (Actualités) ; locale.
  void react(String postId, Reaction reaction) => _update(
    postId,
    (p) => p.copyWith(myReaction: () => p.myReaction == reaction ? null : reaction),
  );

  Future<void> toggleSave(String postId) {
    final saved = state.byId(postId)?.saved ?? false;
    final api = ref.read(socialServiceProvider);
    return _optimistic(
      postId,
      (p) => p.copyWith(saved: !saved),
      saved ? api.unbookmark : api.bookmark,
    );
  }

  /// Repartage simple de [postId] (ou de son original), mis en tête de
  /// Découvrir ; l'annuler supprime mon repartage. Mise à jour immédiate des
  /// compteurs, annulée si le serveur refuse.
  Future<void> toggleRepost(String postId) {
    final targetId = state.repostTargetId(postId);
    final target = state.byId(targetId);
    final me = ref.read(meCreatorProvider).id;
    final reposted = state.isRepostedByMe(postId, me);
    final api = ref.read(socialServiceProvider);
    return _optimistic(
      targetId,
      (p) => p.copyWith(
        reposted: !reposted,
        reposts: (p.reposts + (reposted ? -1 : 1)).clamp(0, 1 << 31),
      ),
      target?.remoteId == null
          ? null
          : (id) async {
            final mine = await api.repost(id);
            if (!reposted) {
              _merge([mine]);
              final mineId = '${mine.id}';
              _setTab(
                FeedTab.recommended,
                (s) => s.copyWith(ids: [mineId, ...s.ids.where((x) => x != mineId)]),
              );
              state = state.copyWith(lastPublishedId: mineId);
            } else {
              await api.deletePost(mine.id);
              _drop({'${mine.id}'});
            }
            return api.post(id);
          },
    );
  }

  /// Retire des publications du pool et des onglets (repartage annulé).
  void _drop(Set<String> ids) {
    state = state.copyWith(
      posts: [
        for (final p in state.posts)
          if (!ids.contains(p.id)) p,
      ],
      tabs: {
        for (final e in state.tabs.entries)
          e.key: e.value.copyWith(
            ids: [
              for (final id in e.value.ids)
                if (!ids.contains(id)) id,
            ],
          ),
      },
    );
  }

  // --- Originaux des repartages : chargés une fois, à la demande -----------

  /// Identifiants déjà demandés (ou en cours) : jamais deux appels pour le
  /// même original, même si la carte est reconstruite.
  final _fullRequested = <String>{};

  /// Charge la version complète (images, compteurs) d'un original partiel,
  /// une seule fois par session ; un 404 le marque indisponible.
  Future<void> ensureFull(String postId) async {
    final post = state.byId(postId);
    final id = int.tryParse(postId);
    if (id == null || (post != null && !post.partial)) return;
    if (!_fullRequested.add(postId)) return;
    try {
      _merge([await ref.read(socialServiceProvider).post(id)]);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        state = state.copyWith(unavailable: {...state.unavailable, postId});
      } else {
        _fullRequested.remove(postId); // Nouvel essai au prochain affichage.
      }
    } catch (_) {
      _fullRequested.remove(postId);
    }
  }

  void vote(String postId, int option) =>
      _update(postId, (p) => p.poll == null ? p : p.copyWith(poll: p.poll!.vote(option)));

  Future<void> toggleFollow(String creatorId) async {
    final wasFollowing = state.following.contains(creatorId);
    void set(bool on) {
      final next = {...state.following};
      on ? next.add(creatorId) : next.remove(creatorId);
      state = state.copyWith(following: next);
    }

    set(!wasFollowing);
    final id = int.tryParse(creatorId);
    if (id == null) return; // Créateur de démonstration.
    final api = ref.read(socialServiceProvider);
    try {
      wasFollowing ? await api.unfollow(id) : await api.follow(id);
      unawaited(_load(FeedTab.following));
      // Compteurs à jour sur le profil s'il a été ouvert.
      if (state.creators.containsKey(creatorId)) {
        unawaited(loadProfile(creatorId).then((_) {}, onError: (_) {}));
      }
    } catch (e) {
      set(wasFollowing);
      rethrow;
    }
  }

  // --- Menu « ⋯ » : retire la publication du fil, remise en place si échec ---

  Future<void> _removeThen(bool Function(Post p) match, Future<void> Function() call) async {
    final before = state;
    final gone = {
      for (final p in state.posts)
        if (match(p)) p.id,
    };
    state = state.copyWith(
      tabs: {
        for (final e in state.tabs.entries)
          e.key: e.value.copyWith(
            ids: [
              for (final id in e.value.ids)
                if (!gone.contains(id)) id,
            ],
          ),
      },
    );
    try {
      await call();
    } catch (e) {
      state = before;
      rethrow;
    }
  }

  Future<void> hide(String postId) => _removeThen(
    (p) => p.id == postId,
    () async => ref.read(socialServiceProvider).hide(int.parse(postId)),
  );

  Future<void> notInterested(String postId) => _removeThen(
    (p) => p.id == postId,
    () async => ref.read(socialServiceProvider).notInterested(int.parse(postId)),
  );

  Future<void> reportPost(String postId, ReportReason reason) => _removeThen(
    (p) => p.id == postId,
    () async => ref.read(socialServiceProvider).reportPost(int.parse(postId), reason),
  );

  Future<void> deletePost(String postId) => _removeThen(
    (p) => p.id == postId,
    () async => ref.read(socialServiceProvider).deletePost(int.parse(postId)),
  );

  Future<void> block(String creatorId) => _removeThen(
    (p) => p.author.id == creatorId,
    () async => ref.read(socialServiceProvider).block(int.parse(creatorId)),
  );

  Future<void> mute(String creatorId) => _removeThen(
    (p) => p.author.id == creatorId,
    () async => ref.read(socialServiceProvider).mute(int.parse(creatorId)),
  );

  Future<void> reportUser(String creatorId, ReportReason reason) =>
      ref.read(socialServiceProvider).reportUser(int.parse(creatorId), reason);

  /// Signal discret (ouverture, temps de lecture) ; les erreurs sont ignorées.
  void impression(String postId, {int dwellMs = 0, bool clicked = false}) {
    final id = int.tryParse(postId);
    if (id == null) return;
    ref
        .read(socialServiceProvider)
        .impression(id, dwellMs: dwellMs, clicked: clicked)
        .catchError((_) {});
  }

  // --- Détail, réponses, profils -------------------------------------------

  /// Charge une publication absente du pool (lien direct).
  Future<void> loadPost(String postId) async {
    final id = int.tryParse(postId);
    if (id == null) return;
    _merge([await ref.read(socialServiceProvider).post(id)]);
  }

  /// Commentaires de premier niveau et leurs réponses.
  Future<void> loadReplies(String postId) async {
    final id = int.tryParse(postId);
    if (id == null) return;
    final api = ref.read(socialServiceProvider);
    final top = await api.comments(id);
    final replies = await Future.wait([
      for (final c in top.items)
        c.repliesCount == 0
            ? Future.value(replyFrom(c))
            : api
                .comments(id, parentId: c.id)
                .then(
                  (r) => replyFrom(c, children: [for (final child in r.items) replyFrom(child)]),
                ),
    ]);
    state = state.copyWith(replies: {...state.replies, postId: replies});
  }

  /// Envoie une réponse (à la publication ou sous [parentId]) et l'ajoute.
  Future<void> addReply(String postId, String text, {String? parentId}) async {
    final id = int.tryParse(postId);
    final Reply reply;
    if (id == null) {
      reply = Reply(
        id: 'local-r${DateTime.now().microsecondsSinceEpoch}',
        author: ref.read(meCreatorProvider),
        createdAt: DateTime.now(),
        text: text.trim(),
      );
    } else {
      final created = await ref
          .read(socialServiceProvider)
          .comment(id, text.trim(), parentId: int.tryParse(parentId ?? ''));
      reply = replyFrom(created);
    }
    final current = state.replies[postId] ?? const <Reply>[];
    final updated =
        parentId == null
            ? [reply, ...current]
            : [
              for (final r in current)
                r.id == parentId ? r.copyWith(children: [...r.children, reply]) : r,
            ];
    state = state.copyWith(replies: {...state.replies, postId: updated});
    _update(postId, (p) => p.copyWith(comments: p.comments + 1));
  }

  /// J'aime sur une réponse de démonstration (pas de route côté backend).
  void toggleReplyLike(String postId, String replyId) {
    Reply flip(Reply r) =>
        r.id == replyId
            ? r.copyWith(liked: !r.liked)
            : r.copyWith(children: [for (final c in r.children) flip(c)]);
    final current = state.replies[postId] ?? const <Reply>[];
    state = state.copyWith(
      replies: {
        ...state.replies,
        postId: [for (final r in current) flip(r)],
      },
    );
  }

  /// Profil public et publications d'un membre ; renvoie le nombre de
  /// publications annoncé par le serveur.
  Future<int> loadProfile(String creatorId) async {
    final id = int.tryParse(creatorId);
    if (id == null) return 0;
    final api = ref.read(socialServiceProvider);
    final profile = await api.profile(id);
    final posts = await api.posts(authorId: id);
    _merge([...profile.recentPosts, ...posts.items]);
    final creators = {...state.creators, creatorId: creatorFrom(profile.author)};
    final following = {...state.following};
    profile.author.isFollowed ? following.add(creatorId) : following.remove(creatorId);
    state = state.copyWith(creators: creators, following: following);
    return profile.postsCount;
  }

  /// Mes publications (espace créateur).
  Future<void> loadMine() async {
    _merge((await ref.read(socialServiceProvider).posts(mine: true)).items);
  }

  /// Publie (texte, images déjà envoyées par leurs clés) en tête de
  /// Découvrir ; renvoie l'identifiant créé. Avec [repostOf], c'est un
  /// repartage avec texte : sans image, par la route `repost/` (elle prévient
  /// l'auteur de l'original et vérifie les blocages) ; avec images, par
  /// `POST posts/` et `repost_of`, seule route qui les accepte.
  Future<String> publish({
    required String text,
    List<String> imageKeys = const [],
    String? repostOf,
  }) async {
    final api = ref.read(socialServiceProvider);
    final original = int.tryParse(repostOf ?? '');
    final content = text.trim();
    final created =
        original != null && imageKeys.isEmpty
            ? await api.repost(original, content: content)
            : await api.createPost(content: content, imageKeys: imageKeys, repostOf: original);
    if (original != null) {
      // Compteur de repartages de l'original à jour, sans bloquer.
      unawaited(api.post(original).then((p) => _merge([p]), onError: (_) {}));
    }
    _merge([created]);
    final id = '${created.id}';
    _setTab(FeedTab.recommended, (s) => s.copyWith(ids: [id, ...s.ids.where((x) => x != id)]));
    state = state.copyWith(lastPublishedId: id);
    return id;
  }
}

final feedProvider = NotifierProvider<FeedController, FeedState>(FeedController.new);

/// Le membre connecté, en créateur (avatar, « Mon profil »).
final meCreatorProvider = Provider<Creator>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return FeedMockData.me;
  return creatorFrom(
    SocialAuthor(
      id: user.id,
      username: user.username,
      firstName: user.firstName,
      lastName: user.lastName,
    ),
  );
});
