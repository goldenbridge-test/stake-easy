import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/social.dart';
import '../services/social_service.dart';
import 'api_providers.dart';

/// Service du réseau social (publications, relations, notifications).
final socialServiceProvider = Provider<SocialService>(
  (ref) => SocialService(ref.watch(apiClientProvider)),
);

/// Notifications non lues (pastille de la cloche). Sans temps réel (Redis
/// absent) : relues à l'ouverture de l'Accueil, au rafraîchissement et après
/// lecture.
final unreadNotificationsProvider = FutureProvider<int>(
  (ref) => ref.watch(socialServiceProvider).unreadCount(),
);

/// Première page des notifications.
final notificationsProvider = FutureProvider<List<AppNotification>>(
  (ref) async => (await ref.watch(socialServiceProvider).notifications()).items,
);
