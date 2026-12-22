import 'package:flutter/material.dart';

/// All breakpoints use logical pixels and the actual available width.
class AdaptiveLayout {
  AdaptiveLayout._();

  static const railBreakpoint = 840.0;
  static const pageMaxWidth = 1200.0;
  static const formMaxWidth = 680.0;
  static const columnGap = 16.0;
  static const minPaneWidth = 350.0;
  static const minCardWidth = 290.0;

  static int columnsFor(
    double width, {
    double minWidth = minPaneWidth,
    double gap = columnGap,
  }) => width >= minWidth * 2 + gap ? 2 : 1;
}

/// A centered content area. Keep the surrounding Scaffold full-width.
class AdaptiveContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const AdaptiveContent({
    super.key,
    required this.child,
    this.maxWidth = AdaptiveLayout.pageMaxWidth,
  });

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Two independently sized sections in the same vertical scroll view.
/// The widget tree remains stable when rotating or resizing a window.
class AdaptivePanes extends StatelessWidget {
  final Widget first;
  final Widget second;
  final double stackedGap;

  const AdaptivePanes({
    super.key,
    required this.first,
    required this.second,
    this.stackedGap = 16,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = AdaptiveLayout.columnsFor(
          constraints.maxWidth,
          minWidth: AdaptiveLayout.minPaneWidth * (scale < 1 ? 1 : scale),
        );
        final gap = columns == 2 ? AdaptiveLayout.columnGap : stackedGap;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: stackedGap,
          children: [
            SizedBox(width: width, child: first),
            SizedBox(width: width, child: second),
          ],
        );
      },
    );
  }
}

/// Variable-height cards in responsive rows. Unlike a fixed-height grid,
/// long task/product names and larger text sizes can expand each row.
/// Only visible rows are laid out by the ListView.
class AdaptiveCardList extends StatelessWidget {
  final List<Widget> header;
  final List<Widget> cards;
  final EdgeInsets padding;
  final double rowGap;

  const AdaptiveCardList({
    super.key,
    this.header = const [],
    required this.cards,
    this.padding = const EdgeInsets.all(20),
    this.rowGap = 0,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AdaptiveLayout.columnGap;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = AdaptiveLayout.columnsFor(
          constraints.maxWidth - padding.horizontal,
          minWidth: AdaptiveLayout.minCardWidth * (scale < 1 ? 1 : scale),
        );
        final rows = (cards.length + columns - 1) ~/ columns;
        return ListView.builder(
          primary: false,
          padding: padding,
          itemCount: header.length + rows,
          itemBuilder: (context, index) {
            if (index < header.length) return header[index];
            final start = (index - header.length) * columns;
            return Padding(
              padding: EdgeInsets.only(bottom: rowGap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var column = 0; column < columns; column++) ...[
                    if (column > 0) const SizedBox(width: gap),
                    Expanded(
                      child: start + column < cards.length
                          ? cards[start + column]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
