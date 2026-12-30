import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart'
    show Material, MaterialType, RangeSlider, RangeValues, SliderTheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/widgets/cupertino_modal_sheet.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/album_artwork.dart';
import '../../lyrics/data/online_lyrics_client.dart';
import '../../lyrics/domain/entities/lyric_model.dart';
import '../../lyrics/presentation/pages/lyrics_sheet.dart';
import '../../lyrics/presentation/widgets/lyrics_artwork_backdrop.dart';
import '../data/jam_chat.dart';
import '../data/jam_controller.dart';
import '../domain/jam_moment.dart';
import '../domain/jam_protocol.dart';

class _Capture {
  const _Capture({
    required this.room,
    required this.member,
    required this.track,
    required this.position,
    required this.entry,
    this.quote,
    this.lyrics,
    this.line,
    this.selectMultiple = false,
  });

  final String room;
  final String member;
  final Track track;
  final int position;
  final String? entry;
  final JamChatQuote? quote;
  final TrackLyrics? lyrics;
  final int? line;
  final bool selectMultiple;

  bool owns(JamController jam) =>
      jam.activeRoomId == room && jam.memberId == member;
}

Future<void> showJamMomentComposer(
  BuildContext context,
  JamController jam, {
  Track? track,
  JamChatQuote? reply,
  TrackLyrics? lyrics,
  int? line,
  bool selectMultiple = false,
}) {
  final active = jam.currentMomentTrack;
  final room = jam.activeRoomId;
  final member = jam.memberId;
  final song = track ?? active;
  if (room == null ||
      member == null ||
      song == null ||
      !jam.chat.canShareMoment ||
      !JamEntry.canPick(song)) {
    return Future.value();
  }
  final current = active?.youtubeVideoId == song.youtubeVideoId;
  final frozenTrack = current
      ? song.copyWith(durationMs: active!.durationMs)
      : song;
  final capture = _Capture(
    room: room,
    member: member,
    track: frozenTrack,
    position: current ? jam.positionMs : 0,
    entry: current ? jam.playbackAnchor?.entryId : null,
    quote: reply,
    lyrics: lyrics,
    line: line,
    selectMultiple: selectMultiple,
  );
  final providers = ProviderScope.containerOf(context, listen: false);
  return showCupertinoModalSheet(
    context: context,
    semanticsDismissible: true,
    builder: (_) => UncontrolledProviderScope(
      container: providers,
      child: _MomentComposer(jam, capture),
    ),
  );
}

typedef _Selection = ({
  int start,
  int? end,
  bool includeLyrics,
  bool lyricsOnly,
  TrackLyrics? document,
  List<int> indices,
});

final _draftProvider = NotifierProvider.autoDispose
    .family<_MomentDraft, _Selection, _Capture>(_MomentDraft.new);

class _MomentDraft extends Notifier<_Selection> {
  _MomentDraft(this.capture);

  final _Capture capture;

  @override
  _Selection build() {
    final duration = capture.track.durationMs;
    final start = capture.position
        .clamp(0, duration > 0 ? duration - 1 : 7199999)
        .toInt();
    final lyrics = capture.lyrics;
    final line = capture.line;
    if (lyrics != null && line != null && !capture.selectMultiple) {
      return _fromLyrics(lyrics, [line], start, duration);
    }
    return (
      start: start,
      end: null,
      includeLyrics: true,
      lyricsOnly: false,
      document: null,
      indices: const [],
    );
  }

  void setTime(int start, int? end) {
    final manual = state.document?.isSynchronized == false;
    state = (
      start: start,
      end: end,
      includeLyrics: state.includeLyrics,
      lyricsOnly: false,
      document: manual ? state.document : null,
      indices: manual ? state.indices : const [],
    );
  }

  void include(bool enabled) {
    state = (
      start: state.start,
      end: state.end,
      includeLyrics: enabled,
      lyricsOnly: enabled && state.lyricsOnly,
      document: state.document,
      indices: state.indices,
    );
  }

  void lyricsOnly(bool enabled) {
    state = (
      start: state.start,
      end: state.end,
      includeLyrics: true,
      lyricsOnly: enabled,
      document: state.document,
      indices: state.indices,
    );
  }

  void select(TrackLyrics lyrics, List<int> indices, int duration) {
    state = _fromLyrics(
      lyrics,
      List.unmodifiable(indices),
      state.start,
      duration,
      manualEnd: state.end,
    );
  }

  static _Selection _fromLyrics(
    TrackLyrics lyrics,
    List<int> indices,
    int position,
    int duration, {
    int? manualEnd,
  }) {
    final start = lyrics.isSynchronized
        ? jamMomentLines(lyrics)[indices.first].timestampMs
              .clamp(0, duration > 0 ? duration - 1 : 7199999)
              .toInt()
        : position;
    final end = lyrics.isSynchronized
        ? jamLyricEnd(lyrics.lines, indices.last, duration)
        : manualEnd;
    return (
      start: start,
      end: end != null && end > start ? end : null,
      includeLyrics: true,
      lyricsOnly: false,
      document: lyrics,
      indices: indices,
    );
  }
}

class _MomentComposer extends ConsumerStatefulWidget {
  const _MomentComposer(this.jam, this.capture);

  final JamController jam;
  final _Capture capture;

  @override
  ConsumerState<_MomentComposer> createState() => _MomentComposerState();
}

class _MomentComposerState extends ConsumerState<_MomentComposer> {
  late final _provider = _draftProvider(widget.capture);
  late final _caption = TextEditingController()..addListener(_captionChanged);
  late LyricSource? _source =
      widget.capture.lyrics?.source ??
      (widget.capture.entry == null
          ? null
          : ref.read(lyricsSourceSelectionProvider));
  late bool _selecting = widget.capture.selectMultiple;
  JamChatPending? _submission;
  bool _edited = false;
  bool _discardPrompt = false;
  bool _multipleWithoutEnd = false;
  String? _notice;
  TrackLyrics? _cachedLyrics;
  List<LyricLine> _cachedLines = const [];

  JamChat get _chat => widget.jam.chat;
  _MomentDraft get _draft => ref.read(_provider.notifier);

  @override
  void initState() {
    super.initState();
    _chat.addListener(_chatChanged);
  }

  @override
  void dispose() {
    _chat.removeListener(_chatChanged);
    _caption.dispose();
    super.dispose();
  }

  void _chatChanged() {
    if (!mounted) return;
    if (_submission != null &&
        _chat.pending == null &&
        widget.capture.owns(widget.jam)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
      });
    } else {
      setState(() {});
    }
  }

  void _captionChanged() => setState(() => _edited = true);

  Future<void> _close() async {
    if (_selecting) {
      setState(() => _selecting = false);
      return;
    }
    if (_discardPrompt) return;
    if (_edited && _submission == null) {
      _discardPrompt = true;
      final discard = await _confirm(
        context,
        'Discard this moment?',
        'Your changes will be lost.',
        'Discard',
        destructive: true,
      );
      _discardPrompt = false;
      if (!discard || !mounted) return;
    }
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
  }

  void _setTime(int start, int? end) {
    final cleared = ref.read(_provider).document?.isSynchronized == true;
    _draft.setTime(start, end);
    setState(() {
      _edited = true;
      _notice = cleared ? 'Using lyrics at the new timestamp.' : null;
      _multipleWithoutEnd = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final capture = widget.capture;
    final state = ref.watch(_provider);
    final playback = ref.watch(lyricsPlaybackItemProvider);
    if (capture.entry != null &&
        playback.trackId == capture.track.id &&
        playback.itemId == capture.entry) {
      _source = ref.watch(lyricsSourceSelectionProvider);
    }
    final durationResult = capture.track.durationMs > 0
        ? AsyncData(capture.track)
        : ref.watch(_durationProvider((widget.jam, capture.track)));
    final track = durationResult.value ?? capture.track;
    final request = (track: lyricsTrack(track), source: _source);
    final result = ref.watch(resolvedLyricsProvider(request));
    final lyrics = result.value;
    final selectionValid =
        lyrics != null &&
        lyrics == state.document &&
        lyrics.rawText == state.document?.rawText;
    final staleSelection = state.document != null && !selectionValid;
    final shareable =
        lyrics != null && lyrics.hasLyrics && jamCanShareLyrics(lyrics.source);
    final duration = track.durationMs;
    final int? active = shareable && lyrics.isSynchronized && !staleSelection
        ? jamLyricAt(lyrics, state.start, duration)
        : null;
    if (!identical(lyrics, _cachedLyrics)) {
      _cachedLyrics = lyrics;
      _cachedLines = lyrics == null ? const [] : jamMomentLines(lyrics);
    }
    final lines = _cachedLines;
    final selected = selectionValid
        ? state.indices
        : active == null
        ? const <int>[]
        : [active];
    final excerpt = state.includeLyrics && shareable && selected.isNotEmpty
        ? JamMomentLyrics(
            lyrics.source,
            lyrics.isSynchronized,
            selected.map((i) => lines[i].text),
          )
        : null;
    final validExcerpt =
        excerpt?.valid == true &&
            lines.where((line) => line.text.trim().isNotEmpty).length >
                selected.length
        ? excerpt
        : null;
    final lyricOnly = state.lyricsOnly && validExcerpt != null;
    final end = _multipleWithoutEnd || (state.end != null && staleSelection)
        ? null
        : state.end;
    final rangeInvalid =
        end != null &&
        (end - state.start >
                (validExcerpt?.synchronized == true
                    ? jamMomentMaxLyricIntervalMs
                    : jamMomentMaxSegmentMs) ||
            (validExcerpt?.synchronized != true &&
                end - state.start < jamMomentMinimumSegmentMs));
    final moment = JamMoment(
      track,
      startMs: lyricOnly ? null : state.start,
      endMs: lyricOnly ? null : end,
      lyrics: validExcerpt,
    );
    final owns = capture.owns(widget.jam);
    final submitted = _submission != null;
    final caption = jamChatText(_caption.text);
    final panelTitle = _selecting ? 'Select Lyrics' : 'Share a Moment';
    return PopScope(
      canPop: !_edited && !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: _MomentPanel(
        title: panelTitle,
        track: track,
        onClose: _close,
        child: _selecting && shareable
            ? _LyricSelection(
                key: ValueKey(lyrics),
                lyrics: lyrics,
                lines: lines,
                initial:
                    capture.selectMultiple &&
                        capture.line != null &&
                        lyrics == capture.lyrics &&
                        !_edited
                    ? [capture.line!]
                    : selected,
                onContinue: (indices) {
                  _draft.select(lyrics, indices, duration);
                  setState(() {
                    _selecting = false;
                    _edited = true;
                    _notice = null;
                    _multipleWithoutEnd = false;
                  });
                },
              )
            : ListView(
                key: const PageStorageKey('jam-moment-composer'),
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                children: [
                  JamMomentTrackHeader(track),
                  const SizedBox(height: 16),
                  if (!lyricOnly) ...[
                    CupertinoSlidingSegmentedControl<bool>(
                      groupValue:
                          state.end != null &&
                          !staleSelection &&
                          !_multipleWithoutEnd,
                      children: const {
                        false: Text('Moment'),
                        true: Text('Segment'),
                      },
                      onValueChanged: (segment) {
                        if (segment == null ||
                            !owns ||
                            submitted ||
                            (segment && duration < jamMomentMinimumSegmentMs)) {
                          return;
                        }
                        final start = segment
                            ? state.start.clamp(
                                0,
                                duration - jamMomentMinimumSegmentMs,
                              )
                            : state.start;
                        _setTime(
                          start,
                          segment ? math.min(start + 12000, duration) : null,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    if (duration <= 0)
                      Text(
                        durationResult.hasError
                            ? 'Song duration is unavailable.'
                            : 'Loading song duration…',
                      )
                    else if (end == null)
                      _TimestampControl(
                        position: state.start.clamp(0, duration - 1),
                        duration: duration,
                        onChanged: submitted
                            ? null
                            : (position) => _setTime(position, null),
                      )
                    else
                      _SegmentControl(
                        start: state.start,
                        end: end,
                        duration: duration,
                        onChanged: submitted ? null : _setTime,
                      ),
                  ],
                  if (_notice != null && !submitted) _MomentHint(_notice!),
                  if (!submitted &&
                      (result.isLoading || result.hasError || !shareable)) ...[
                    if (result.isLoading)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: CupertinoActivityIndicator(),
                      )
                    else if (result.hasError) ...[
                      const _MomentHint(
                        'Couldn’t load lyrics. You can still share this moment.',
                      ),
                      CupertinoButton(
                        onPressed: () {
                          ref.invalidate(trackLyricsProvider(track.id));
                          ref.invalidate(onlineLyricsProvider(request));
                        },
                        child: const Text('Retry lyrics'),
                      ),
                    ] else
                      _MomentHint(
                        lyrics?.hasLyrics == true
                            ? 'This lyrics source does not support sharing.'
                            : 'Lyrics unavailable. You can still share this moment.',
                      ),
                  ],
                  if (!submitted && shareable) ...[
                    Row(
                      children: [
                        const Expanded(child: Text('Include Lyrics')),
                        Semantics(
                          label: 'Include Lyrics',
                          child: CupertinoSwitch(
                            value: state.includeLyrics,
                            onChanged: _draft.include,
                          ),
                        ),
                      ],
                    ),
                    if (state.includeLyrics) ...[
                      if (staleSelection)
                        const _MomentHint(
                          'The lyrics changed. Select lines again to include them.',
                        )
                      else if (validExcerpt != null)
                        JamMomentExcerpt(validExcerpt)
                      else if (!lyrics.isSynchronized)
                        const _MomentHint(
                          'Lyrics aren’t synchronized. Select lines manually.',
                        )
                      else if (excerpt != null)
                        const _MomentHint(
                          'This excerpt exceeds the sharing limits.',
                        )
                      else
                        const _MomentHint('No lyrics at this moment'),
                      CupertinoButton(
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          setState(() => _selecting = true);
                        },
                        child: Text(
                          selected.isEmpty ? 'Select Lyrics' : 'Edit Selection',
                        ),
                      ),
                      if (validExcerpt != null && !validExcerpt.synchronized)
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Share lyrics without a timestamp'),
                            ),
                            Semantics(
                              label: 'Share lyrics without a timestamp',
                              child: CupertinoSwitch(
                                value: lyricOnly,
                                onChanged: _draft.lyricsOnly,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ],
                  if (rangeInvalid && !submitted) ...[
                    const _MomentHint(
                      'Adjust the range or share from its start.',
                    ),
                    CupertinoButton(
                      onPressed: () =>
                          setState(() => _multipleWithoutEnd = true),
                      child: const Text('Share start only'),
                    ),
                  ],
                  if (capture.quote case final quote?)
                    _MomentHint('Replying to ${quote.senderName}'),
                  const SizedBox(height: 8),
                  CupertinoTextField(
                    controller: _caption,
                    readOnly: submitted,
                    placeholder: 'Add a message (optional)',
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    padding: const EdgeInsets.all(12),
                  ),
                  if (caption == null)
                    const _MomentHint(
                      'Use up to 500 characters and 2 KiB of plain text.',
                    ),
                  const SizedBox(height: 12),
                  if (!owns)
                    const _MomentHint('This Jam membership has ended.')
                  else if (submitted) ...[
                    if (_chat.feedback case final feedback?)
                      _MomentHint(feedback),
                    if (_chat.canRetry)
                      CupertinoButton.filled(
                        onPressed: _chat.retry,
                        child: const Text('Retry send'),
                      ),
                    if (_chat.canSendWithoutQuote)
                      CupertinoButton.filled(
                        onPressed: () {
                          _chat.sendWithoutQuote();
                          setState(() => _submission = _chat.pending);
                        },
                        child: const Text('Send without reply'),
                      ),
                    if (_chat.pending?.sending == false)
                      CupertinoButton(
                        onPressed: () {
                          _chat.dismiss();
                          Navigator.of(context).pop();
                        },
                        child: const Text('Dismiss'),
                      ),
                  ] else ...[
                    if (_chat.state != JamChatState.ready)
                      const _MomentHint('Room chat is reconnecting.'),
                    CupertinoButton.filled(
                      onPressed:
                          _chat.canShareMoment &&
                              !rangeInvalid &&
                              moment.toJson() != null &&
                              caption != null
                          ? () {
                              if (capture.owns(widget.jam) &&
                                  _chat.submitMoment(
                                    moment,
                                    _caption.text,
                                    capture.quote,
                                  )) {
                                setState(() => _submission = _chat.pending);
                              }
                            }
                          : null,
                      child: const Text('Share to Jam'),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

final _durationProvider = FutureProvider.autoDispose
    .family<Track, (JamController, Track)>((ref, input) async {
      final payload = await input.$1.prepareChatSong(input.$2);
      if (payload == null) throw StateError('No song duration');
      return input.$2.copyWith(durationMs: payload['durationMs'] as int);
    }, retry: (_, _) => null);

class _TimestampControl extends StatelessWidget {
  const _TimestampControl({
    required this.position,
    required this.duration,
    this.onChanged,
  });

  final int position;
  final int duration;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          CupertinoButton(
            onPressed: position == 0 || onChanged == null
                ? null
                : () => onChanged!(math.max(0, position - 5000)),
            child: const Text('−5 s'),
          ),
          Text(
            jamMomentTime(position),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
          CupertinoButton(
            onPressed: position >= duration - 1 || onChanged == null
                ? null
                : () => onChanged!(math.min(duration - 1, position + 5000)),
            child: const Text('+5 s'),
          ),
        ],
      ),
      Semantics(
        label: 'Moment timestamp',
        value: jamMomentTime(position),
        increasedValue: jamMomentTime(math.min(duration - 1, position + 1000)),
        decreasedValue: jamMomentTime(math.max(0, position - 1000)),
        onIncrease: onChanged == null || position >= duration - 1
            ? null
            : () => onChanged!(math.min(duration - 1, position + 1000)),
        onDecrease: onChanged == null || position == 0
            ? null
            : () => onChanged!(math.max(0, position - 1000)),
        child: ExcludeSemantics(
          child: SizedBox(
            width: double.infinity,
            child: CupertinoSlider(
              value: position.toDouble(),
              max: math.max(1, duration - 1).toDouble(),
              onChanged: onChanged == null || duration == 1
                  ? null
                  : (value) => onChanged!(value.round()),
            ),
          ),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [const Text('0:00'), Text(jamMomentTime(duration))],
      ),
    ],
  );
}

class _SegmentControl extends StatelessWidget {
  const _SegmentControl({
    required this.start,
    required this.end,
    required this.duration,
    this.onChanged,
  });

  final int start;
  final int end;
  final int duration;
  final void Function(int, int)? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          Text('Start ${jamMomentTime(start)}'),
          Text('End ${jamMomentTime(end)}'),
          Text(
            '${((end - start) / 1000).toStringAsFixed((end - start) % 1000 == 0 ? 0 : 1)} s',
          ),
        ],
      ),
      Material(
        type: MaterialType.transparency,
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: CupertinoTheme.of(context).primaryColor,
            thumbColor: CupertinoTheme.of(context).primaryColor,
            inactiveTrackColor: CupertinoColors.systemGrey.resolveFrom(context),
          ),
          child: RangeSlider(
            values: RangeValues(
              start.clamp(0, duration).toDouble(),
              end.clamp(0, duration).toDouble(),
            ),
            max: duration.toDouble(),
            semanticFormatterCallback: (value) => jamMomentTime(value.round()),
            onChanged: onChanged == null || duration < jamMomentMinimumSegmentMs
                ? null
                : (values) {
                    final movedStart =
                        (values.start - start).abs() >=
                        (values.end - end).abs();
                    final nextStart = values.start.round();
                    final nextEnd = values.end.round();
                    if (movedStart) {
                      final fixedEnd = math.max(
                        jamMomentMinimumSegmentMs,
                        nextEnd,
                      );
                      onChanged!(
                        nextStart.clamp(
                          math.max(0, fixedEnd - jamMomentMaxSegmentMs),
                          fixedEnd - jamMomentMinimumSegmentMs,
                        ),
                        fixedEnd,
                      );
                    } else {
                      final fixedStart = math.min(
                        nextStart,
                        duration - jamMomentMinimumSegmentMs,
                      );
                      onChanged!(
                        fixedStart,
                        nextEnd.clamp(
                          fixedStart + jamMomentMinimumSegmentMs,
                          math.min(
                            duration,
                            fixedStart + jamMomentMaxSegmentMs,
                          ),
                        ),
                      );
                    }
                  },
          ),
        ),
      ),
    ],
  );
}

class _LyricSelection extends StatefulWidget {
  const _LyricSelection({
    super.key,
    required this.lyrics,
    required this.lines,
    required this.initial,
    required this.onContinue,
  });

  final TrackLyrics lyrics;
  final List<LyricLine> lines;
  final List<int> initial;
  final ValueChanged<List<int>> onContinue;

  @override
  State<_LyricSelection> createState() => _LyricSelectionState();
}

class _LyricSelectionState extends State<_LyricSelection> {
  late List<int> _selected = widget.initial;
  String? _notice;

  JamMomentLyrics _excerpt(List<int> indices) => JamMomentLyrics(
    widget.lyrics.source,
    widget.lyrics.isSynchronized,
    indices.map((i) => widget.lines[i].text),
  );

  bool _valid(List<int> indices) =>
      _excerpt(indices).valid &&
      widget.lines.where((line) => line.text.trim().isNotEmpty).length >
          indices.length;

  void _toggle(int index) {
    final next = jamChangeLyricSelection(widget.lines, _selected, index);
    setState(() {
      if (next == null) {
        _notice = _selected.length == jamMomentMaxLyricLines
            ? 'Up to four consecutive lines can be shared.'
            : 'Select adjacent lines or deselect an end of the selection.';
      } else if (next.isNotEmpty && !_valid(next)) {
        _notice = 'This excerpt exceeds the sharing limits.';
      } else {
        _selected = next;
        _notice = null;
      }
    });
  }

  Widget _row(BuildContext context, int index) {
    final line = widget.lines[index];
    if (line.text.trim().isEmpty) return const SizedBox(height: 8);
    final selected = _selected.contains(index);
    final accent = CupertinoTheme.of(context).primaryColor;
    return Semantics(
      selected: selected,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: .17)
              : CupertinoColors.tertiarySystemFill.resolveFrom(context),
          borderRadius: BorderRadius.circular(10),
        ),
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          onPressed: () => _toggle(index),
          child: Row(
            children: [
              if (widget.lyrics.isSynchronized) ...[
                Text(jamMomentTime(math.max(0, line.timestampMs))),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  line.text,
                  style: TextStyle(
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final anchor = widget.initial.firstOrNull ?? 0;
    const center = ValueKey('jam-moment-lyric-selection');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              center: center,
              slivers: [
                if (anchor > 0)
                  SliverList.builder(
                    itemCount: anchor,
                    itemBuilder: (context, index) =>
                        _row(context, anchor - index - 1),
                  ),
                SliverList.builder(
                  key: center,
                  itemCount: widget.lines.length - anchor,
                  itemBuilder: (context, index) =>
                      _row(context, anchor + index),
                ),
              ],
            ),
          ),
          if (_notice != null) _MomentHint(_notice!),
          Wrap(
            spacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  '${_selected.length} of $jamMomentMaxLyricLines selected',
                ),
              ),
              CupertinoButton.filled(
                onPressed: _valid(_selected)
                    ? () => widget.onContinue(_selected)
                    : null,
                child: const Text('Continue'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class JamMomentTrackHeader extends StatelessWidget {
  const JamMomentTrackHeader(this.track, {super.key, this.detail});

  final Track track;
  final String? detail;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AlbumArtwork(
        size: 48,
        borderRadius: 8,
        artworkPath: track.artworkPath,
        artworkUrl: track.artworkUrl,
        title: track.title,
        artist: track.artistName,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (track.artistName case final artist?)
              Text(
                artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            if (detail case final text?)
              Text(text, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    ],
  );
}

class JamMomentExcerpt extends StatelessWidget {
  const JamMomentExcerpt(this.lyrics, {super.key});

  final JamMomentLyrics lyrics;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      border: BorderDirectional(
        start: BorderSide(
          color: CupertinoTheme.of(context).primaryColor,
          width: 2,
        ),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!lyrics.synchronized)
          const Text(
            'Manually selected lyrics',
            style: TextStyle(fontSize: 12),
          ),
        for (final line in lyrics.lines) Text(line),
      ],
    ),
  );
}

class _MomentHint extends StatelessWidget {
  const _MomentHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          color: CupertinoColors.secondaryLabel.resolveFrom(context),
        ),
      ),
    ),
  );
}

class _MomentPanel extends StatelessWidget {
  const _MomentPanel({
    required this.title,
    required this.track,
    required this.onClose,
    required this.child,
  });

  final String title;
  final Track track;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 580,
          maxHeight: math.max(
            0,
            media.size.height -
                media.viewInsets.bottom -
                media.padding.top -
                18,
          ),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: ColoredBox(
            color: CupertinoColors.systemBackground.resolveFrom(context),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: dark ? .62 : .13,
                    child: LyricsArtworkBackdrop(
                      track: track,
                      thumbnailSize: 48,
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: DefaultTextStyle(
                    style: CupertinoTheme.of(context).textTheme.textStyle,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragEnd: (details) {
                            if ((details.primaryVelocity ?? 0) > 180) onClose();
                          },
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 5,
                              margin: const EdgeInsets.only(top: 8),
                              decoration: BoxDecoration(
                                color: CupertinoColors.systemGrey,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 20,
                            end: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              CupertinoButton(
                                onPressed: onClose,
                                child: const Icon(
                                  CupertinoIcons.xmark,
                                  semanticLabel: 'Close',
                                ),
                              ),
                            ],
                          ),
                        ),
                        Flexible(child: child),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String body,
  String action, {
  bool destructive = false,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (dialog) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: destructive,
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<void> showJamMomentActions(
  BuildContext context,
  JamController jam,
  JamChatMessage message,
) {
  final providers = ProviderScope.containerOf(context, listen: false);
  final room = jam.activeRoomId;
  final member = jam.memberId;
  if (message.moment == null ||
      room == null ||
      member == null ||
      jam.chat.serverTime >= message.expiresAt) {
    return Future.value();
  }
  return showCupertinoModalSheet(
    context: context,
    semanticsDismissible: true,
    builder: (_) => UncontrolledProviderScope(
      container: providers,
      child: _MomentActions(jam, message, room, member),
    ),
  );
}

class _MomentActions extends ConsumerStatefulWidget {
  const _MomentActions(this.jam, this.message, this.room, this.member);

  final JamController jam;
  final JamChatMessage message;
  final String room;
  final String member;

  @override
  ConsumerState<_MomentActions> createState() => _MomentActionsState();
}

class _MomentActionsState extends ConsumerState<_MomentActions> {
  late final _updates = Listenable.merge([widget.jam, widget.jam.chat]);
  bool _working = false;
  String? _error;

  bool get _valid =>
      widget.room == widget.jam.activeRoomId &&
      widget.member == widget.jam.memberId &&
      widget.jam.chat.serverTime < widget.message.expiresAt;

  Future<void> _perform(JamMomentAction action) async {
    if (!_valid || _working) return;
    final jam = widget.jam;
    final confirms =
        action == JamMomentAction.jump || action == JamMomentAction.now;
    final revision = confirms ? jam.snapshot?.playbackRevision : null;
    final entry = confirms ? jam.playbackAnchor?.entryId : null;
    setState(() {
      _working = true;
      _error = null;
    });
    final moment = widget.message.moment!;
    final confirmed =
        !confirms ||
        await _confirm(
          context,
          action == JamMomentAction.jump
              ? 'Jump to ${jamMomentTime(moment.startMs!)}?'
              : 'Play ${moment.track.title} now?',
          action == JamMomentAction.jump
              ? 'This will seek playback for everyone in the Jam.'
              : 'This will change playback for everyone in the Jam.',
          action == JamMomentAction.jump ? 'Jump to Moment' : 'Play Now',
        );
    if (!mounted) return;
    if (confirmed && _valid) {
      final code = await jam.useMoment(
        widget.message,
        action,
        expectedEntryId: entry,
        expectedRevision: revision,
      );
      if (!mounted) return;
      if (code == null && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
        return;
      }
      _error = jamStatusMessage(code);
    }
    setState(() => _working = false);
  }

  Future<void> _save(Track track, bool saved) async {
    if (!_valid || _working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final repository = ref.read(favoriteRepositoryProvider);
      if (!saved) {
        await ref.read(youtubeMusicRepositoryProvider).saveTracks([
          track,
        ], preserveExisting: true);
      }
      if (_valid) await repository.setFavorite(track.id, !saved);
    } catch (_) {
      _error = 'Couldn’t update saved songs.';
    }
    if (mounted) setState(() => _working = false);
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.message.moment!;
    final song = moment.track;
    final favorite = ref.watch(isTrackFavoriteProvider(song.id));
    return AnimatedBuilder(
      animation: _updates,
      builder: (context, _) => _MomentPanel(
        title: 'Shared Moment',
        track: song,
        onClose: () => Navigator.pop(context),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          children: [
            if (!_valid)
              const _MomentHint('This moment is no longer available.')
            else ...[
              JamMomentTrackHeader(song, detail: moment.label),
              if (moment.lyrics case final lyrics?) JamMomentExcerpt(lyrics),
              if (widget.message.body.isNotEmpty) Text(widget.message.body),
              for (final (action, label, icon) in [
                (JamMomentAction.jump, 'Jump to Moment', CupertinoIcons.clock),
                (JamMomentAction.now, 'Play Now', CupertinoIcons.play),
                (JamMomentAction.next, 'Play Next', CupertinoIcons.text_insert),
                (
                  JamMomentAction.append,
                  'Add to Queue',
                  CupertinoIcons.text_badge_plus,
                ),
              ])
                if (widget.jam.canUseMoment(widget.message, action))
                  _MomentActionRow(
                    label,
                    icon,
                    _working ? null : () => _perform(action),
                  ),
              _MomentActionRow(
                'View Lyrics',
                CupertinoIcons.quote_bubble,
                _working
                    ? null
                    : () {
                        if (_valid) {
                          showLyricsSheet(
                            context,
                            song,
                            initialPosition: moment.startMs,
                            readOnly:
                                widget.jam.playbackAnchor?.videoId !=
                                song.youtubeVideoId,
                          );
                        }
                      },
              ),
              if (favorite.value case final saved?)
                _MomentActionRow(
                  saved ? 'Remove from Favorites' : 'Save Song',
                  saved ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  _working ? null : () => _save(song, saved),
                ),
              if (_working) const CupertinoActivityIndicator(),
              if (_error case final error?) _MomentHint(error),
            ],
          ],
        ),
      ),
    );
  }
}

class _MomentActionRow extends StatelessWidget {
  const _MomentActionRow(this.label, this.icon, this.action);

  final String label;
  final IconData icon;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(vertical: 8),
    onPressed: action,
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(label)),
        const Icon(CupertinoIcons.chevron_forward, size: 14),
      ],
    ),
  );
}
