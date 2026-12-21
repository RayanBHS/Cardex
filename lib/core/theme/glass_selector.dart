import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_fonts.dart';
import 'liquid_glass.dart';

class GlassSelectorItem<T> {
  final T value;
  final String label;
  final bool enabled;

  const GlassSelectorItem(this.value, this.label, {this.enabled = true});
}

/// Selecteur en colonnes egales : pastille de verre leger, lentille blanche
/// pleine sous le choix retenu, dont le texte passe en noir.
///
/// La lentille se glisse au doigt : elle grossit un peu, suit le doigt sans
/// transition et se pose ou on la lache ; sinon elle glisse avec rebond.
class GlassSelector<T> extends StatefulWidget {
  final List<GlassSelectorItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;
  final double fontSize;

  const GlassSelector({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.height = 44,
    this.fontSize = 13.5,
  });

  @override
  State<GlassSelector<T>> createState() => _GlassSelectorState<T>();
}

class _GlassSelectorState<T> extends State<GlassSelector<T>>
    with SingleTickerProviderStateMixin {
  static const _bounce = Cubic(0.3, 1.3, 0.5, 1);
  static const _pad = 4.0;

  late final AnimationController _controller;
  Animation<double>? _animation;
  late double _lens;
  bool _dragging = false;

  int get _selectedIndex {
    final i = widget.items.indexWhere((e) => e.value == widget.value);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    _lens = _selectedIndex.toDouble();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    )..addListener(() {
        final a = _animation;
        if (a != null) setState(() => _lens = a.value);
      });
  }

  @override
  void didUpdateWidget(GlassSelector<T> old) {
    super.didUpdateWidget(old);
    if (!_dragging && _lens.round() != _selectedIndex) _animateTo(_selectedIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(int index) {
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      setState(() => _lens = index.toDouble());
      return;
    }
    _animation = Tween<double>(begin: _lens, end: index.toDouble())
        .chain(CurveTween(curve: _bounce))
        .animate(_controller);
    _controller.forward(from: 0);
  }

  void _choose(int index) {
    final item = widget.items[index];
    if (!item.enabled) {
      _animateTo(_selectedIndex);
      return;
    }
    if (item.value != widget.value) {
      HapticFeedback.selectionClick();
      widget.onChanged(item.value);
    }
    _animateTo(index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;
    final count = widget.items.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth - _pad * 2) / count;
        int indexAt(double dx) => ((dx - _pad) / cell).floor().clamp(0, count - 1);
        double lensAt(double dx) =>
            ((dx - _pad - cell / 2) / cell).clamp(0.0, count - 1.0);
        final hovered = _dragging ? _lens.round() : _selectedIndex;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _choose(indexAt(d.localPosition.dx)),
          onHorizontalDragStart: (d) {
            _controller.stop();
            setState(() {
              _dragging = true;
              _lens = lensAt(d.localPosition.dx);
            });
          },
          onHorizontalDragUpdate: (d) {
            final next = lensAt(d.localPosition.dx);
            if (next.round() != _lens.round()) HapticFeedback.selectionClick();
            setState(() => _lens = next);
          },
          onHorizontalDragEnd: (_) {
            final target = _lens.round();
            setState(() => _dragging = false);
            _choose(target);
          },
          onHorizontalDragCancel: () {
            setState(() => _dragging = false);
            _animateTo(_selectedIndex);
          },
          child: GlassSurface(
            tone: GlassTone.leger,
            height: widget.height,
            child: Stack(
              children: [
                Positioned(
                  left: _pad + _lens * cell,
                  top: _pad,
                  bottom: _pad,
                  width: cell,
                  child: AnimatedScale(
                    scale: _dragging ? 1.04 : 1,
                    duration: const Duration(milliseconds: 260),
                    curve: _bounce,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromRGBO(0, 0, 0, 0.25),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  left: _pad,
                  right: _pad,
                  child: Row(
                    children: [
                      for (var i = 0; i < count; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: i == _selectedIndex,
                            enabled: widget.items[i].enabled,
                            child: Center(
                              child: Text(
                                widget.items[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.redHat(
                                  fontSize: widget.fontSize,
                                  fontWeight: FontWeight.w700,
                                  color: i == hovered
                                      ? (isDark ? Colors.black : Colors.white)
                                      : ink.withValues(
                                          alpha: widget.items[i].enabled ? 0.7 : 0.25,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
