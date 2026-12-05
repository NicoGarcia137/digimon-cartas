import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets.dart';

/// A card that leans in 3D under the finger, with a moving shine.
class TiltCard extends StatefulWidget {
  const TiltCard(this.url, {super.key, this.width = 200});

  final String? url;
  final double width;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  /// From -1 to 1 on each axis; zero is flat.
  var _lean = Offset.zero;
  var _held = false;

  void _move(Offset local) {
    final height = widget.width / 0.716;
    setState(() {
      _held = true;
      _lean = Offset(
        (local.dx / widget.width * 2 - 1).clamp(-1.0, 1.0),
        (local.dy / height * 2 - 1).clamp(-1.0, 1.0),
      );
    });
  }

  void _release() => setState(() {
    _held = false;
    _lean = Offset.zero;
  });

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onPanDown: still ? null : (d) => _move(d.localPosition),
      onPanUpdate: still ? null : (d) => _move(d.localPosition),
      onPanEnd: still ? null : (_) => _release(),
      onPanCancel: still ? null : _release,
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(end: _lean),
        duration: Duration(milliseconds: _held ? 60 : 450),
        curve: Curves.easeOutCubic,
        builder: (context, lean, art) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(lean.dy * pi / 12)
            ..rotateY(-lean.dx * pi / 12),
          child: Stack(
            children: [
              art!,
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: LinearGradient(
                        begin: Alignment(-1 + lean.dx, -1 + lean.dy),
                        end: Alignment(1 + lean.dx, 1 + lean.dy),
                        colors: [
                          Colors.transparent,
                          Colors.white.withValues(
                            alpha: 0.28 * lean.distance.clamp(0.0, 1.0),
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        child: CardArt(widget.url, width: widget.width),
      ),
    );
  }
}
