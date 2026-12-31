import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../data/lyric_image_export.dart';
import '../../domain/entities/lyric_image_options.dart';
import '../../domain/services/lyric_image_selection.dart';
import 'lyric_card.dart';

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
  static const _detail = Color(0xffe0d5e8);
  static const _accent = Color(0xffeccaff);
  static const _selectionColor = Color(0x42c69ce0);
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
    if (_busy || _opening || _assets == null) return;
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

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: CupertinoTheme(
      data: CupertinoTheme.of(context).copyWith(
        brightness: Brightness.dark,
        primaryColor: _accent,
        primaryContrastingColor: const Color(0xff231333),
      ),
      child: IndexedStack(
        index: _excerpt == null ? 0 : 1,
        sizing: StackFit.expand,
        children: [
          _selection(),
          if (_excerpt != null) _preview() else const SizedBox.shrink(),
        ],
      ),
    ),
  );

  Widget _toolbar(String title, {required bool preview}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final large =
            MediaQuery.textScalerOf(context).scale(16) > 23 ||
            constraints.maxWidth < 300;
        final leading = CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(44, 44),
          onPressed: _busy || _opening ? null : _back,
          child: preview
              ? const Icon(
                  CupertinoIcons.chevron_back,
                  semanticLabel: 'Back to Selection',
                )
              : const Text('Cancel'),
        );
        final trailing = preview
            ? CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
                onPressed: _busy || _opening ? null : widget.onCancel,
                child: const Text('Cancel'),
              )
            : CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
                onPressed: widget.selection.count == 0 || _opening
                    ? null
                    : () {
                        unawaited(HapticFeedback.selectionClick());
                        setState(() {
                          widget.selection.clear();
                          _feedback = null;
                        });
                      },
                child: large
                    ? const Icon(
                        CupertinoIcons.clear_circled,
                        semanticLabel: 'Clear selection',
                      )
                    : const Text('Clear'),
              );
        final heading = Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: CupertinoColors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
        return large
            ? Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: leading,
                        ),
                      ),
                      trailing,
                    ],
                  ),
                  heading,
                ],
              )
            : Row(
                children: [
                  leading,
                  Expanded(child: heading),
                  trailing,
                ],
              );
      },
    ),
  );

  Widget _selection() {
    final rows = widget.selection.snapshot.rows;
    final anchor = math.max(0, _initialIndex);
    const center = ValueKey('image-share-selection-center');
    return Column(
      children: [
        _toolbar('Select Lyrics', preview: false),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            widget.selection.snapshot.track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _detail, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            key: const ValueKey('image-share-selection-list'),
            controller: _selectionScroll,
            center: center,
            anchor: anchor == 0 ? 0 : 0.36,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverList.builder(
                  itemCount: anchor,
                  itemBuilder: (_, offset) => _row(anchor - 1 - offset, rows),
                ),
              ),
              SliverPadding(
                key: center,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  16,
                ),
                sliver: SliverList.builder(
                  itemCount: rows.length - anchor,
                  itemBuilder: (_, offset) => _row(anchor + offset, rows),
                ),
              ),
            ],
          ),
        ),
        _bar(
          message: !widget.sourceValid
              ? _sourceChanged
              : _feedback ?? 'Select up to ${widget.policy.maxLines} lines',
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                '${widget.selection.count} of ${widget.policy.maxLines} lines',
                style: const TextStyle(color: _detail),
              ),
            ),
            CupertinoButton.filled(
              minimumSize: const Size(44, 44),
              onPressed:
                  !widget.sourceValid || widget.selection.count == 0 || _opening
                  ? null
                  : _continue,
              child: const Text('Continue'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(int index, List<LyricImageRow> rows) {
    final row = rows[index];
    if (row.kind == LyricImageRowKind.stanza) return const SizedBox(height: 14);
    final selected = widget.selection.contains(index);
    return Padding(
      padding: EdgeInsets.only(top: row.stanzaBefore * 10.0),
      child: Semantics(
        selected: selected,
        child: CupertinoButton(
          key: ValueKey(('image-share-line', index)),
          onPressed: row.selectable && !_opening ? () => _toggle(index) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          minimumSize: const Size(44, 44),
          color: selected ? _selectionColor : null,
          disabledColor: CupertinoColors.transparent,
          alignment: AlignmentDirectional.centerStart,
          borderRadius: BorderRadius.circular(13),
          child: Row(
            children: [
              Icon(
                selected
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
                size: 20,
                color: selected ? _accent : _detail,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  row.text.trim().isEmpty ? '♪' : row.text,
                  style: TextStyle(
                    color: selected ? CupertinoColors.white : _detail,
                    fontSize: 18,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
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
    final ready = card != null && widget.sourceValid && !_opening && !_busy;
    return Column(
      children: [
        _toolbar('Share Lyrics', preview: true),
        Expanded(
          child: ListView(
            key: const PageStorageKey('image-share-preview'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              5,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            children: [
              if (card != null && widget.sourceValid)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = math.min(
                      constraints.maxWidth,
                      math.min(360.0, 440 * card.size.aspectRatio),
                    );
                    return Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Semantics(
                          image: true,
                          label:
                              'Lyrics card preview. ${card.size.width.toInt()} by ${card.size.height.toInt()} pixels.',
                          child: SizedBox(
                            key: const ValueKey('lyric-card-preview'),
                            width: width,
                            height: width / card.size.aspectRatio,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: LyricCardPainter(card),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                )
              else if (_opening)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CupertinoActivityIndicator()),
                ),
              if (_assets != null && widget.sourceValid) ...[
                const SizedBox(height: 16),
                _option<LyricImageFormat>(
                  'Format',
                  _options.format,
                  LyricImageFormat.values,
                  (choice) => choice.label,
                  (choice) => _update(_options.copyWith(format: choice)),
                ),
                _option<LyricImageStyle>(
                  'Design',
                  _options.style,
                  [
                    for (final style in LyricImageStyle.values)
                      if (style != LyricImageStyle.artwork ||
                          _assets!.artwork != null)
                        style,
                  ],
                  (choice) => choice.label,
                  (choice) => _update(_options.copyWith(style: choice)),
                ),
                if (_options.style == LyricImageStyle.minimal)
                  _option<bool>(
                    'Appearance',
                    _options.light,
                    [false, true],
                    (choice) => choice ? 'Light' : 'Dark',
                    (choice) => _update(_options.copyWith(light: choice)),
                  )
                else if (_options.style != LyricImageStyle.artwork)
                  _option<LyricImagePalette>(
                    'Palette',
                    _options.palette,
                    LyricImagePalette.values,
                    (choice) => choice.label,
                    (choice) => _update(_options.copyWith(palette: choice)),
                  ),
                _option<bool>(
                  'Album Thumbnail',
                  _options.thumbnail,
                  [true, false],
                  (choice) => choice ? 'Show' : 'Hide',
                  (choice) => _update(_options.copyWith(thumbnail: choice)),
                ),
              ],
            ],
          ),
        ),
        _bar(
          message: widget.sourceValid ? _exportFeedback : _sourceChanged,
          children: [
            CupertinoButton(
              minimumSize: const Size(44, 44),
              onPressed: ready
                  ? () => _export(LyricImageDestination.save)
                  : null,
              child: const Text('Save Image'),
            ),
            CupertinoButton.filled(
              minimumSize: const Size(44, 44),
              onPressed: ready
                  ? () => _export(LyricImageDestination.share)
                  : null,
              child: _busy
                  ? const CupertinoActivityIndicator(color: _accent)
                  : const Text('Share'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _option<T>(
    String name,
    T current,
    List<T> choices,
    String Function(T choice) label,
    ValueChanged<T> select,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: CupertinoButton(
      color: const Color(0x35261d2f),
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      onPressed: _busy || _opening
          ? null
          : () async {
              final picked = await showCupertinoModalPopup<T>(
                context: context,
                builder: (context) => CupertinoActionSheet(
                  title: Text(name),
                  actions: [
                    for (final choice in choices)
                      CupertinoActionSheetAction(
                        isDefaultAction: choice == current,
                        onPressed: () => Navigator.pop(context, choice),
                        child: Text(label(choice)),
                      ),
                  ],
                  cancelButton: CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
              );
              if (picked != null &&
                  mounted &&
                  picked != current &&
                  widget.verifySource()) {
                unawaited(HapticFeedback.selectionClick());
                select(picked);
              }
            },
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(color: CupertinoColors.white),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(label(current), textAlign: TextAlign.end)),
          const SizedBox(width: 8),
          const Icon(CupertinoIcons.chevron_down, size: 14),
        ],
      ),
    ),
  );

  Widget _bar({String? message, required List<Widget> children}) =>
      DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xd9201729),
          border: Border(top: BorderSide(color: Color(0x4de2cdeb), width: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            8,
            AppSpacing.lg,
            4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _detail, fontSize: 14),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      );
}
