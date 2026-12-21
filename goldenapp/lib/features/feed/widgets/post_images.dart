import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app_theme.dart';
import '../../../shared/utils/motion.dart';
import '../image_viewer_screen.dart';

/// Rayon des visuels du fil (celui des cartes et de [PostMediaView]).
const _radius = 12.0;

/// Espace entre deux images d'une même publication.
const _gap = 2.0;

/// Hauteur maximale d'une image seule, quel que soit son format.
const _singleMaxHeight = 420.0;

/// Images d'une publication du backend (1 à 4), en un seul bloc arrondi :
/// une seule garde son format (hauteur bornée) ; deux côte à côte ; trois en
/// une grande et deux petites ; quatre en grille 2×2. Un toucher ouvre la
/// visionneuse plein écran sur l'image touchée.
class PostImages extends StatefulWidget {
  const PostImages({super.key, required this.urls});

  final List<String> urls;

  @override
  State<PostImages> createState() => _PostImagesState();
}

class _PostImagesState extends State<PostImages> {
  /// Étiquettes Hero propres à ce bloc : la même publication peut être
  /// affichée deux fois sur un écran (deux onglets du fil).
  final _heroScope = Object();

  List<Object> get _tags => [for (var i = 0; i < _urls.length; i++) (_heroScope, i)];

  List<String> get _urls => widget.urls.take(4).toList();

  void _open(int index) =>
      openImageViewer(context, urls: _urls, initialIndex: index, heroTags: _tags);

  Widget _tile(int i) {
    final count = _urls.length;
    return _ImageTile(
      url: _urls[i],
      heroTag: _tags[i],
      label: count == 1 ? 'Image de la publication' : 'Image ${i + 1} sur $count',
      onTap: () => _open(i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = _urls;
    if (urls.isEmpty) return const SizedBox.shrink();
    final Widget content;
    if (urls.length == 1) {
      content = _SingleImage(url: urls.first, child: _tile(0));
    } else {
      content = AspectRatio(
        aspectRatio: 16 / 9,
        child: switch (urls.length) {
          2 => Row(
            children: [
              Expanded(child: _tile(0)),
              const SizedBox(width: _gap),
              Expanded(child: _tile(1)),
            ],
          ),
          3 => Row(
            children: [
              Expanded(flex: 3, child: _tile(0)),
              const SizedBox(width: _gap),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Expanded(child: _tile(1)),
                    const SizedBox(height: _gap),
                    Expanded(child: _tile(2)),
                  ],
                ),
              ),
            ],
          ),
          _ => Column(
            children: [
              for (final row in [0, 2]) ...[
                if (row > 0) const SizedBox(height: _gap),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _tile(row)),
                      const SizedBox(width: _gap),
                      Expanded(child: _tile(row + 1)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        },
      );
    }
    return _Frame(child: content);
  }
}

/// Coins arrondis et filet : une photo claire ne se fond pas dans le fond.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_radius);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: context.palette.hairline),
      ),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// Image seule : son format est lu au chargement ; elle prend toute la
/// largeur, sans dépasser [_singleMaxHeight] (une photo en hauteur se
/// rétrécit alors en gardant son format). Avant de le connaître : 16:10.
class _SingleImage extends StatefulWidget {
  const _SingleImage({required this.url, required this.child});

  final String url;
  final Widget child;

  @override
  State<_SingleImage> createState() => _SingleImageState();
}

class _SingleImageState extends State<_SingleImage> {
  ImageStream? _stream;
  late final _listener = ImageStreamListener(_onImage, onError: (_, __) {});
  double? _ratio;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_SingleImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _ratio = null;
      _resolve();
    }
  }

  void _resolve() {
    final stream = NetworkImage(widget.url).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool _) {
    final ratio = info.image.width / info.image.height;
    info.dispose();
    if (mounted && ratio != _ratio) setState(() => _ratio = ratio);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final ratio = _ratio ?? 16 / 10;
        // Très haute : bornée en hauteur, largeur réduite d'autant (au moins
        // la moitié) ; très large : au moins 120 de haut, recadrée.
        final height = (width / ratio).clamp(120.0, _singleMaxHeight);
        final w = (height * ratio).clamp(width * 0.5, width);
        return Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: motionDuration(context, Motion.base),
            curve: Motion.ease,
            width: w,
            height: height,
            child: widget.child,
          ),
        );
      },
    );
  }
}

/// Une image du bloc : squelette pendant le chargement, fondu à l'arrivée,
/// repli discret si elle ne charge pas. Touchable (visionneuse).
class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.url,
    required this.heroTag,
    required this.label,
    required this.onTap,
  });

  final String url;
  final Object heroTag;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      image: true,
      label: label,
      hint: 'Afficher en plein écran',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Hero(
          tag: heroTag,
          child: SizedBox.expand(child: PostNetworkImage(url: url, fit: BoxFit.cover)),
        ),
      ),
    );
  }
}

/// Image du réseau aux états du thème : fond de squelette, fondu d'arrivée
/// (immédiat en mouvement réduit), icône discrète en cas d'échec.
class PostNetworkImage extends StatelessWidget {
  const PostNetworkImage({super.key, required this.url, required this.fit, this.onDark = false});

  final String url;
  final BoxFit fit;

  /// Sur le fond noir de la visionneuse : pas de surface de squelette.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final placeholder = onDark ? Colors.transparent : p.surface2;
    return ColoredBox(
      color: placeholder,
      child: Image.network(
        url,
        fit: fit,
        excludeFromSemantics: true,
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: motionDuration(context, Motion.base),
            curve: Motion.ease,
            child: child,
          );
        },
        loadingBuilder: (context, child, progress) {
          if (progress == null || !onDark) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              child,
              const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                ),
              ),
            ],
          );
        },
        errorBuilder:
            (context, _, __) => Center(
              child: Icon(
                CupertinoIcons.photo,
                size: 24,
                color: onDark ? Colors.white54 : p.textMuted.withValues(alpha: 0.7),
                semanticLabel: 'Image indisponible',
              ),
            ),
      ),
    );
  }
}
