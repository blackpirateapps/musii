import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../jam/presentation/jam_sheet.dart';
import 'home_surfaces.dart';

class HomeJamCard extends ConsumerWidget {
  const HomeJamCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jam = ref.watch(jamControllerProvider);
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final accent = dark ? const Color(0xFFFF568A) : homeActionColor(context);

    return Padding(
      padding: AppSpacing.horizontalLg,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: dark
                  ? const [
                      Color(0xB078293F),
                      Color(0xD748244A),
                      Color(0xEE25283E),
                    ]
                  : const [
                      Color(0xFFF4E4FA),
                      Color(0xFFF9DCE9),
                      Color(0xFFE9DDF8),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scaled = MediaQuery.textScalerOf(context).scale(14);
              final wide = constraints.maxWidth >= scaled * 21;
              return Stack(
                children: [
                  if (wide)
                    PositionedDirectional(
                      end: -10,
                      top: 0,
                      bottom: 0,
                      width: constraints.maxWidth * 0.4,
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _JamRecord(dark: dark)),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Musii Jam',
                            style: TextStyle(
                              color: CupertinoColors.label.resolveFrom(context),
                              height: 1.08,
                              fontSize: 30,
                              letterSpacing: -0.9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * (wide ? 0.55 : 1),
                          ),
                          child: const Text(
                            'Listen together with friends.',
                            style: TextStyle(fontSize: 16, height: 1.18),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (jam == null)
                          Text(
                            'Jam is unavailable on this build.',
                            style: TextStyle(
                              color: homeSecondaryColor(context),
                            ),
                          )
                        else
                          ListenableBuilder(
                            listenable: jam,
                            builder: (context, _) {
                              final status = jam.joined
                                  ? switch (jam.connection) {
                                      JamConnection.connected =>
                                        jam.host
                                            ? 'You’re hosting a Jam'
                                            : 'You’re in a Jam',
                                      JamConnection.connecting =>
                                        'Connecting to Jam…',
                                      JamConnection.reconnecting =>
                                        'Reconnecting to Jam…',
                                      JamConnection.offline =>
                                        'Jam connection is offline',
                                    }
                                  : jam.busy
                                  ? 'Connecting to Jam…'
                                  : jam.message;
                              void open({bool create = false}) =>
                                  showJamSheet(context, jam, create: create);

                              final buttons = [
                                if (jam.joined)
                                  _JamButton(
                                    title: 'Open Jam',
                                    onPressed: open,
                                    primary: true,
                                  )
                                else ...[
                                  _JamButton(
                                    title: 'Start a Jam',
                                    onPressed: jam.busy
                                        ? null
                                        : () => open(create: true),
                                    primary: true,
                                  ),
                                  _JamButton(
                                    title: 'Join a Jam',
                                    onPressed: jam.busy ? null : open,
                                  ),
                                ],
                              ];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (status != null) ...[
                                    Semantics(
                                      liveRegion: true,
                                      child: Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: AppSpacing.xs,
                                        children: [
                                          if (jam.busy && !jam.joined)
                                            const CupertinoActivityIndicator(
                                              radius: 7,
                                            ),
                                          Text(
                                            status,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: homeSecondaryColor(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                  ],
                                  if (wide)
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      children: buttons,
                                    )
                                  else
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var i = 0;
                                          i < buttons.length;
                                          i++
                                        ) ...[
                                          if (i > 0)
                                            const SizedBox(
                                              height: AppSpacing.xs,
                                            ),
                                          buttons[i],
                                        ],
                                      ],
                                    ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _JamButton extends StatelessWidget {
  const _JamButton({required this.title, this.primary = false, this.onPressed});

  final String title;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return CupertinoButton(
      minimumSize: const Size.square(48),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: Opacity(
        opacity: onPressed == null ? 0.55 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: primary
                ? const Color(0xFFC7074D)
                : dark
                ? const Color(0xB830253A)
                : const Color(0xA4FCE2EE),
            border: Border.all(
              color: primary
                  ? const Color(0xFFC7074D)
                  : dark
                  ? const Color(0xBFFADBE6)
                  : homeActionColor(context),
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primary || dark
                    ? CupertinoColors.white
                    : homeActionColor(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JamRecord extends CustomPainter {
  const _JamRecord({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide * 0.49).clamp(0.0, 86.0);
    final center = Offset(size.width * 0.49, size.height * 0.48);
    for (final shift in [radius * 0.36, 0.0]) {
      final disc = center.translate(shift, -shift * 0.17);
      canvas.drawCircle(
        disc,
        radius,
        Paint()
          ..shader = ui.Gradient.linear(
            disc.translate(-radius, radius),
            disc.translate(radius, -radius),
            dark
                ? const [
                    Color(0xB8342554),
                    Color(0xB68B52DB),
                    Color(0xEEFE6CAC),
                    Color(0xC7A61E55),
                  ]
                : const [
                    Color(0xB4F5C6ED),
                    Color(0xB79871DF),
                    Color(0xE8FE86CA),
                    Color(0x9DF6AEDC),
                  ],
            const [0, 0.45, 0.72, 1],
          ),
      );
      final groove = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0x39FFFFFF);
      for (final fraction in [0.53, 0.69, 0.83, 0.94, 0.99]) {
        canvas.drawCircle(disc, radius * fraction, groove);
      }
    }
    canvas.drawCircle(
      center,
      radius * 0.42,
      Paint()..color = const Color(0xFFF42A68),
    );
    const bars = [0.12, 0.28, 0.38, 0.22, 0.12];
    final white = Paint()..color = CupertinoColors.white;
    for (var i = 0; i < bars.length; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center.translate((i - 2) * radius * 0.12, 0),
            width: radius * 0.055,
            height: radius * bars[i],
          ),
          const Radius.circular(2),
        ),
        white,
      );
    }
  }

  @override
  bool shouldRepaint(_JamRecord oldDelegate) => dark != oldDelegate.dark;
}
