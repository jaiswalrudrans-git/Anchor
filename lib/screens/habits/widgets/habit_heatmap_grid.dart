import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/constants/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/habit.dart';
import '../../../providers/habits_providers.dart';

/// Interactive contribution-style heatmap grid for a single habit.
/// Renders 7 rows (Mon..Sun) by N week columns using a CustomPainter.
class HabitHeatmapGrid extends ConsumerStatefulWidget {
  final Habit habit;
  final int? forcedWeeks;
  final double cellSize;
  final double cellGap;
  final double todayPopScale;
  final bool isInteractive;

  const HabitHeatmapGrid({
    super.key,
    required this.habit,
    this.forcedWeeks,
    this.cellSize = 14.0,
    this.cellGap = 3.0,
    this.todayPopScale = 1.0,
    this.isInteractive = true,
  });

  @override
  ConsumerState<HabitHeatmapGrid> createState() => _HabitHeatmapGridState();
}

class _HabitHeatmapGridState extends ConsumerState<HabitHeatmapGrid> {
  final ScrollController _scrollController = ScrollController();
  ({int col, int row})? _hoveredCell;
  Timer? _hoverTimer;

  static const double _labelWidth = 16.0;
  static const double _monthLabelHeight = 16.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToEnd();
    });
  }

  @override
  void didUpdateWidget(HabitHeatmapGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.forcedWeeks != widget.forcedWeeks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    }
  }

  void _scrollToEnd() {
    if (_scrollController.hasClients &&
        _scrollController.position.maxScrollExtent > 0) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  HeatmapCellData? _hitTest(
    Offset position,
    HabitHeatmapData data,
    double cellSize,
    double cellGap,
  ) {
    const leftOffset = _labelWidth + 6.0;
    const topOffset = _monthLabelHeight + 4.0;
    final step = cellSize + cellGap;

    final col = ((position.dx - leftOffset) / step).floor();
    final row = ((position.dy - topOffset) / step).floor();

    if (col < 0 || col >= data.weekColumns || row < 0 || row >= 7) {
      return null;
    }

    final inCellX = (position.dx - leftOffset) - col * step;
    final inCellY = (position.dy - topOffset) - row * step;

    if (inCellX >= 0 &&
        inCellX <= cellSize &&
        inCellY >= 0 &&
        inCellY <= cellSize) {
      final cell = data.columns[col][row];
      if (cell.state != HeatmapCellState.future) {
        return cell;
      }
    }
    return null;
  }

  void _handleCellTap(HeatmapCellData cell) {
    if (!widget.isInteractive) return;
    _showCellDetail(cell);
  }

  void _showCellDetail(HeatmapCellData cell) {
    final palette = context.palette;
    final dateStr = DateFormat('EEE, d MMM yyyy').format(cell.date);
    final isDone = cell.isDone;
    final note = cell.note;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border.all(color: palette.border, width: 1.0),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    dateStr,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: isDone ? palette.accent : palette.border,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isDone ? 'Done' : 'Not done',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDone ? palette.accent : palette.textSecondary,
                    ),
                  ),
                  if (!cell.isScheduled && !isDone)
                    Text(
                      ' (Not scheduled)',
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.textMuted,
                      ),
                    ),
                ],
              ),
              if (note != null && note.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.cardRaised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Note',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cellSize = widget.cellSize;
    final cellGap = widget.cellGap;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth;
        final step = cellSize + cellGap;
        const double fixedLeft = _labelWidth + 6.0;

        int columnsCount;
        if (widget.forcedWeeks != null) {
          columnsCount = widget.forcedWeeks!;
        } else {
          final fitCols = ((availableWidth - fixedLeft + cellGap) / step).floor();
          columnsCount = fitCols.clamp(12, 26);
        }

        final requiredWidth = fixedLeft + columnsCount * step - cellGap;
        final bool needsScroll = requiredWidth > availableWidth;

        final heatmapData = ref.watch(
          habitHeatmapDataProvider((
            habitId: widget.habit.id,
            weeks: columnsCount,
          )),
        );

        final totalHeight = _monthLabelHeight + 4.0 + 7 * step - cellGap;

        Widget painterWidget = SizedBox(
          width: requiredWidth,
          height: totalHeight,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onHover: (event) {
              final cell = _hitTest(
                event.localPosition,
                heatmapData,
                cellSize,
                cellGap,
              );
              _hoverTimer?.cancel();
              if (cell != null) {
                _hoverTimer = Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(() {
                      final col = ((event.localPosition.dx - fixedLeft) / step).floor();
                      final row = ((event.localPosition.dy - (_monthLabelHeight + 4.0)) / step).floor();
                      _hoveredCell = (col: col, row: row);
                    });
                  }
                });
              } else if (_hoveredCell != null) {
                setState(() => _hoveredCell = null);
              }
            },
            onExit: (_) {
              _hoverTimer?.cancel();
              if (_hoveredCell != null) {
                setState(() => _hoveredCell = null);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final cell = _hitTest(
                  details.localPosition,
                  heatmapData,
                  cellSize,
                  cellGap,
                );
                if (cell != null) {
                  _handleCellTap(cell);
                }
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(requiredWidth, totalHeight),
                  painter: HabitHeatmapPainter(
                    data: heatmapData,
                    palette: palette,
                    cellSize: cellSize,
                    cellGap: cellGap,
                    labelWidth: _labelWidth,
                    monthLabelHeight: _monthLabelHeight,
                    today: AppDateUtils.today(),
                    todayPopScale: widget.todayPopScale,
                    hoveredCell: _hoveredCell,
                  ),
                ),
              ),
            ),
          ),
        );

        // Semantics: Row-level semantic summaries for accessibility
        painterWidget = Semantics(
          label:
              'Habit heatmap for ${widget.habit.title}, last $columnsCount weeks',
          child: painterWidget,
        );

        if (needsScroll) {
          return SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: painterWidget,
          );
        }

        return painterWidget;
      },
    );
  }
}

class HabitHeatmapPainter extends CustomPainter {
  final HabitHeatmapData data;
  final AppPalette palette;
  final double cellSize;
  final double cellGap;
  final double labelWidth;
  final double monthLabelHeight;
  final DateTime today;
  final double todayPopScale;
  final ({int col, int row})? hoveredCell;

  HabitHeatmapPainter({
    required this.data,
    required this.palette,
    required this.cellSize,
    required this.cellGap,
    required this.labelWidth,
    required this.monthLabelHeight,
    required this.today,
    required this.todayPopScale,
    this.hoveredCell,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final step = cellSize + cellGap;
    final leftOffset = labelWidth + 6.0;
    final topOffset = monthLabelHeight + 4.0;

    // 1. Weekday labels: Mon(0), Wed(2), Fri(4)
    final labelStyle = TextStyle(
      fontSize: 9.5,
      fontWeight: FontWeight.w600,
      color: palette.textSecondary,
    );

    const weekdayLetters = {0: 'M', 2: 'W', 4: 'F'};
    for (final entry in weekdayLetters.entries) {
      final tp = TextPainter(
        text: TextSpan(text: entry.value, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      final y = topOffset + entry.key * step + (cellSize - tp.height) / 2;
      tp.paint(canvas, Offset(0, y));
    }

    // 2. Month labels above first column of each month
    final monthStyle = TextStyle(
      fontSize: 9.5,
      fontWeight: FontWeight.w600,
      color: palette.textSecondary,
    );

    for (final entry in data.monthLabels.entries) {
      final colIndex = entry.key;
      final text = entry.value;

      final tp = TextPainter(
        text: TextSpan(text: text, style: monthStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      final x = leftOffset + colIndex * step;
      tp.paint(canvas, Offset(x, 0));
    }

    // 3. Cells
    final donePaint = Paint()
      ..color = palette.accent
      ..style = PaintingStyle.fill;

    final notDonePaint = Paint()
      ..color = palette.cardRaised
      ..style = PaintingStyle.fill;

    final notDoneBorderPaint = Paint()
      ..color = palette.border
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final unscheduledPaint = Paint()
      ..color = palette.cardRaised.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;

    final unscheduledBorderPaint = Paint()
      ..color = palette.border.withValues(alpha: 0.3)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    final todayOutlinePaint = Paint()
      ..color = palette.accent
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final hoverHighlightPaint = Paint()
      ..color = palette.textPrimary.withValues(alpha: 0.15)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (int c = 0; c < data.weekColumns; c++) {
      final x = leftOffset + c * step;

      for (int r = 0; r < 7; r++) {
        final y = topOffset + r * step;
        final cell = data.columns[c][r];

        if (cell.state == HeatmapCellState.future) {
          continue;
        }

        final rect = Rect.fromLTWH(x, y, cellSize, cellSize);
        RRect rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4.0));

        // Today pop scale motion
        if (cell.date == today && todayPopScale != 1.0) {
          final center = Offset(x + cellSize / 2, y + cellSize / 2);
          final scaledW = cellSize * todayPopScale;
          final scaledH = cellSize * todayPopScale;
          final scaledRect = Rect.fromCenter(
            center: center,
            width: scaledW,
            height: scaledH,
          );
          rrect = RRect.fromRectAndRadius(scaledRect, const Radius.circular(4.0));
        }

        switch (cell.state) {
          case HeatmapCellState.done:
            canvas.drawRRect(rrect, donePaint);
            break;

          case HeatmapCellState.todayDone:
            canvas.drawRRect(rrect, donePaint);
            break;

          case HeatmapCellState.todayUndone:
            canvas.drawRRect(rrect, notDonePaint);
            canvas.drawRRect(rrect, todayOutlinePaint);
            break;

          case HeatmapCellState.notDoneScheduled:
            canvas.drawRRect(rrect, notDonePaint);
            canvas.drawRRect(rrect, notDoneBorderPaint);
            break;

          case HeatmapCellState.notScheduled:
            canvas.drawRRect(rrect, unscheduledPaint);
            canvas.drawRRect(rrect, unscheduledBorderPaint);
            break;

          case HeatmapCellState.future:
            break;
        }

        // Hover outline
        if (hoveredCell != null &&
            hoveredCell!.col == c &&
            hoveredCell!.row == r) {
          canvas.drawRRect(rrect, hoverHighlightPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(HabitHeatmapPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.palette != palette ||
      oldDelegate.cellSize != cellSize ||
      oldDelegate.cellGap != cellGap ||
      oldDelegate.today != today ||
      oldDelegate.todayPopScale != todayPopScale ||
      oldDelegate.hoveredCell != hoveredCell;
}
