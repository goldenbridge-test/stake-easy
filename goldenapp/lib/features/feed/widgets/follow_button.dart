import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/press_scale.dart';
import '../feed_navigation.dart';
import '../feed_providers.dart';

/// « Suivre » (or plein) ↔ « Suivi » (contour, coche). La largeur et le
/// libellé passent de l'un à l'autre en fondu.
class FollowButton extends ConsumerWidget {
  const FollowButton({super.key, required this.creatorId, this.dense = false});

  final String creatorId;

  /// Version compacte pour la barre réduite du profil.
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final following = ref.watch(feedProvider.select((s) => s.following.contains(creatorId)));
    final duration = motionDuration(context, Motion.base);
    final height = dense ? 32.0 : 36.0;
    final label = Row(
      key: ValueKey(following),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (following) ...[
          Icon(CupertinoIcons.checkmark_alt, size: 15, color: context.palette.text),
          const SizedBox(width: 4),
        ],
        Text(
          following ? 'Suivi' : 'Suivre',
          style: GoogleFonts.ibmPlexSans(
            fontSize: dense ? 13.5 : 14.5,
            fontWeight: FontWeight.w500,
            color: following ? context.palette.text : context.palette.onAccent,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      toggled: following,
      label: following ? 'Suivi, ne plus suivre' : 'Suivre',
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            runFeedAction(context, () => ref.read(feedProvider.notifier).toggleFollow(creatorId));
          },
          child: AnimatedContainer(
            duration: duration,
            curve: Motion.ease,
            height: height,
            constraints: const BoxConstraints(minWidth: 48),
            padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 18),
            decoration: BoxDecoration(
              color: following ? Colors.transparent : context.palette.accent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: following ? context.palette.hairline : context.palette.accent,
                width: 1.2,
              ),
            ),
            alignment: Alignment.center,
            child: AnimatedSize(
              duration: duration,
              curve: Motion.ease,
              child: AnimatedSwitcher(duration: duration, child: label),
            ),
          ),
        ),
      ),
    );
  }
}
