import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app_theme.dart';
import '../../shared/utils/motion.dart';
import 'widgets/post_images.dart';

/// Ouvre les images d'une publication en plein écran, sur [initialIndex].
/// Les [heroTags] relient chaque vignette à son image (transition Hero).
Future<void> openImageViewer(
  BuildContext context, {
  required List<String> urls,
  required int initialIndex,
  required List<Object> heroTags,
}) {
  final duration = motionDuration(context, Motion.slide);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder:
          (_, __, ___) =>
              ImageViewerScreen(urls: urls, initialIndex: initialIndex, heroTags: heroTags),
      transitionsBuilder:
          (_, animation, __, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Motion.ease),
            child: child,
          ),
    ),
  );
}

/// Visionneuse : balayage horizontal entre les images, pincement (ou double
/// toucher) pour zoomer, balayage vertical ou croix pour fermer, « 2/4 ».
/// Au clavier : flèches et Échap.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({
    super.key,
    required this.urls,
    this.initialIndex = 0,
    this.heroTags = const [],
  });

  final List<String> urls;
  final int initialIndex;
  final List<Object> heroTags;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  /// Décalage vertical du balayage de fermeture.
  double _drag = 0;
  late final AnimationController _settle = AnimationController(vsync: this, duration: Motion.base)
    ..addListener(() => setState(() => _drag = _settleFrom * (1 - _settle.value)));
  double _settleFrom = 0;

  /// Au-delà, le balayage ferme la visionneuse.
  static const _dismissDistance = 96.0;

  @override
  void dispose() {
    _pages.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  void _go(int delta) {
    final target = (_index + delta).clamp(0, widget.urls.length - 1);
    if (target == _index) return;
    if (reduceMotionOf(context)) {
      _pages.jumpToPage(target);
    } else {
      _pages.animateToPage(target, duration: Motion.slide, curve: Motion.ease);
    }
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_drag.abs() > _dismissDistance || velocity.abs() > 700) {
      _close();
      return;
    }
    if (reduceMotionOf(context)) {
      setState(() => _drag = 0);
      return;
    }
    _settleFrom = _drag;
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.urls.length;
    final backdrop = (1 - _drag.abs() / 400).clamp(0.4, 1.0);
    final draggable = !_zoomed;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _close,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        },
        child: Focus(
          autofocus: true,
          child: Material(
            color: Colors.black.withValues(alpha: backdrop),
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onVerticalDragStart: draggable ? (_) => _settle.stop() : null,
                    onVerticalDragUpdate:
                        draggable ? (d) => setState(() => _drag += d.delta.dy) : null,
                    onVerticalDragEnd: draggable ? _onDragEnd : null,
                    child: Transform.translate(
                      offset: Offset(0, _drag),
                      child: PageView.builder(
                        controller: _pages,
                        physics:
                            _zoomed
                                ? const NeverScrollableScrollPhysics()
                                : const PageScrollPhysics(),
                        itemCount: count,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder:
                            (context, i) => _ZoomableImage(
                              url: widget.urls[i],
                              heroTag: i < widget.heroTags.length ? widget.heroTags[i] : null,
                              label: count == 1 ? 'Image' : 'Image ${i + 1} sur $count',
                              onZoomChanged: (zoomed) {
                                if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                              },
                            ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Opacity(
                      opacity: backdrop,
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Fermer',
                            onPressed: _close,
                            iconSize: 24,
                            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black.withValues(alpha: 0.4),
                            ),
                            icon: const Icon(CupertinoIcons.xmark, color: Colors.white),
                          ),
                          const Spacer(),
                          if (count > 1) _Counter(index: _index, count: count),
                          const Spacer(),
                          const SizedBox(width: 48),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// « 2/4 », en chiffres tabulaires sur une pastille sombre.
class _Counter extends StatelessWidget {
  const _Counter({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Image ${index + 1} sur $count',
      liveRegion: true,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${index + 1}/$count',
          style: GoogleFonts.ibmPlexSans(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.white,
            fontFeatures: tabularFigures,
          ),
        ),
      ),
    );
  }
}

/// Une page : pincement de 1× à 4×, double toucher pour zoomer sur le point
/// touché ou revenir à 1×.
class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({
    required this.url,
    required this.heroTag,
    required this.label,
    required this.onZoomChanged,
  });

  final String url;
  final Object? heroTag;
  final String label;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  final _transform = TransformationController();
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed == _zoomed) return;
      setState(() => _zoomed = zoomed);
      widget.onZoomChanged(zoomed);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    const scale = 2.5;
    final p = _doubleTapAt;
    _transform.value =
        Matrix4.identity()
          ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
          ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    Widget image = PostNetworkImage(url: widget.url, fit: BoxFit.contain, onDark: true);
    if (widget.heroTag case final tag?) image = Hero(tag: tag, child: image);
    return Semantics(
      image: true,
      label: widget.label,
      hint: 'Pincer pour zoomer',
      child: GestureDetector(
        onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _transform,
          minScale: 1,
          maxScale: 4,
          panEnabled: _zoomed,
          child: SizedBox.expand(child: image),
        ),
      ),
    );
  }
}
