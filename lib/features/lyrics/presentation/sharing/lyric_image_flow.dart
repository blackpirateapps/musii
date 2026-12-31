import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../../data/lyric_image_export.dart';
import '../../domain/entities/lyric_image_options.dart';
import '../../domain/services/lyric_image_selection.dart';
import 'lyric_card.dart';
import 'lyric_image_controls.dart';

final lyricImageExporterProvider = Provider<LyricImageExporter>(
  (ref) => LyricImageExporter(fileSystem: ref.watch(appFileSystemProvider)),
);

class LyricImageFlow extends ConsumerStatefulWidget {
  const LyricImageFlow({
    super.key,
    required this.selection,
    required this.policy,
    required this.sourceValid,
    required this.verifySource,
    required this.onCancel,
  });

  final LyricImageSelection selection;
  final LyricImagePolicy policy;
  final bool sourceValid;
  final bool Function() verifySource;
  final VoidCallback onCancel;

  @override
  ConsumerState<LyricImageFlow> createState() => _LyricImageFlowState();
}

class _LyricImageFlowState extends ConsumerState<LyricImageFlow> {
  static const _detail = Color(0xffddd4da);
  static const _sourceChanged =
      'These lyrics have changed. Return to Lyrics to start again.';

  late final _initialIndex =
      Iterable<int>.generate(widget.selection.snapshot.rows.length)
          .where(widget.selection.contains)
          .firstOrNull ??
      0;
  final _selectionScroll = ScrollController();
  LyricImageOptions _options = const LyricImageOptions();
  LyricImageExcerpt? _excerpt;
  LyricCardAssets? _assets;
  LyricCardAssets? _capturedAssets;
  Future<LyricCardAssets>? _artworkLoad;
  LyricCard? _card;
  String? _feedback;
  String? _exportFeedback;
  bool _confirmed = false;
  bool _confirmedArtwork = false;
  bool _opening = false;
  bool _busy = false;
  Future<void> _preferenceWrite = Future.value();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final track = widget.selection.snapshot.track;
    if (_artworkLoad != null || !widget.policy.allowsArtwork(track)) return;
    _artworkLoad =
        LyricCardAssets.load(
          track.artworkPath,
          createLocalImageConfiguration(context),
        ).then((assets) {
          if (!mounted) {
            assets.dispose();
            return LyricCardAssets.fallback;
          }
          return _capturedAssets = assets;
        });
  }

  @override
  void dispose() {
    _selectionScroll.dispose();
    _card?.dispose();
    _capturedAssets?.dispose();
    super.dispose();
  }

  void _back() {
    if (_busy || _opening) return;
    if (_excerpt != null) {
      setState(() {
        _excerpt = null;
        _card?.dispose();
        _card = null;
        _exportFeedback = null;
      });
    } else {
      widget.onCancel();
    }
  }

  void _toggle(int index) {
    setState(() {
      final changed = widget.selection.toggle(index, widget.policy);
      _feedback = switch (changed) {
        LyricImageSelectionChange.changed => null,
        LyricImageSelectionChange.excluded =>
          'That range includes a line that can’t be shared.',
        LyricImageSelectionChange.limit =>
          'That range is too long. Select fewer lines.',
      };
      if (changed == LyricImageSelectionChange.changed) {
        unawaited(HapticFeedback.selectionClick());
      }
    });
  }

  Future<void> _continue() async {
    if (_opening || !widget.verifySource() || widget.selection.count == 0) {
      return;
    }
    setState(() => _opening = true);
    try {
      final snapshot = widget.selection.snapshot;
      final requiresConfirmation =
          widget.policy.source(snapshot.source) ==
          LyricImageEligibility.library;
      final artwork = widget.policy.allowsArtwork(snapshot.track);
      if (!_confirmed && (requiresConfirmation || artwork)) {
        final consent = await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(
              requiresConfirmation
                  ? 'Confirm Sharing Rights'
                  : 'Include Album Artwork?',
            ),
            content: Text(switch ((requiresConfirmation, artwork)) {
              (true, true) => 'Continue only if you have permission to share these lyrics. Include the album artwork only if you also have permission to share it.',
              (true, false) =>
                'Continue only if you have permission to share these lyrics.',
              _ => 'Include the album artwork only if you have permission to share it.',
            }),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context, false),
                isDefaultAction: true,
                child: Text(artwork ? 'Use Lyrics Only' : 'I Have Permission'),
              ),
              if (artwork)
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Use Lyrics and Artwork'),
                ),
            ],
          ),
        );
        if (consent == null || !mounted) return;
        _confirmed = true;
        _confirmedArtwork = consent;
      }
      if (!widget.verifySource()) return;
      final excerpt = widget.selection.excerpt(
        widget.policy,
        confirmed: _confirmed,
      );
      if (excerpt == null) return;
      final needsAssets = _assets == null;
      final locale = Localizations.localeOf(context);
      setState(() => _excerpt = excerpt);
      if (needsAssets) {
        final preferences = _loadOptions();
        final assets = _confirmedArtwork && _artworkLoad != null
            ? await _artworkLoad!
            : LyricCardAssets.fallback;
        final options = await preferences;
        if (!mounted) return;
        _assets = assets;
        _options = options;
        if (_options.style == LyricImageStyle.artwork &&
            assets.artwork == null) {
          _options = _options.copyWith(style: LyricImageStyle.gradient);
        }
      }
      if (widget.verifySource()) _layout(locale);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<LyricImageOptions> _loadOptions() async {
    try {
      final raw = await ref
          .read(settingsRepositoryProvider)
          .getLyricImageOptions()
          .timeout(const Duration(seconds: 2));
      return LyricImageOptions.decode(raw);
    } catch (_) {
      return const LyricImageOptions();
    }
  }

  void _layout(Locale locale) {
    final previous = _card;
    _card = null;
    try {
      _card = LyricCard.layout(
        LyricCardSpec(_excerpt!, _options, _assets!, locale),
      );
      _exportFeedback = _card == null
          ? 'This excerpt doesn’t fit. Choose a taller format or select fewer lines.'
          : null;
    } on LyricCardCreditsDoNotFit {
      _exportFeedback = 'The full song title and artist don’t fit. Try a taller format or hide the album thumbnail.';
    } catch (_) {
      _exportFeedback =
          'Couldn’t prepare the card. Change a setting to try again.';
    } finally {
      previous?.dispose();
    }
  }

  void _update(LyricImageOptions options) {
    if (_busy || _opening || _assets == null || !widget.verifySource()) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _options = options;
      _layout(Localizations.localeOf(context));
    });
    try {
      final settings = ref.read(settingsRepositoryProvider);
      final value = options.encode();
      _preferenceWrite = _preferenceWrite
          .then((_) => settings.setLyricImageOptions(value))
          .onError((_, _) {});
    } catch (_) {
      // The draft still works when preference storage is unavailable.
    }
  }

  Future<void> _export(LyricImageDestination destination) async {
    final card = _card;
    if (_busy ||
        _opening ||
        card == null ||
        !widget.verifySource() ||
        widget.selection.excerpt(widget.policy, confirmed: _confirmed) ==
            null) {
      return;
    }
    setState(() {
      _busy = true;
      _exportFeedback = null;
    });
    final result = await ref
        .read(lyricImageExporterProvider)
        .export(
          destination: destination,
          stillAllowed: () =>
              mounted &&
              widget.verifySource() &&
              widget.selection.excerpt(widget.policy, confirmed: _confirmed) !=
                  null,
          render: card.encodePng,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _exportFeedback =
          result.failureOrNull?.message ??
          (destination == LyricImageDestination.save &&
                  result.dataOrNull == true
              ? 'Saved to Pictures/Musii.'
              : null);
    });
  }

  Color get _accent => CupertinoTheme.of(context).primaryColor;
  Color get _onAccent => CupertinoTheme.of(context).primaryContrastingColor;

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: IndexedStack(
      index: _excerpt == null ? 0 : 1,
      sizing: StackFit.expand,
      children: [
        _selection(),
        if (_excerpt != null) _preview() else const SizedBox.shrink(),
      ],
    ),
  );

  Widget _toolbar(String title, {required bool preview}) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 2, 16, 8),
    child: Row(
      children: [
        if (preview) ...[
          _toolbarButton(
            CupertinoIcons.chevron_back,
            'Back to Selection',
            _back,
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                color: CupertinoColors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _toolbarButton(
          CupertinoIcons.xmark,
          'Close lyrics sharing',
          widget.onCancel,
        ),
      ],
    ),
  );

  Widget _toolbarButton(IconData icon, String label, VoidCallback onPressed) =>
      CupertinoButton(
        minimumSize: const Size.square(44),
        padding: EdgeInsets.zero,
        onPressed: _busy || _opening ? null : onPressed,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0x24ffffff),
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: 32,
            child: Icon(
              icon,
              semanticLabel: label,
              color: CupertinoColors.white,
              size: 17,
            ),
          ),
        ),
      );

  Widget _selection() {
    final footer = _footer(
      message: !widget.sourceValid ? _sourceChanged : _feedback,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            '${widget.selection.count} of ${widget.policy.maxLines} lines selected',
            style: const TextStyle(color: CupertinoColors.white, fontSize: 15),
          ),
        ),
        const SizedBox(height: 10),
        _action(
          'Continue',
          icon: CupertinoIcons.chevron_forward,
          iconAfter: true,
          primary: true,
          onPressed:
              !widget.sourceValid || widget.selection.count == 0 || _opening
              ? null
              : _continue,
        ),
      ],
    );
    return Column(
      children: [
        _toolbar('Select Lyrics', preview: false),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
              if (constraints.maxHeight < 168 * textScale) {
                final rows = widget.selection.snapshot.rows;
                return ListView.builder(
                  key: const ValueKey('image-share-selection-list'),
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  itemCount: rows.length + 1,
                  itemBuilder: (context, index) =>
                      index == 0 ? _selectionHeader() : _row(index - 1, rows),
                );
              }
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _selectionHeader(),
                  ),
                  Expanded(child: _selectionList()),
                ],
              );
            },
          ),
        ),
        footer,
      ],
    );
  }

  Widget _selectionHeader() {
    final track = widget.selection.snapshot.track;
    final enabled =
        widget.sourceValid && widget.selection.count > 0 && !_opening;
    return Padding(
      padding: const EdgeInsets.fromLTRB(7, 5, 3, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AlbumArtwork(
                artworkPath: track.artworkPath,
                artworkUrl: track.artworkUrl,
                title: track.title,
                artist: track.artistName,
                size: 54,
                borderRadius: 10,
                showPlaceholderWhileLoading: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (track.artistName case final String artist
                        when artist.trim().isNotEmpty)
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _detail, fontSize: 15),
                      ),
                  ],
                ),
              ),
              CupertinoButton(
                minimumSize: const Size.square(44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: !enabled
                    ? null
                    : () {
                        unawaited(HapticFeedback.selectionClick());
                        setState(() {
                          widget.selection.clear();
                          _feedback = null;
                        });
                      },
                child: Text(
                  'Clear',
                  semanticsLabel: 'Clear selection',
                  style: TextStyle(
                    color: enabled ? _accent : _detail.withValues(alpha: 0.50),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Choose up to ${widget.policy.maxLines} consecutive lines',
            style: const TextStyle(color: _detail, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _selectionList() {
    final rows = widget.selection.snapshot.rows;
    const center = ValueKey('image-share-selection-center');
    const padding = EdgeInsets.symmetric(horizontal: 14);
    return LayoutBuilder(
      builder: (context, constraints) => CustomScrollView(
        key: const ValueKey('image-share-selection-list'),
        controller: _selectionScroll,
        center: center,
        anchor: constraints.maxHeight == 0
            ? 0
            : math.min(0.36, _initialIndex * 44 / constraints.maxHeight),
        slivers: [
          SliverPadding(
            padding: padding,
            sliver: SliverList.builder(
              itemCount: _initialIndex,
              itemBuilder: (_, offset) =>
                  _row(_initialIndex - 1 - offset, rows),
            ),
          ),
          SliverPadding(
            key: center,
            padding: padding,
            sliver: SliverList.builder(
              itemCount: rows.length - _initialIndex,
              itemBuilder: (_, offset) => _row(_initialIndex + offset, rows),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        ],
      ),
    );
  }

  Widget _row(int index, List<LyricImageRow> rows) {
    final row = rows[index];
    if (row.kind == LyricImageRowKind.stanza) return const SizedBox(height: 12);

    final selected = widget.selection.contains(index);
    final joinsPrevious =
        row.stanzaBefore == 0 && widget.selection.contains(index - 1);
    final joinsNext =
        index + 1 < rows.length &&
        rows[index + 1].stanzaBefore == 0 &&
        widget.selection.contains(index + 1);
    return Padding(
      padding: EdgeInsets.only(top: row.stanzaBefore * 10.0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.20) : null,
          borderRadius: BorderRadius.vertical(
            top: joinsPrevious ? Radius.zero : const Radius.circular(14),
            bottom: joinsNext ? Radius.zero : const Radius.circular(14),
          ),
        ),
        child: Semantics(
          selected: selected,
          child: Stack(
            children: [
              CupertinoButton(
                key: ValueKey(('image-share-line', index)),
                onPressed: row.selectable && widget.sourceValid && !_opening
                    ? () => _toggle(index)
                    : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                minimumSize: const Size(44, 44),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.text.trim().isEmpty ? '♪' : row.text,
                        style: TextStyle(
                          color: selected ? CupertinoColors.white : _detail,
                          fontSize: 17,
                          height: 1.22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? _accent : null,
                        border: selected
                            ? null
                            : Border.all(
                                color: const Color(0x99ffffff),
                                width: 1.5,
                              ),
                      ),
                      child: SizedBox.square(
                        dimension: 20,
                        child: selected
                            ? Icon(
                                CupertinoIcons.check_mark,
                                size: 13,
                                color: _onAccent,
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected && joinsNext)
                const PositionedDirectional(
                  start: 16,
                  end: 16,
                  bottom: 0,
                  child: ColoredBox(
                    color: Color(0x26ffffff),
                    child: SizedBox(height: 1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final card = _card;
    final assets = _assets;
    final ready = card != null && widget.sourceValid && !_opening && !_busy;
    return Column(
      children: [
        _toolbar('Share Lyrics', preview: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => ListView(
              key: const PageStorageKey('image-share-preview'),
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              children: [
                if (card != null && widget.sourceValid)
                  _cardPreview(card, constraints.maxHeight)
                else if (_opening)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CupertinoActivityIndicator()),
                  ),
                if (assets != null && widget.sourceValid) ...[
                  const SizedBox(height: 14),
                  LyricImageControls(
                    assets: assets,
                    options: _options,
                    enabled: !_opening && !_busy,
                    onChanged: _update,
                  ),
                ],
              ],
            ),
          ),
        ),
        _footer(
          message: widget.sourceValid ? _exportFeedback : _sourceChanged,
          children: [
            Row(
              children: [
                Expanded(
                  child: _action(
                    'Save',
                    icon: CupertinoIcons.arrow_down_to_line,
                    onPressed: ready
                        ? () => _export(LyricImageDestination.save)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _action(
                    'Share',
                    icon: CupertinoIcons.share,
                    primary: true,
                    busy: _busy,
                    onPressed: ready
                        ? () => _export(LyricImageDestination.share)
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _cardPreview(LyricCard card, double viewportHeight) => LayoutBuilder(
    builder: (context, constraints) {
      final height = (viewportHeight * 0.55).clamp(144.0, 320.0);
      final width = math.min(
        constraints.maxWidth,
        height * card.size.aspectRatio,
      );
      return Center(
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadii.smallRadius,
            border: Border.all(color: const Color(0x33ffffff)),
          ),
          child: ClipRRect(
            borderRadius: AppRadii.smallRadius,
            child: Semantics(
              image: true,
              label:
                  'Lyrics card preview. ${card.size.width.toInt()} by ${card.size.height.toInt()} pixels.',
              child: SizedBox(
                key: const ValueKey('lyric-card-preview'),
                width: width,
                height: width / card.size.aspectRatio,
                child: RepaintBoundary(
                  child: CustomPaint(painter: LyricCardPainter(card)),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _footer({String? message, required List<Widget> children}) =>
      DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0x241d111b),
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          border: Border.fromBorderSide(BorderSide(color: Color(0x29ffffff))),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: const TextStyle(color: _detail, fontSize: 14),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              ...children,
            ],
          ),
        ),
      );

  Widget _action(
    String label, {
    required IconData icon,
    required VoidCallback? onPressed,
    bool primary = false,
    bool iconAfter = false,
    bool busy = false,
  }) {
    final enabled = onPressed != null;
    final foreground = enabled
        ? (primary ? _onAccent : CupertinoColors.white)
        : _detail.withValues(alpha: 0.58);
    return CupertinoButton(
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 48),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: primary && enabled
              ? null
              : primary
              ? _accent.withValues(alpha: 0.17)
              : const Color(0x0dffffff),
          gradient: primary && enabled
              ? LinearGradient(
                  colors: [
                    Color.lerp(_accent, _onAccent, 0.14)!,
                    Color.lerp(_accent, CupertinoColors.black, 0.12)!,
                  ],
                )
              : null,
          border: primary && enabled
              ? null
              : Border.all(color: const Color(0x42ffffff)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!iconAfter) ...[
                  if (busy)
                    CupertinoActivityIndicator(color: foreground)
                  else
                    Icon(icon, size: 20, color: foreground),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 16,
                      fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                if (iconAfter) ...[
                  const SizedBox(width: 8),
                  Icon(icon, size: 16, color: foreground),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
