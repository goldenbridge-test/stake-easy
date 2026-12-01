import 'package:flutter/material.dart';

import '../../../shared/widgets/widgets.dart';

/// Squelette d'une publication : avatar, quatre lignes, bloc visuel.
class PostSkeleton extends StatelessWidget {
  const PostSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(height: 36, circle: true),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder:
                  (context, c) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: c.maxWidth * 0.62, height: 10),
                      const SizedBox(height: 10),
                      const SkeletonBox(height: 10),
                      const SizedBox(height: 10),
                      const SkeletonBox(height: 10),
                      const SizedBox(height: 10),
                      SkeletonBox(width: c.maxWidth * 0.7, height: 10),
                      const SizedBox(height: 10),
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: SkeletonBox(width: c.maxWidth, height: double.infinity, radius: 12),
                      ),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste de squelettes du premier chargement.
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SkeletonGroup(
      label: 'Chargement des publications',
      child: Column(children: [for (var i = 0; i < count; i++) const PostSkeleton()]),
    );
  }
}
