import 'package:flutter/material.dart';

import '../utils/formatters.dart';
import '../utils/motion.dart';

/// Compteur qui défile verticalement quand sa valeur change : vers le haut
/// quand il augmente, vers le bas quand il baisse. Texte fixe en mouvement réduit.
class AnimatedCount extends StatefulWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.format = formatCompactCount,
  });

  final int value;
  final TextStyle? style;
  final String Function(int value) format;

  @override
  State<AnimatedCount> createState() => _AnimatedCountState();
}

class _AnimatedCountState extends State<AnimatedCount> {
  bool _rising = true;

  @override
  void didUpdateWidget(AnimatedCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _rising = widget.value > oldWidget.value;
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(
      widget.format(widget.value),
      key: ValueKey(widget.value),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.clip,
      style: widget.style,
    );
    if (reduceMotionOf(context)) return text;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: Motion.base,
        switchInCurve: Motion.enter,
        switchOutCurve: Curves.easeIn,
        layoutBuilder:
            (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, if (current != null) current],
            ),
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(widget.value);
          final from = (incoming == _rising) ? 0.7 : -0.7;
          return SlideTransition(
            position: Tween(begin: Offset(0, from), end: Offset.zero).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: text,
      ),
    );
  }
}
