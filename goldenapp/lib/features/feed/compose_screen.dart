import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../core/api/api_exception.dart';
import '../../core/providers/providers.dart';
import '../../core/services/social_service.dart';
import '../../shared/utils/formatters.dart';
import '../../shared/utils/motion.dart';
import 'feed_mock_data.dart';
import 'feed_providers.dart';
import 'models/feed_models.dart';
import 'post_image_picker.dart';
import 'widgets/compose_attachments.dart';
import 'widgets/creator_avatar.dart';
import 'widgets/feed_text.dart';
import 'widgets/repost_card.dart';
import 'widgets/post_content.dart';

/// Rédaction d'une publication : texte, \$cashtags et 1 à 4 images.
/// « Publier » envoie d'abord les images (presign, PUT, complete), puis la
/// publication avec leurs clés (`POST /social/posts/`), et ferme l'écran avec
/// true. Un post fait seulement d'images est accepté par le backend.
/// Avec [repostOf], c'est un repartage avec texte : l'original s'affiche en
/// carte, en lecture seule, sous le texte.
class ComposeScreen extends ConsumerStatefulWidget {
  const ComposeScreen({super.key, this.repostOf});

  /// Publication repartagée (identifiant), ou null pour une publication neuve.
  final String? repostOf;

  /// Limite côté serveur : 2 000 caractères.
  static const maxChars = 2000;

  @override
  ConsumerState<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends ConsumerState<ComposeScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _coins = <CoinTag>[];
  final _images = <ComposeImage>[];
  bool _sending = false;

  /// Échec d'envoi des images ; [_imagesUnavailable] : le serveur n'a pas de
  /// stockage objet (503), seul le retrait des images débloque.
  String? _uploadError;
  bool _imagesUnavailable = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  int get _length => _text.text.characters.length;

  bool get _canPublish =>
      !_sending &&
      !_imagesUnavailable &&
      (_text.text.trim().isNotEmpty || _images.isNotEmpty) &&
      _length <= ComposeScreen.maxChars;

  bool get _dirty => _text.text.trim().isNotEmpty || _coins.isNotEmpty || _images.isNotEmpty;

  int get _room => PostImageRules.maxCount - _images.length;

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Bouton photo : galerie, ou choix galerie / appareil photo sur mobile.
  Future<void> _addImages() async {
    if (_room <= 0 || _sending) return;
    final picker = ref.read(postImagePickerProvider);
    var camera = false;
    if (picker.hasCamera) {
      final choice = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder:
            (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(CupertinoIcons.photo_on_rectangle),
                    title: const Text('Choisir dans la galerie'),
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                  ListTile(
                    leading: const Icon(CupertinoIcons.camera),
                    title: const Text('Prendre une photo'),
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
      );
      if (choice == null || !mounted) return;
      camera = choice;
    }
    final List<PickedImage> picked;
    try {
      picked =
          camera
              ? [if (await picker.takePhoto() case final photo?) photo]
              : await picker.pickFromGallery(limit: _room);
    } on PlatformException {
      if (mounted) {
        _toast(
          camera
              ? 'Accès à l\'appareil photo refusé. Autorisez-le dans les réglages.'
              : 'Accès aux photos refusé. Autorisez-le dans les réglages.',
        );
      }
      return;
    }
    if (!mounted || picked.isEmpty) return;
    final refused = <String>[];
    var dropped = 0;
    setState(() {
      for (final image in picked) {
        final reason = rejectReason(image);
        if (reason != null) {
          refused.add(reason);
        } else if (_room > 0) {
          _images.add(ComposeImage(image, sniffImageType(image.bytes)!));
        } else {
          dropped++;
        }
      }
    });
    if (refused.isNotEmpty) {
      _toast(refused.length == 1 ? refused.first : '${refused.first} (+${refused.length - 1})');
    } else if (dropped > 0) {
      _toast('${PostImageRules.maxCount} images au maximum par publication.');
    }
  }

  void _removeImage(ComposeImage image) {
    setState(() {
      _images.remove(image);
      if (_images.isEmpty) {
        _uploadError = null;
        _imagesUnavailable = false;
      }
    });
  }

  void _removeAllImages() => setState(() {
    _images.clear();
    _uploadError = null;
    _imagesUnavailable = false;
  });

  /// Envoie les images pas encore envoyées, dans l'ordre ; renvoie leurs clés,
  /// ou null après un échec (bandeau affiché, texte conservé).
  Future<List<String>?> _uploadImages() async {
    final api = ref.read(socialServiceProvider);
    setState(() {
      _uploadError = null;
      for (final image in _images) {
        image.stage = image.key == null ? UploadStage.waiting : UploadStage.sent;
      }
    });
    for (var i = 0; i < _images.length; i++) {
      final image = _images[i];
      if (image.key != null) continue;
      setState(() => image.stage = UploadStage.sending);
      try {
        final key = await api.uploadImage(image.picked.bytes, image.contentType);
        if (!mounted) return null;
        setState(() {
          image.key = key;
          image.stage = UploadStage.sent;
        });
      } catch (e) {
        if (!mounted) return null;
        setState(() {
          // 503 : le serveur refuse toute image, aucune n'est en cause.
          image.stage = e is ImageUploadUnavailable ? UploadStage.idle : UploadStage.failed;
          for (final other in _images) {
            if (other.stage == UploadStage.waiting) other.stage = UploadStage.idle;
          }
          _sending = false;
          _imagesUnavailable = e is ImageUploadUnavailable;
          _uploadError =
              e is ImageUploadUnavailable
                  ? 'L\'envoi d\'images n\'est pas encore disponible sur ce serveur. '
                      'Retirez les images pour publier le texte.'
                  : 'L\'image ${i + 1} n\'a pas été envoyée. ${feedErrorMessage(e)}';
        });
        return null;
      }
    }
    return [for (final image in _images) image.key!];
  }

  Future<void> _pickCoin() async {
    final coin = await showModalBottomSheet<CoinTag>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Citer une crypto', style: FeedText.name(context, size: 17)),
                ),
                for (final c in FeedMockData.market)
                  ListTile(
                    title: Text('\$${c.symbol}', style: FeedText.name(context, size: 15)),
                    trailing: CoinChip(coin: c),
                    onTap: () => Navigator.of(context).pop(c),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
    if (coin == null || !mounted) return;
    final tag = '\$${coin.symbol} ';
    final sel = _text.selection;
    final at = sel.isValid ? sel.start : _text.text.length;
    final end = sel.isValid ? sel.end : _text.text.length;
    final before = _text.text.substring(0, at);
    final spacer = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
    _text.value = TextEditingValue(
      text: before + spacer + tag + _text.text.substring(end),
      selection: TextSelection.collapsed(offset: at + spacer.length + tag.length),
    );
    setState(() {
      if (!_coins.any((c) => c.symbol == coin.symbol)) _coins.add(coin);
    });
    _focus.requestFocus();
  }

  Future<void> _publish() async {
    if (!_canPublish) return;
    HapticFeedback.mediumImpact();
    setState(() => _sending = true);
    final keys = await _uploadImages();
    if (keys == null || !mounted) return;
    try {
      await ref
          .read(feedProvider.notifier)
          .publish(text: _text.text, imageKeys: keys, repostOf: widget.repostOf);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        for (final image in _images) {
          // Clé refusée (expirée, déjà utilisée) : l'image repartira au
          // prochain essai.
          if (e is ApiException && e.fieldError('image_keys') != null) image.key = null;
          image.stage = UploadStage.idle;
        }
      });
      _toast(feedErrorMessage(e));
    }
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Abandonner la publication ?'),
            content: const Text('Le texte et les pièces jointes seront perdus.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Continuer'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: context.palette.down),
                child: const Text('Abandonner'),
              ),
            ],
          ),
    );
    if ((discard ?? false) && mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Fermer',
            icon: const Icon(CupertinoIcons.xmark),
            onPressed: _close,
          ),
          title: Text(widget.repostOf == null ? 'Rédiger' : 'Repartager'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _PublishButton(enabled: _canPublish, sending: _sending, onPressed: _publish),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: CreatorAvatar(creator: ref.watch(meCreatorProvider), size: 36),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          focusNode: _focus,
                          readOnly: _sending,
                          autofocus: true,
                          minLines: 3,
                          maxLines: null,
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          style: FeedText.body(context, size: 16),
                          decoration: InputDecoration(
                            hintText:
                                widget.repostOf == null
                                    ? 'Une analyse, un trade, une question ?'
                                    : 'Qu\'en pensez-vous ?',
                            hintStyle: FeedText.meta(context, size: 16),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: motionDuration(context, Motion.base),
                    curve: Motion.ease,
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 46),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_images.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ComposeAttachments(
                              images: _images,
                              locked: _sending,
                              onRemove: _removeImage,
                            ),
                          ],
                          if (_sending && _images.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            ComposeProgress(images: _images),
                          ],
                          if (_uploadError case final error?) ...[
                            const SizedBox(height: 12),
                            UploadErrorBanner(
                              message: error,
                              actionLabel: _imagesUnavailable ? 'Retirer les images' : 'Réessayer',
                              onAction: _imagesUnavailable ? _removeAllImages : _publish,
                            ),
                          ],
                          if (_coins.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final c in _coins)
                                  CoinChip(
                                    coin: c,
                                    onRemove: () => setState(() => _coins.remove(c)),
                                  ),
                              ],
                            ),
                          ],
                          if (widget.repostOf case final original?) ...[
                            const SizedBox(height: 14),
                            RepostCard(originalId: original, interactive: false),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Toolbar(
              length: _length,
              imageCount: _images.length,
              onImages: _room > 0 && !_sending ? _addImages : null,
              onCoin: _sending ? null : _pickCoin,
            ),
          ],
        ),
      ),
    );
  }
}

class _PublishButton extends StatelessWidget {
  const _PublishButton({required this.enabled, required this.sending, required this.onPressed});

  final bool enabled;

  /// Envoi en cours : petite roue à la place du libellé.
  final bool sending;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Publier',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: motionDuration(context, Motion.fast),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? context.palette.accent : context.palette.surface2,
            borderRadius: BorderRadius.circular(8),
          ),
          child:
              sending
                  ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.palette.textMuted,
                    ),
                  )
                  : Text(
                    'Publier',
                    style: GoogleFonts.ibmPlexSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: enabled ? context.palette.onAccent : context.palette.textMuted,
                    ),
                  ),
        ),
      ),
    );
  }
}

/// Barre d'outils au-dessus du clavier : images, crypto, compteur.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.length,
    required this.imageCount,
    required this.onImages,
    required this.onCoin,
  });

  final int length;
  final int imageCount;

  /// Null quand on ne peut plus ajouter d'image (4 jointes, ou envoi en cours).
  final VoidCallback? onImages;
  final VoidCallback? onCoin;

  @override
  Widget build(BuildContext context) {
    const max = ComposeScreen.maxChars;
    final remaining = max - length;
    final over = remaining < 0;
    final near = remaining <= 50;
    final color =
        over ? context.palette.down : (near ? context.palette.warning : context.palette.link);

    Widget tool(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 23),
      color: context.palette.textMuted,
      disabledColor: context.palette.textMuted.withValues(alpha: 0.4),
    );
    const maxImages = PostImageRules.maxCount;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.bg,
        border: Border(top: BorderSide(color: context.palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(
            children: [
              tool(
                CupertinoIcons.photo,
                imageCount >= maxImages
                    ? '$maxImages images au maximum'
                    : 'Ajouter des images ($imageCount sur $maxImages)',
                onImages,
              ),
              tool(CupertinoIcons.money_dollar_circle, 'Citer une crypto', onCoin),
              const Spacer(),
              Semantics(
                label: over ? '${-remaining} caractères en trop' : '$remaining caractères restants',
                excludeSemantics: true,
                child: Row(
                  children: [
                    if (near)
                      Text(
                        '$remaining',
                        style: GoogleFonts.ibmPlexSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: over ? context.palette.down : context.palette.text,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    else
                      Text('${formatCompactCount(length)} / $max', style: FeedText.count(context)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        value: (length / max).clamp(0.0, 1.0),
                        strokeWidth: 2.5,
                        color: color,
                        backgroundColor: context.palette.hairline,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );
  }
}
