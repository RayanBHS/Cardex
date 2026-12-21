import 'package:flutter/material.dart';
import '../../core/database/car_capture.dart';
import '../../core/theme/app_fonts.dart';
import '../widgets/car_image.dart';

class _TimelineRow {
  final DateTime? date;
  final int start;
  final int count;
  const _TimelineRow.header(this.date)
      : start = 0,
        count = 0;
  const _TimelineRow.photos(this.start, this.count) : date = null;
}

/// One lazy sliver for the entire collection, including date headings.
/// Thousands of distinct days must not create thousands of slivers up front.
class GalleryTimeline extends StatefulWidget {
  final List<CarCapture> captures;
  final String Function(DateTime) dateLabel;
  final ValueChanged<CarCapture> onOpen;
  const GalleryTimeline(
      {super.key,
      required this.captures,
      required this.dateLabel,
      required this.onOpen});
  @override
  State<GalleryTimeline> createState() => _GalleryTimelineState();
}

class _GalleryTimelineState extends State<GalleryTimeline> {
  List<_TimelineRow> _rows = [];
  @override
  void initState() {
    super.initState();
    _index();
  }

  @override
  void didUpdateWidget(GalleryTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.captures, widget.captures)) _index();
  }

  void _index() {
    _rows = [];
    var start = 0;
    while (start < widget.captures.length) {
      final date = widget.captures[start].date;
      final day = DateTime(date.year, date.month, date.day);
      var end = start + 1;
      while (end < widget.captures.length) {
        final next = widget.captures[end].date;
        if (next.year != day.year ||
            next.month != day.month ||
            next.day != day.day) {
          break;
        }
        end++;
      }
      _rows.add(_TimelineRow.header(day));
      for (var row = start; row < end; row += 3) {
        _rows.add(_TimelineRow.photos(row, (end - row).clamp(0, 3)));
      }
      start = end;
    }
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final height = (constraints.crossAxisExtent - 4) / 3;
          final textColor = Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Colors.black;
          final headerHeight =
              26 + MediaQuery.textScalerOf(context).scale(17) * 1.25;
          return SliverVariedExtentList.builder(
              itemExtentBuilder: (index, _) =>
                  _rows[index].date != null ? headerHeight : height + 2,
              itemCount: _rows.length,
              itemBuilder: (context, index) {
                final row = _rows[index];
                if (row.date != null) {
                  return Padding(
                      padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
                      child: Text(widget.dateLabel(row.date!),
                          style: AppFonts.redHat(
                              fontSize: 17,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: textColor)));
                }
                return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: SizedBox(
                        height: height,
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var column = 0; column < 3; column++) ...[
                                if (column > 0) const SizedBox(width: 2),
                                Expanded(
                                    child: column >= row.count
                                        ? const SizedBox()
                                        : _cell(widget
                                            .captures[row.start + column])),
                              ],
                            ])));
              });
        },
      );

  Widget _cell(CarCapture capture) => GestureDetector(
        key: ValueKey('gallery-photo-${capture.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onOpen(capture),
        child: Hero(
            tag: 'gallery_hero_${capture.id}',
            child: CarImage(imagePath: capture.imagePath)),
      );
}
