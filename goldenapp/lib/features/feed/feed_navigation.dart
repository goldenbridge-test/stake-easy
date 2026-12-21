import 'package:flutter/material.dart';

import 'compose_screen.dart';
import 'creator_profile_screen.dart';
import 'creator_space_screen.dart';
import 'feed_providers.dart';
import 'post_detail_screen.dart';

// Ouverture des écrans du fil (pile du Navigator de l'onglet Accueil).

void openPost(BuildContext context, String postId, {bool focusReply = false}) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PostDetailScreen(postId: postId, focusReply: focusReply)),
  );
}

void openCreator(BuildContext context, String creatorId) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => CreatorProfileScreen(creatorId: creatorId)));
}

void openCreatorSpace(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreatorSpaceScreen()));
}

/// Ouvre la rédaction (avec [repostOf] : repartage avec un texte) ; renvoie
/// true si une publication a été postée.
Future<bool> openCompose(BuildContext context, {String? repostOf}) async {
  final published = await Navigator.of(context).push<bool>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => ComposeScreen(repostOf: repostOf)),
  );
  return published ?? false;
}

/// Lance une action du fil ; si le serveur la refuse (elle est alors déjà
/// annulée à l'écran), affiche pourquoi.
Future<void> runFeedAction(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await action();
  } catch (e) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(feedErrorMessage(e))));
  }
}
