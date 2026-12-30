part of 'jam_sheet.dart';

enum _ChatAttachment { library, camera, song, moment }

Future<_ChatAttachment?> _attachmentMenu(
  BuildContext context,
  GlobalKey anchor, {
  required bool photos,
  required bool camera,
  required bool songs,
  required bool moments,
  required bool light,
}) {
  final trigger = anchor.currentContext?.findRenderObject() as RenderBox?;
  if (trigger == null || !trigger.hasSize) return Future.value();
  final position = trigger.localToGlobal(Offset.zero);
  final media = MediaQuery.of(context);
  final width = math.min(206.0, media.size.width - 24);
  final maxHeight = math.max(54.0, position.dy - media.padding.top - 10);
  final label = CupertinoLocalizations.of(context).modalBarrierDismissLabel;
  return showGeneralDialog<_ChatAttachment>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: const Color(0x00000000),
    requestFocus: false,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => Stack(
      children: [
        Positioned(
          left: position.dx.clamp(
            12.0,
            math.max(12.0, media.size.width - width - 12),
          ),
          bottom: media.size.height - position.dy + 6,
          width: width,
          child: _JamSurface(
            light: light,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (songs)
                      _AttachmentOption(
                        icon: CupertinoIcons.music_note,
                        label: 'Share a song',
                        source: _ChatAttachment.song,
                        light: light,
                      ),
                    if (moments)
                      _AttachmentOption(
                        icon: CupertinoIcons.clock,
                        label: 'Share Moment',
                        source: _ChatAttachment.moment,
                        light: light,
                      ),
                    if (photos)
                      _AttachmentOption(
                        icon: CupertinoIcons.photo,
                        label: 'Photo Library',
                        source: _ChatAttachment.library,
                        light: light,
                      ),
                    if (camera)
                      _AttachmentOption(
                        icon: CupertinoIcons.camera,
                        label: 'Camera',
                        source: _ChatAttachment.camera,
                        light: light,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _AttachmentOption extends StatelessWidget {
  const _AttachmentOption({
    required this.icon,
    required this.label,
    required this.source,
    required this.light,
  });

  final IconData icon;
  final String label;
  final _ChatAttachment source;
  final bool light;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    onPressed: () => Navigator.of(context).pop(source),
    child: Row(
      children: [
        Icon(
          icon,
          size: 22,
          color: light ? const Color(0xFF2A2025) : _foreground,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: light
                ? _bodyStyle.copyWith(color: const Color(0xFF2A2025))
                : _bodyStyle,
          ),
        ),
      ],
    ),
  );
}

class _PhotoCircle extends StatelessWidget {
  const _PhotoCircle({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.accent,
    this.light = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? accent;
  final bool light;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    enabled: onPressed != null,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(44),
      onPressed: onPressed,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accent == null
              ? (light ? const Color(0x18000000) : const Color(0x2EFFFFFF))
              : Color.alphaBlend(
                  const Color(0x30000000),
                  accent!.withValues(alpha: onPressed != null ? 1 : .35),
                ),
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(
          dimension: 44,
          child: Icon(
            icon,
            size: 21,
            color: light && accent == null
                ? const Color(0xFF2A2025)
                : _foreground,
          ),
        ),
      ),
    ),
  );
}

class _PhotoClockLabel extends StatelessWidget {
  const _PhotoClockLabel(
    this.label, {
    this.countdown = false,
    this.light = false,
  });

  final String label;
  final bool countdown;
  final bool light;

  @override
  Widget build(BuildContext context) => Semantics(
    label: countdown ? 'Photo expiration, $label' : label,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          CupertinoIcons.clock,
          size: 14,
          color: light ? const Color(0xFF655760) : _secondary,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: light ? const Color(0xFF2A2025) : _foreground,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PhotoCountdown extends StatelessWidget {
  const _PhotoCountdown({required this.media, required this.expiry});

  final JamMedia media;
  final int expiry;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: media.clock,
    builder: (context, now, _) =>
        _PhotoClockLabel(jamPhotoTimeLeft(expiry - now), countdown: true),
  );
}

class _PhotoRouteGuard extends StatefulWidget {
  const _PhotoRouteGuard({
    required this.media,
    required this.owner,
    required this.child,
    this.image,
  });

  final JamMedia media;
  final JamMediaAccess owner;
  final JamChatImage? image;
  final Widget child;

  @override
  State<_PhotoRouteGuard> createState() => _PhotoRouteGuardState();
}

class _PhotoRouteGuardState extends State<_PhotoRouteGuard>
    with WidgetsBindingObserver {
  bool _closing = false;
  bool get _valid =>
      widget.media.access == widget.owner &&
      widget.media.supported &&
      (widget.image == null || widget.media.canView(widget.image!));

  @override
  void initState() {
    super.initState();
    widget.media.addListener(_check);
    widget.media.clock.addListener(_check);
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.image != null) {
      widget.media.updateTime();
      _check();
    }
  }

  void _check() {
    if (_closing || _valid || !mounted) return;
    _closing = true;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    });
  }

  @override
  void dispose() {
    widget.media.removeListener(_check);
    widget.media.clock.removeListener(_check);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _closing ? const SizedBox.shrink() : widget.child;
}

Future<void> _showPhotoPreview({
  required BuildContext context,
  required JamChat chat,
  required JamMedia media,
  required JamMediaAccess owner,
  required JamPhoto photo,
  required JamChatQuote? quote,
  required Color accent,
  required bool light,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: CupertinoLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: const Color(0x80000000),
  transitionDuration: MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220),
  transitionBuilder: (context, animation, _, child) => SlideTransition(
    position: Tween(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(animation),
    child: child,
  ),
  pageBuilder: (context, _, _) => _PhotoRouteGuard(
    media: media,
    owner: owner,
    child: _PhotoPreview(
      chat: chat,
      media: media,
      owner: owner,
      photo: photo,
      quote: quote,
      accent: accent,
      light: light,
    ),
  ),
);

class _PhotoPreview extends StatefulWidget {
  const _PhotoPreview({
    required this.chat,
    required this.media,
    required this.owner,
    required this.photo,
    required this.quote,
    required this.accent,
    required this.light,
  });

  final JamChat chat;
  final JamMedia media;
  final JamMediaAccess owner;
  final JamPhoto photo;
  final JamChatQuote? quote;
  final Color accent;
  final bool light;

  @override
  State<_PhotoPreview> createState() => _PhotoPreviewState();
}

class _PhotoPreviewState extends State<_PhotoPreview> {
  final _caption = TextEditingController();
  String? _error;
  bool _submitted = false;

  void _send() {
    if (_submitted) return;
    if (jamChatText(_caption.text) == null) {
      setState(() => _error = 'Use up to 500 characters of plain text.');
      return;
    }
    _submitted = widget.chat.submitPhoto(
      widget.photo,
      _caption.text,
      widget.quote,
      widget.owner,
    );
    if (_submitted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return CupertinoTheme(
      data: CupertinoThemeData(
        brightness: widget.light ? Brightness.light : Brightness.dark,
        primaryColor: widget.accent,
        textTheme: CupertinoTextThemeData(
          textStyle: widget.light
              ? _bodyStyle.copyWith(color: const Color(0xFF2A2025))
              : _bodyStyle,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: media.viewInsets.bottom,
          top: media.padding.top,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, bounds) => _JamSurface(
                light: widget.light,
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Send photo',
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            _PhotoCircle(
                              label: 'Close preview',
                              light: widget.light,
                              icon: CupertinoIcons.xmark,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (context, size) => Semantics(
                            image: true,
                            label: 'Selected photo',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadii.card,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                height: math.min(
                                  size.maxWidth *
                                      widget.photo.height /
                                      widget.photo.width,
                                  math.max(110, bounds.maxHeight * .59),
                                ),
                                child: _PhotoPixels(
                                  bytes: widget.photo.bytes,
                                  width: widget.photo.width,
                                  height: widget.photo.height,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: _PhotoClockLabel(
                            'Disappears after 15 minutes',
                            light: widget.light,
                          ),
                        ),
                        if (_error case final error?)
                          Semantics(liveRegion: true, child: Text(error)),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Semantics(
                                label: 'Add a caption',
                                child: CupertinoTextField(
                                  controller: _caption,
                                  placeholder: 'Add a caption…',
                                  enableIMEPersonalizedLearning: false,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  minLines: 1,
                                  maxLines: 3,
                                  keyboardType: TextInputType.multiline,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.light
                                        ? const Color(0x09000000)
                                        : const Color(0x20FFFFFF),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: const Color(0x568C7A81),
                                    ),
                                  ),
                                  onChanged: (_) {
                                    if (_error != null) {
                                      setState(() => _error = null);
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ListenableBuilder(
                              listenable: widget.media,
                              builder: (context, _) => _PhotoCircle(
                                label: 'Send photo',
                                icon: CupertinoIcons.arrow_up,
                                accent: widget.accent,
                                onPressed: widget.media.ready ? _send : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Decode private images directly into widget-owned pixels. They never enter
// Flutter's process-wide ImageCache, and are disposed with the row or viewer.
class _PhotoPixels extends StatefulWidget {
  const _PhotoPixels({
    required this.bytes,
    required this.width,
    required this.height,
    this.fullResolution = false,
    this.onError,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final bool fullResolution;
  final VoidCallback? onError;

  @override
  State<_PhotoPixels> createState() => _PhotoPixelsState();
}

class _PhotoPixelsState extends State<_PhotoPixels> {
  ui.Image? _pixels;
  int _decode = 0;
  int? _target;

  @override
  void didUpdateWidget(covariant _PhotoPixels oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bytes != widget.bytes) {
      _decode++;
      _target = null;
      _pixels?.dispose();
      _pixels = null;
    }
  }

  Future<void> _load(int longest) async {
    _target = longest;
    final operation = ++_decode;
    final width = widget.width;
    final height = widget.height;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(widget.bytes);
      final codec = await ui.instantiateImageCodecFromBuffer(
        buffer,
        targetWidth: width >= height ? longest : null,
        targetHeight: height > width ? longest : null,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        if (!mounted || operation != _decode) {
          frame.image.dispose();
          return;
        }
        _pixels?.dispose();
        setState(() => _pixels = frame.image);
      } finally {
        codec.dispose();
      }
    } on Exception {
      if (mounted && operation == _decode) widget.onError?.call();
    }
  }

  @override
  void dispose() {
    _pixels?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final source = math.max(widget.width, widget.height);
      final scale = math.min(
        bounds.maxWidth / widget.width,
        bounds.maxHeight / widget.height,
      );
      final target = widget.fullResolution
          ? source
          : (source * scale * MediaQuery.devicePixelRatioOf(context))
                .round()
                .clamp(1, source);
      if (_target != target) unawaited(_load(target));
      return RawImage(
        image: _pixels,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
    },
  );
}

class _ChatPhotoThumb extends StatefulWidget {
  const _ChatPhotoThumb({super.key, required this.jam, required this.message});

  final JamController jam;
  final JamChatMessage message;

  @override
  State<_ChatPhotoThumb> createState() => _ChatPhotoThumbState();
}

class _ChatPhotoThumbState extends State<_ChatPhotoThumb> {
  Uint8List? _bytes;
  bool _failure = false;
  bool _loading = false;
  JamMedia get _media => widget.jam.photos;
  JamChatImage get _image => widget.message.image!;

  @override
  void initState() {
    super.initState();
    _media.addListener(_refresh);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant _ChatPhotoThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.image?.id != _image.id) {
      _bytes = null;
      _failure = _loading = false;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _media.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!_media.valid(_image)) {
      if (_bytes != null) setState(() => _bytes = null);
    } else if (_media.ready && _bytes == null && !_failure && !_loading) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (_loading || !_media.valid(_image)) return;
    final photo = _image;
    _loading = true;
    _failure = false;
    final bytes = await _media.load(photo);
    if (!mounted || photo.id != _image.id) return;
    setState(() {
      _loading = false;
      _bytes = bytes;
      _failure = bytes == null && _media.valid(photo);
    });
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: math.max(.75, _image.width / _image.height),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: ColoredBox(
        color: const Color(0x23000000),
        child: switch (_bytes) {
          final bytes? => Semantics(
            container: true,
            button: true,
            image: true,
            label: 'Open photo',
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () =>
                  _showPhotoViewer(context, widget.jam, widget.message, bytes),
              child: SizedBox.expand(
                child: _PhotoPixels(
                  bytes: bytes,
                  width: _image.width,
                  height: _image.height,
                  onError: () => setState(() {
                    _bytes = null;
                    _failure = true;
                  }),
                ),
              ),
            ),
          ),
          null when _failure => Center(
            child: CupertinoButton(
              onPressed: () {
                setState(() => _failure = false);
                unawaited(_load());
              },
              child: const Text('Retry photo'),
            ),
          ),
          _ => Center(
            child: Semantics(
              label: 'Loading photo',
              child: const CupertinoActivityIndicator(),
            ),
          ),
        },
      ),
    ),
  );
}

Future<void> _showPhotoViewer(
  BuildContext context,
  JamController jam,
  JamChatMessage message,
  Uint8List bytes,
) async {
  final image = message.image!;
  final media = jam.photos;
  final owner = media.access;
  if (owner == null || !media.canView(image)) return;
  await Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder(
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 170),
      pageBuilder: (context, _, _) => _PhotoRouteGuard(
        media: media,
        owner: owner,
        image: image,
        child: _PhotoViewer(jam: jam, message: message, bytes: bytes),
      ),
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.jam,
    required this.message,
    required this.bytes,
  });

  final JamController jam;
  final JamChatMessage message;
  final Uint8List bytes;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  final _transform = TransformationController();
  final _pointers = <int>{};
  Offset? _start;
  Offset _doubleTap = Offset.zero;
  bool _pinched = false;
  bool _initial = true;

  void _close() {
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final image = message.image!;
    final time = message.acceptedAt.toLocal();
    final sent = CupertinoLocalizations.of(context);
    final sentAt =
        '${sent.datePickerHour(time.hour)}:${sent.datePickerMinute(time.minute).padLeft(2, '0')}';
    return CupertinoTheme(
      data: const CupertinoThemeData(
        brightness: Brightness.dark,
        textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
      ),
      child: CupertinoPageScaffold(
        backgroundColor: const Color(0xFF090809),
        child: SafeArea(
          minimum: const EdgeInsets.all(9),
          child: Column(
            children: [
              Row(
                children: [
                  _PhotoCircle(
                    label: 'Close photo',
                    icon: CupertinoIcons.xmark,
                    onPressed: _close,
                  ),
                  const SizedBox(width: 9),
                  JamMemberAvatar(
                    jam: widget.jam,
                    memberId: message.senderId,
                    name: message.senderName,
                    size: 32,
                    color: const Color(0xFF755466),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.senderName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          sentAt,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * .35,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF292529),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        child: _PhotoCountdown(
                          media: widget.jam.photos,
                          expiry: image.expiresAt,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Listener(
                  onPointerDown: (event) {
                    if (_pointers.isEmpty) {
                      _start = event.position;
                      _pinched = false;
                      _initial = _transform.value.getMaxScaleOnAxis() <= 1.01;
                    }
                    _pointers.add(event.pointer);
                    if (_pointers.length > 1) _pinched = true;
                  },
                  onPointerCancel: (event) {
                    _pointers.remove(event.pointer);
                  },
                  onPointerUp: (event) {
                    _pointers.remove(event.pointer);
                    final start = _start;
                    if (start == null ||
                        _pointers.isNotEmpty ||
                        _pinched ||
                        !_initial ||
                        _transform.value.getMaxScaleOnAxis() > 1.01) {
                      return;
                    }
                    final delta = event.position - start;
                    if (delta.dy > 90 && delta.dy > delta.dx.abs()) _close();
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTapDown: (details) =>
                        _doubleTap = details.localPosition,
                    onDoubleTap: () {
                      if (_transform.value.getMaxScaleOnAxis() > 1.01) {
                        _transform.value = Matrix4.identity();
                      } else {
                        const scale = 2.5;
                        _transform.value =
                            Matrix4.diagonal3Values(scale, scale, 1)
                              ..setTranslationRaw(
                                -_doubleTap.dx * (scale - 1),
                                -_doubleTap.dy * (scale - 1),
                                0,
                              );
                      }
                    },
                    child: InteractiveViewer(
                      transformationController: _transform,
                      maxScale: 4,
                      child: SizedBox.expand(
                        child: Semantics(
                          image: true,
                          label: 'Photo from ${message.senderName}',
                          child: _PhotoPixels(
                            bytes: widget.bytes,
                            width: image.width,
                            height: image.height,
                            fullResolution: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (message.body.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .23,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                    child: Text(message.body, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
