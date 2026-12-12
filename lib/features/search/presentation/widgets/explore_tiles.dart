import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

enum ExploreDestination {
  releases('New Releases', CupertinoIcons.sparkles, [
    Color(0xFF9B2554),
    Color(0xFF541C47),
  ]),
  charts('Charts', CupertinoIcons.chart_bar_alt_fill, [
    Color(0xFF3556A5),
    Color(0xFF252D6B),
  ]),
  moods('Moods & Genres', CupertinoIcons.waveform, [
    Color(0xFF186D67),
    Color(0xFF16454F),
  ]);

  const ExploreDestination(this.title, this.icon, this.colors);

  final String title;
  final IconData icon;
  final List<Color> colors;
}

class ExploreTiles extends StatelessWidget {
  const ExploreTiles({super.key, required this.onOpen});

  final ValueChanged<ExploreDestination> onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final width = constraints.maxWidth;
      Widget tile(ExploreDestination destination, {bool featured = false}) =>
          _ExploreTile(
            destination: destination,
            featured: featured,
            onPressed: () => onOpen(destination),
          );

      if (width >= 650 * scale) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            for (final destination in ExploreDestination.values)
              Expanded(child: tile(destination)),
          ],
        );
      }
      if (width < 300 * scale) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (final destination in ExploreDestination.values)
              tile(destination, featured: true),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          tile(ExploreDestination.releases, featured: true),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Expanded(child: tile(ExploreDestination.charts)),
              Expanded(child: tile(ExploreDestination.moods)),
            ],
          ),
        ],
      );
    },
  );
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({
    required this.destination,
    required this.featured,
    required this.onPressed,
  });

  final ExploreDestination destination;
  final bool featured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      borderRadius: radius,
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: destination.colors,
            ),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                end: 0,
                top: 0,
                bottom: 0,
                width: featured ? 155 : 105,
                child: IgnorePointer(
                  child: CustomPaint(painter: _TileArtwork(destination)),
                ),
              ),
              Container(
                width: double.infinity,
                constraints: BoxConstraints(minHeight: featured ? 112 : 106),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      destination.icon,
                      size: 22,
                      color: CupertinoColors.white,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            destination.title,
                            style: TextStyle(
                              color: CupertinoColors.white,
                              fontSize: featured ? 22 : 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          CupertinoIcons.chevron_right,
                          size: 13,
                          color: Color(0xDCFFFFFF),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileArtwork extends CustomPainter {
  const _TileArtwork(this.destination);

  final ExploreDestination destination;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x38FFFFFF)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    switch (destination) {
      case ExploreDestination.releases:
        final center = Offset(size.width * .74, size.height * .36);
        canvas.drawCircle(center, 68, Paint()..color = const Color(0x1FFFFFFF));
        for (final radius in [13.0, 25.0, 30.0, 43.0, 49.0, 62.0, 68.0]) {
          canvas.drawCircle(center, radius, paint);
        }
        canvas.drawCircle(center, 4, Paint()..color = const Color(0x65FFFFFF));
      case ExploreDestination.charts:
        for (var bar = 0; bar < 5; bar++) {
          final x = size.width - 82 + bar * 19;
          final top = size.height * .66 - bar * 11;
          final rect = RRect.fromRectAndRadius(
            Rect.fromLTRB(x, top, x + 11, size.height + 7),
            const Radius.circular(6),
          );
          canvas.drawRRect(rect, Paint()..color = const Color(0x24FFFFFF));
          canvas.drawRRect(rect, paint);
        }
      case ExploreDestination.moods:
        for (var wave = 0; wave < 5; wave++) {
          final path = Path();
          for (var step = 0; step <= 32; step++) {
            final progress = step / 32;
            final x = size.width * progress;
            final y =
                size.height * .37 +
                math.sin(progress * 6 + wave * .55) * (6 + progress * 21) +
                wave * 7;
            if (step == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          canvas.drawPath(path, paint);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _TileArtwork oldDelegate) =>
      oldDelegate.destination != destination;
}
