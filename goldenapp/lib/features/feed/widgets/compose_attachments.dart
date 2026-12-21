import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/motion.dart';
import '../post_image_picker.dart';
import 'feed_text.dart';

/// Étape d'envoi d'une image jointe.
enum UploadStage { idle, waiting, sending, sent, failed }

/// Image jointe à la rédaction. [key] est la clé rendue par le stockage une
/// fois l'image envoyée : un nouvel essai ne renvoie que les autres.
class ComposeImage {
  ComposeImage(this.picked, this.contentType);

  final PickedImage picked;
  final String contentType;
  String? key;
  UploadStage stage = UploadStage.idle;
}

/// Vignettes des images jointes (1 à 4), arrondies, chacune avec sa croix
/// et son état d'envoi pendant la publication.
class ComposeAttachments extends StatelessWidget {
  const ComposeAttachments({
    super.key,
    required this.images,
    required this.onRemove,
    required this.locked,
  });

  final List<ComposeImage> images;
  final ValueChanged<ComposeImage> onRemove;

  /// Publication en cours : on ne retire plus d'image.
  final bool locked;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final count = images.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Deux colonnes au moins, 140 au plus : grandes quand il y en a peu,
        // toutes sur une ligne à quatre.
        final columns = count < 2 ? 2 : count;
        final side = ((constraints.maxWidth - _gap * (columns - 1)) / columns).clamp(56.0, 140.0);
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (var i = 0; i < count; i++)
              _Thumb(
                key: ObjectKey(images[i]),
                image: images[i],
                index: i,
                count: count,
                side: side,
                onRemove: locked ? null : () => onRemove(images[i]),
              ),
          ],
        );
      },
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    super.key,
    required this.image,
    required this.index,
    required this.count,
    required this.side,
    required this.onRemove,
  });

  final ComposeImage image;
  final int index;
  final int count;
  final double side;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stage = image.stage;
    final status = switch (stage) {
      UploadStage.idle => '',
      UploadStage.waiting => ', en attente d\'envoi',
      UploadStage.sending => ', envoi en cours',
      UploadStage.sent => ', envoyée',
      UploadStage.failed => ', échec de l\'envoi',
    };
    final scrim = switch (stage) {
      UploadStage.waiting || UploadStage.sending || UploadStage.failed => 0.45,
      _ => 0.0,
    };
    final radius = BorderRadius.circular(8);
    return AnimatedContainer(
      duration: motionDuration(context, Motion.base),
      curve: Motion.ease,
      width: side,
      height: side,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            image: true,
            label: 'Image ${index + 1} sur $count$status',
            excludeSemantics: true,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: p.hairline),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: p.surface2,
                      child: Image.memory(
                        image.picked.bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        cacheWidth: (side * MediaQuery.devicePixelRatioOf(context)).round(),
                        errorBuilder:
                            (_, __, ___) =>
                                Icon(CupertinoIcons.photo, color: p.textMuted, size: 22),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: scrim == 0 ? 0 : 1,
                      duration: motionDuration(context, Motion.fast),
                      child: ColoredBox(color: Colors.black.withValues(alpha: scrim)),
                    ),
                    if (stage == UploadStage.sending)
                      const Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                        ),
                      ),
                    if (stage == UploadStage.failed)
                      Center(
                        child: Icon(
                          CupertinoIcons.exclamationmark_circle_fill,
                          size: 26,
                          color: p.down,
                        ),
                      ),
                    if (stage == UploadStage.sent)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                          child: Icon(CupertinoIcons.checkmark, size: 12, color: p.onAccent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                onPressed: onRemove,
                tooltip: 'Retirer l\'image ${index + 1}',
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                padding: EdgeInsets.zero,
                alignment: Alignment.topRight,
                icon: Container(
                  margin: const EdgeInsets.only(top: 5, right: 5),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(CupertinoIcons.xmark, size: 13, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Avancement de la publication : « Envoi de l'image 2 sur 3… », puis
/// « Publication… ». Annoncé aux lecteurs d'écran.
class ComposeProgress extends StatelessWidget {
  const ComposeProgress({super.key, required this.images});

  final List<ComposeImage> images;

  @override
  Widget build(BuildContext context) {
    final sending = images.indexWhere((i) => i.stage == UploadStage.sending);
    final text =
        sending >= 0 ? 'Envoi de l\'image ${sending + 1} sur ${images.length}…' : 'Publication…';
    return Semantics(
      liveRegion: true,
      child: Text(text, style: FeedText.meta(context, size: 13.5)),
    );
  }
}

/// Échec d'envoi des images : ce qui s'est passé et l'action possible
/// (« Réessayer », ou retirer les images si le serveur n'en accepte pas).
class UploadErrorBanner extends StatelessWidget {
  const UploadErrorBanner({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
        decoration: BoxDecoration(
          color: p.down.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.down.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(CupertinoIcons.exclamationmark_circle, size: 18, color: p.down),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(message, style: FeedText.body(context, size: 14))),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: p.accentText,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
